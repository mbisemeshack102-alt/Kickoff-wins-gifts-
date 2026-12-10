import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function response(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function normalizeHttpsUrl(value: unknown): string {
  if (typeof value !== "string" || value.length < 8 || value.length > 2048) {
    throw new Error("invalid_url");
  }
  const url = new URL(value.trim());
  if (url.protocol !== "https:" || !url.hostname || url.username || url.password) {
    throw new Error("https_required");
  }
  const host = url.hostname.toLowerCase();
  if (
    host === "localhost" ||
    host.endsWith(".localhost") ||
    host.endsWith(".local") ||
    host.endsWith(".internal") ||
    host.endsWith(".test") ||
    /^\d{1,3}(\.\d{1,3}){3}$/.test(host) ||
    host.startsWith("[")
  ) {
    throw new Error("private_or_invalid_host");
  }
  url.hash = "";
  return url.toString();
}

function envJson(name: string): Record<string, string> {
  const raw = Deno.env.get(name);
  if (!raw) return {};
  try { return JSON.parse(raw); } catch { return {}; }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return response(405, { error: "method_not_allowed" });

  const authorization = req.headers.get("Authorization") ?? "";
  const token = authorization.replace(/^Bearer\s+/i, "").trim();
  if (!token) return response(401, { error: "authentication_required" });

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = envJson("SUPABASE_PUBLISHABLE_KEYS").default ??
    Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = envJson("SUPABASE_SECRET_KEYS").default ??
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const webRiskKey = Deno.env.get("WEBRISK_API_KEY");

  if (!supabaseUrl || !publishableKey || !serviceKey || !webRiskKey) {
    return response(503, { error: "scanner_not_configured" });
  }

  const userClient = createClient(supabaseUrl, publishableKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user) return response(401, { error: "invalid_session" });

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return response(400, { error: "invalid_json" }); }

  let url: string;
  try { url = normalizeHttpsUrl(body.url); }
  catch (e) {
    const reason = e instanceof Error ? e.message : "invalid_url";
    return response(400, { error: reason });
  }

  const apiUrl = new URL("https://webrisk.googleapis.com/v1/uris:search");
  apiUrl.searchParams.set("key", webRiskKey);
  apiUrl.searchParams.set("uri", url);
  apiUrl.searchParams.append("threatTypes", "MALWARE");
  apiUrl.searchParams.append("threatTypes", "SOCIAL_ENGINEERING");
  apiUrl.searchParams.append("threatTypes", "UNWANTED_SOFTWARE");

  let scanJson: Record<string, unknown>;
  try {
    const scanResponse = await fetch(apiUrl.toString(), {
      method: "GET",
      headers: { "Accept": "application/json" },
      signal: AbortSignal.timeout(10000),
    });
    if (!scanResponse.ok) {
      // Fail closed: never publish or open a URL when the provider cannot verify it.
      return response(503, {
        error: "scanner_unavailable",
        provider_status: scanResponse.status,
      });
    }
    scanJson = await scanResponse.json();
  } catch {
    return response(503, { error: "scanner_unavailable" });
  }

  const threat = scanJson.threat as { threatTypes?: string[] } | undefined;
  const threats = Array.isArray(threat?.threatTypes) ? threat!.threatTypes! : [];
  if (threats.length > 0) {
    return response(200, {
      verdict: "blocked",
      provider: "google_web_risk",
      threat_types: threats,
    });
  }

  if (body.action === "check") {
    return response(200, { verdict: "safe", provider: "google_web_risk", checked_url: url });
  }

  if (body.action !== "add") return response(400, { error: "unsupported_action" });

  const tournamentId = typeof body.tournament_id === "string" ? body.tournament_id : "";
  const title = typeof body.title === "string" ? body.title.trim() : "";
  const gameName = typeof body.game_name === "string" ? body.game_name.trim() : "";
  if (!tournamentId || !title || title.length > 120 || !gameName || gameName.length > 80) {
    return response(400, { error: "missing_or_invalid_resource_details" });
  }

  const adminClient = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: approval, error: approvalError } = await adminClient
    .from("link_scan_approvals")
    .insert({
      tournament_id: tournamentId,
      user_id: userData.user.id,
      url,
      expires_at: new Date(Date.now() + 10 * 60 * 1000).toISOString(),
    })
    .select("id")
    .single();

  if (approvalError || !approval) {
    return response(500, { error: "scan_approval_failed" });
  }

  const { data: resource, error: insertError } = await userClient
    .from("match_room_game_resources")
    .insert({
      tournament_id: tournamentId,
      game_name: gameName,
      title,
      resource_type: "link",
      url,
      created_by: userData.user.id,
      scan_status: "safe",
      scanned_at: new Date().toISOString(),
      scan_threat_types: [],
      scan_provider: "google_web_risk",
    })
    .select("id,game_name,title,resource_type,url,scan_status,scanned_at")
    .single();

  if (insertError || !resource) {
    await adminClient.from("link_scan_approvals").delete().eq("id", approval.id);
    const denied = insertError?.code === "42501" || insertError?.code === "PGRST116";
    return response(denied ? 403 : 500, {
      error: denied ? "not_allowed_to_add_resource" : "resource_save_failed",
    });
  }

  return response(201, { verdict: "safe", provider: "google_web_risk", resource });
});
