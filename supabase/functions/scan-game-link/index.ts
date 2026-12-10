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
function envJson(name: string): Record<string, string> {
  const raw = Deno.env.get(name);
  if (!raw) return {};
  try { return JSON.parse(raw); } catch { return {}; }
}
function normalizeHttpsUrl(value: unknown): string {
  if (typeof value !== "string" || value.length < 8 || value.length > 2048) throw new Error("invalid_url");
  const url = new URL(value.trim());
  if (url.protocol !== "https:" || !url.hostname || url.username || url.password) throw new Error("https_required");
  const host = url.hostname.toLowerCase();
  if (host === "localhost" || host.endsWith(".localhost") || host.endsWith(".local") ||
      host.endsWith(".internal") || host.endsWith(".test") ||
      /^\d{1,3}(\.\d{1,3}){3}$/.test(host) || host.startsWith("[")) throw new Error("private_or_invalid_host");
  url.hash = "";
  return url.toString();
}
function extractLinks(value: string): string[] {
  return [...new Set((value.match(/https?:\/\/[^\s<>"']+/gi) ?? [])
    .map((item) => item.replace(/[.,!?;:)}\]]+$/, "").trim()).filter(Boolean))];
}
function isShortener(url: string): boolean {
  const host = new URL(url).hostname.toLowerCase();
  return ["bit.ly", "tinyurl.com", "t.co", "goo.gl", "cutt.ly", "is.gd", "rb.gy", "shorturl.at"]
    .some((domain) => host === domain || host.endsWith("." + domain));
}
async function checkWebRisk(url: string, apiKey: string): Promise<string[]> {
  const apiUrl = new URL("https://webrisk.googleapis.com/v1/uris:search");
  apiUrl.searchParams.set("key", apiKey);
  apiUrl.searchParams.set("uri", url);
  apiUrl.searchParams.append("threatTypes", "MALWARE");
  apiUrl.searchParams.append("threatTypes", "SOCIAL_ENGINEERING");
  apiUrl.searchParams.append("threatTypes", "UNWANTED_SOFTWARE");
  const result = await fetch(apiUrl.toString(), { headers: { Accept: "application/json" }, signal: AbortSignal.timeout(10000) });
  if (!result.ok) throw new Error("scanner_unavailable");
  const json = await result.json();
  const threat = json.threat as { threatTypes?: string[] } | undefined;
  return Array.isArray(threat?.threatTypes) ? threat.threatTypes : [];
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return response(405, { error: "method_not_allowed" });
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!token) return response(401, { error: "authentication_required" });
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = envJson("SUPABASE_PUBLISHABLE_KEYS").default ?? Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = envJson("SUPABASE_SECRET_KEYS").default ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const webRiskKey = Deno.env.get("WEBRISK_API_KEY") ?? Deno.env.get("KICKOFF-WINS-WEBRISK");
  if (!supabaseUrl || !publishableKey || !serviceKey || !webRiskKey) return response(503, { error: "scanner_not_configured" });
  const userClient = createClient(supabaseUrl, publishableKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user) return response(401, { error: "invalid_session" });
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return response(400, { error: "invalid_json" }); }
  const action = typeof body.action === "string" ? body.action : "";
  const adminClient = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  if (action === "chat") {
    const tournamentId = typeof body.tournament_id === "string" ? body.tournament_id : "";
    const message = typeof body.message === "string" ? body.message : "";
    if (!tournamentId || !message.trim() || message.length > 2000) return response(400, { error: "invalid_chat_message" });
    const links = extractLinks(message);
    if (!links.length) return response(200, { verdict: "safe", scanned: 0 });
    const safeLinks: string[] = [];
    for (const rawUrl of links) {
      let normalized: string;
      try { normalized = normalizeHttpsUrl(rawUrl); }
      catch {
        await adminClient.from("link_scan_history").insert({ tournament_id: tournamentId, user_id: userData.user.id,
          source: "tournament_chat", url: rawUrl, verdict: "blocked", threat_types: ["INVALID_OR_UNSAFE_URL"], provider: "url_validation" });
        return response(200, { verdict: "blocked", reason: "invalid_or_unsafe_url" });
      }
      if (isShortener(normalized)) {
        await adminClient.from("link_scan_history").insert({ tournament_id: tournamentId, user_id: userData.user.id,
          source: "tournament_chat", url: normalized, verdict: "review", threat_types: ["URL_SHORTENER_REQUIRES_REVIEW"] });
        return response(200, { verdict: "review", reason: "shortened_url_requires_review" });
      }
      try {
        const threats = await checkWebRisk(normalized, webRiskKey);
        await adminClient.from("link_scan_history").insert({ tournament_id: tournamentId, user_id: userData.user.id,
          source: "tournament_chat", url: normalized, verdict: threats.length ? "blocked" : "safe", threat_types: threats });
        if (threats.length) return response(200, { verdict: "blocked", threat_types: threats });
        safeLinks.push(rawUrl);
      } catch {
        await adminClient.from("link_scan_history").insert({ tournament_id: tournamentId, user_id: userData.user.id,
          source: "tournament_chat", url: normalized, verdict: "unavailable", threat_types: ["SCAN_PROVIDER_UNAVAILABLE"] });
        return response(503, { verdict: "unavailable", error: "scanner_unavailable" });
      }
    }
    const approvals = safeLinks.map((url) => ({ tournament_id: tournamentId, user_id: userData.user.id, url,
      expires_at: new Date(Date.now() + 10 * 60 * 1000).toISOString() }));
    const { error } = await adminClient.from("link_scan_approvals").insert(approvals);
    if (error) return response(500, { error: "scan_approval_failed" });
    return response(200, { verdict: "safe", scanned: safeLinks.length });
  }

  let url: string;
  try { url = normalizeHttpsUrl(body.url); }
  catch (e) { return response(400, { error: e instanceof Error ? e.message : "invalid_url" }); }
  let threats: string[];
  try { threats = await checkWebRisk(url, webRiskKey); }
  catch { return response(503, { error: "scanner_unavailable" }); }
  const source = action === "add" ? "match_room" : "link_check";
  await adminClient.from("link_scan_history").insert({ tournament_id: typeof body.tournament_id === "string" ? body.tournament_id : null,
    user_id: userData.user.id, source, url, verdict: threats.length ? "blocked" : "safe", threat_types: threats });
  if (threats.length) return response(200, { verdict: "blocked", threat_types: threats });
  if (action === "check") return response(200, { verdict: "safe", provider: "google_web_risk", checked_url: url });
  if (action !== "add") return response(400, { error: "unsupported_action" });

  const tournamentId = typeof body.tournament_id === "string" ? body.tournament_id : "";
  const title = typeof body.title === "string" ? body.title.trim() : "";
  const gameName = typeof body.game_name === "string" ? body.game_name.trim() : "";
  if (!tournamentId || !title || title.length > 120 || !gameName || gameName.length > 80) return response(400, { error: "missing_or_invalid_resource_details" });
  const { data: approval, error: approvalError } = await adminClient.from("link_scan_approvals")
    .insert({ tournament_id: tournamentId, user_id: userData.user.id, url, expires_at: new Date(Date.now() + 10 * 60 * 1000).toISOString() })
    .select("id").single();
  if (approvalError || !approval) return response(500, { error: "scan_approval_failed" });
  const { data: resource, error: insertError } = await userClient.from("match_room_game_resources").insert({
    tournament_id: tournamentId, game_name: gameName, title, resource_type: "link", url, created_by: userData.user.id,
    scan_status: "safe", scanned_at: new Date().toISOString(), scan_threat_types: [], scan_provider: "google_web_risk",
  }).select("id,game_name,title,resource_type,url,scan_status,scanned_at").single();
  if (insertError || !resource) {
    await adminClient.from("link_scan_approvals").delete().eq("id", approval.id);
    const denied = insertError?.code === "42501" || insertError?.code === "PGRST116";
    return response(denied ? 403 : 500, { error: denied ? "not_allowed_to_add_resource" : "resource_save_failed" });
  }
  return response(201, { verdict: "safe", provider: "google_web_risk", resource });
});
