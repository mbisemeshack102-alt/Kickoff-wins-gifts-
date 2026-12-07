import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { AccessToken } from "npm:livekit-server-sdk@2.20.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization?.startsWith("Bearer ")) {
      return json({ error: "Sign in to join voice chat." }, 401);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const livekitUrl = Deno.env.get("LIVEKIT_URL");
    const livekitApiKey = Deno.env.get("LIVEKIT_API_KEY");
    const livekitApiSecret = Deno.env.get("LIVEKIT_API_SECRET");

    if (!livekitUrl || !livekitApiKey || !livekitApiSecret) {
      return json({
        error: "Voice service is not configured yet. Add LIVEKIT_URL, LIVEKIT_API_KEY and LIVEKIT_API_SECRET to Supabase Edge Function Secrets.",
      }, 503);
    }

    const jwt = authorization.substring("Bearer ".length);
    const authClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await authClient.auth.getUser(jwt);
    if (authError || !authData.user) return json({ error: "Your session is invalid. Sign in again." }, 401);

    const body = await req.json();
    const tournamentId = String(body?.tournament_id ?? "").trim();
    if (!/^[0-9a-fA-F-]{36}$/.test(tournamentId)) {
      return json({ error: "Invalid tournament." }, 400);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: tournament, error: tournamentError } = await admin
      .from("tournaments")
      .select("id,created_by,group_id")
      .eq("id", tournamentId)
      .maybeSingle();
    if (tournamentError || !tournament) return json({ error: "Tournament not found." }, 404);

    let allowed = tournament.created_by === authData.user.id;

    if (!allowed && tournament.group_id) {
      const { data: groupAdmin } = await admin
        .from("group_members")
        .select("id")
        .eq("group_id", tournament.group_id)
        .eq("user_id", authData.user.id)
        .in("role", ["owner", "admin"])
        .maybeSingle();
      allowed = !!groupAdmin;
    }

    if (!allowed) {
      const { data: approval } = await admin
        .from("tournament_access_requests")
        .select("id")
        .eq("tournament_id", tournamentId)
        .eq("player_id", authData.user.id)
        .eq("status", "approved")
        .maybeSingle();
      allowed = !!approval;
    }

    if (!allowed) return json({ error: "Only approved tournament members can join this voice room." }, 403);

    let roomName = "kickoff_tournament_" + tournamentId.replaceAll("-", "");
    const voiceScope = body?.voice_scope === "team" ? "team" : "room";
    if (voiceScope === "team") {
      const { data: membership } = await admin
        .from("team_members")
        .select("team_id")
        .eq("player_id", authData.user.id)
        .limit(1)
        .maybeSingle();
      if (!membership?.team_id) {
        return json({ error: "You must join a tournament team before using team voice." }, 403);
      }
      const { data: tournamentTeam } = await admin
        .from("tournament_teams")
        .select("team_id")
        .eq("tournament_id", tournamentId)
        .eq("team_id", membership.team_id)
        .maybeSingle();
      if (!tournamentTeam) {
        return json({ error: "Your team is not registered in this tournament." }, 403);
      }
      roomName = "kickoff_tournament_" + tournamentId.replaceAll("-", "") +
        "_team_" + String(membership.team_id).replaceAll("-", "");
    }
    const token = new AccessToken(livekitApiKey, livekitApiSecret, {
      identity: authData.user.id,
      ttl: "1h",
    });
    token.addGrant({
      roomJoin: true,
      room: roomName,
      canPublish: true,
      canSubscribe: true,
      canPublishData: true,
    });
    const participantToken = await token.toJwt();

    return json({ server_url: livekitUrl, participant_token: participantToken });
  } catch (error) {
    console.error("livekit-token error:", error);
    return json({ error: "Could not prepare the voice room. Please try again." }, 500);
  }
});
