import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) return json({ error: "Ingia kwanza." }, 401);

  const token = authHeader.slice(7);
  const authClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: authData, error: authError } = await authClient.auth.getUser(token);
  const user = authData?.user;
  if (authError || !user) return json({ error: "Session si halali. Ingia tena." }, 401);

  let requestId: string | null = null;
  try {
    const body = await req.json();
    const scope = body.scope as string;
    const groupId = typeof body.group_id === "string" ? body.group_id : null;
    const tournamentId = typeof body.tournament_id === "string" ? body.tournament_id : null;
    if (!["profile", "group", "tournament"].includes(scope)) {
      return json({ error: "Aina ya backup haijatambulika." }, 400);
    }

    let tournamentIds: string[] = [];
    let teamIds: string[] = [];
    let sessionIds: string[] = [];
    let backupLabel = "profile";

    if (scope === "profile") {
      backupLabel = "profile";
    } else if (scope === "group") {
      if (!groupId) return json({ error: "group_id inahitajika." }, 400);
      const { data: member } = await admin.from("group_members")
        .select("role").eq("group_id", groupId).eq("user_id", user.id).maybeSingle();
      if (!member || !["owner", "admin"].includes(member.role)) {
        return json({ error: "Backup ya Group inaruhusiwa kwa Owner/Admin wa Group hilo tu." }, 403);
      }
      backupLabel = `group-${groupId}`;
      const { data: tournaments, error } = await admin.from("tournaments")
        .select("id").eq("group_id", groupId);
      if (error) throw error;
      tournamentIds = (tournaments ?? []).map((x: any) => x.id);
      const { data: teams, error: teamError } = await admin.from("teams")
        .select("id").eq("group_id", groupId);
      if (teamError) throw teamError;
      teamIds = (teams ?? []).map((x: any) => x.id);
    } else {
      if (!tournamentId) return json({ error: "tournament_id inahitajika." }, 400);
      const { data: tournament, error } = await admin.from("tournaments")
        .select("id, group_id, created_by, title").eq("id", tournamentId).maybeSingle();
      if (error) throw error;
      if (!tournament) return json({ error: "Mashindano hayajapatikana." }, 404);
      if (tournament.group_id) {
        const { data: member } = await admin.from("group_members")
          .select("role").eq("group_id", tournament.group_id).eq("user_id", user.id).maybeSingle();
        if (!member || !["owner", "admin"].includes(member.role)) {
          return json({ error: "Ni Owner/Admin wa Group husika pekee anayeruhusiwa." }, 403);
        }
      } else if (tournament.created_by !== user.id) {
        return json({ error: "Huna ruhusa ya kuhifadhi mashindano haya." }, 403);
      }
      tournamentIds = [tournamentId];
      const { data: tournamentTeams, error: tournamentTeamsError } = await admin
        .from("tournament_teams").select("team_id").eq("tournament_id", tournamentId);
      if (tournamentTeamsError) throw tournamentTeamsError;
      teamIds = [...new Set((tournamentTeams ?? []).map((x: any) => x.team_id))];
      backupLabel = `tournament-${tournamentId}`;
    }

    const { data: backupRequest, error: requestError } = await admin
      .from("backup_export_requests")
      .insert({
        requested_by: user.id,
        scope,
        group_id: scope === "group" ? groupId : null,
        tournament_id: scope === "tournament" ? tournamentId : null,
        status: "processing",
      })
      .select("id").single();
    if (requestError) throw requestError;
    requestId = backupRequest.id;

    const exportData: Record<string, unknown> = {
      app: "KICK OFF AND WINS",
      format_version: 1,
      scope,
      generated_at: new Date().toISOString(),
      generated_for: user.id,
      tables: {},
    };
    const tables = exportData.tables as Record<string, unknown>;

    const getEq = async (table: string, column: string, value: string) => {
      const { data, error } = await admin.from(table).select("*").eq(column, value);
      if (error) throw error;
      return data ?? [];
    };
    const getIn = async (table: string, column: string, values: string[]) => {
      if (!values.length) return [];
      const { data, error } = await admin.from(table).select("*").in(column, values);
      if (error) throw error;
      return data ?? [];
    };

    if (scope === "profile") {
      for (const table of ["profiles", "app_notifications", "push_subscriptions",
        "tournament_registrations", "tournament_payments"]) {
        const column = table === "profiles" ? "id" :
          table === "tournament_registrations" ? "player_id" : "user_id";
        tables[table] = await getEq(table, column, user.id);
      }
    } else {
      if (scope === "group") {
        tables.groups = await getEq("groups", "id", groupId!);
        tables.group_members = await getEq("group_members", "group_id", groupId!);
        tables.teams = await getEq("teams", "group_id", groupId!);
        tables.team_members = await getIn("team_members", "team_id", teamIds);
        tables.app_notifications = [];
        tables.player_reports = await getIn("player_reports", "tournament_id", tournamentIds);
      }
      const tournamentTables = [
        "tournaments", "tournament_registrations", "tournament_schedule",
        "tournament_results", "tournament_teams", "tournament_matches",
        "tournament_chat_messages", "tournament_announcements",
        "tournament_payments", "payment_intents", "voice_chat_sessions",
      ];
      for (const table of tournamentTables) {
        tables[table] = table === "tournaments"
          ? await getIn(table, "id", tournamentIds)
          : await getIn(table, "tournament_id", tournamentIds);
      }
      if (scope === "tournament") {
        tables.teams = await getIn("teams", "id", teamIds);
        tables.team_members = await getIn("team_members", "team_id", teamIds);
      }
      const sessions = tables.voice_chat_sessions as Array<{ id: string }>;
      sessionIds = sessions.map((x) => x.id);
      tables.voice_chat_participants = await getIn("voice_chat_participants", "session_id", sessionIds);
      tables.voice_room_invites = await getIn("voice_room_invites", "session_id", sessionIds);
    }

    const payload = JSON.stringify(exportData, null, 2);
    const path = `${user.id}/${backupLabel}/${requestId}.json`;
    const { error: uploadError } = await admin.storage.from("private-backups")
      .upload(path, new Blob([payload], { type: "application/json" }), {
        contentType: "application/json",
        upsert: false,
      });
    if (uploadError) throw uploadError;

    const expiresAt = new Date(Date.now() + 60 * 60 * 1000).toISOString();
    const { error: updateError } = await admin.from("backup_export_requests")
      .update({ status: "ready", storage_path: path, expires_at: expiresAt })
      .eq("id", requestId);
    if (updateError) throw updateError;

    const { data: signed, error: signedError } = await admin.storage
      .from("private-backups").createSignedUrl(path, 60 * 60);
    if (signedError) throw signedError;

    return json({
      success: true,
      message: "Backup imetengenezwa kikamilifu.",
      backup_id: requestId,
      file_name: `${backupLabel}.json`,
      expires_at: expiresAt,
      download_url: signed.signedUrl,
    });
  } catch (error) {
    if (requestId) {
      await admin.from("backup_export_requests")
        .update({ status: "failed" }).eq("id", requestId);
    }
    console.error("backup-export error", error);
    return json({ error: error instanceof Error ? error.message : "Backup imeshindwa." }, 500);
  }
});
