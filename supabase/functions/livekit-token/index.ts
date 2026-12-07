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
    const voiceScope = body?.voice_scope === "everyone" ? "everyone" : "group";
    const tournamentId = String(body?.tournament_id ?? "").trim();

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    let roomName: string;
    if (voiceScope === "everyone") {
      // Every signed-in app user can join this shared public voice room.
      roomName = "kickoff_all_users_voice";
    } else {
      if (!/^[0-9a-fA-F-]{36}$/.test(tournamentId)) {
        return json({ error: "Invalid tournament." }, 400);
      }

      const { data: tournament, error: tournamentError } = await admin
        .from("tournaments")
        .select("id,created_by,group_id")
        .eq("id", tournamentId)
        .maybeSingle();
      if (tournamentError || !tournament) return json({ error: "Tournament not found." }, 404);
      if (!tournament.group_id) {
        return json({ error: "This tournament is not linked to a group." }, 403);
      }

      const { data: membership } = await admin
        .from("group_members")
        .select("id")
        .eq("group_id", tournament.group_id)
        .eq("user_id", authData.user.id)
        .maybeSingle();
      const isCreator = tournament.created_by === authData.user.id;
      if (!membership && !isCreator) {
        return json({ error: "Only members of this group can join its voice chat." }, 403);
      }
      roomName = "kickoff_group_" + String(tournament.group_id).replaceAll("-", "");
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
