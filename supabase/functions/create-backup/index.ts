import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};


const escapeHtml = (value: unknown) => String(value ?? "")
  .replaceAll("&", "&amp;").replaceAll("<", "&lt;")
  .replaceAll(">", "&gt;").replaceAll('"', "&quot;")
  .replaceAll("'", "&#39;");

const fieldLabels: Record<string, string> = {
  id: "Kitambulisho", name: "Jina", description: "Maelezo",
  invite_code: "Invite Code", owner_id: "Mmiliki", user_id: "Mwanachama",
  role: "Cheo", created_at: "Tarehe ya kuundwa", joined_at: "Tarehe ya kujiunga",
  title: "Jina la mashindano", game: "Mchezo", status: "Hali",
  format: "Muundo", game_mode: "Aina ya mchezo", team_size: "Ukubwa wa timu",
  match_duration_minutes: "Muda wa mechi (dakika)", entry_fee_tzs: "Ada (TSh)",
  join_code: "Code ya kujiunga", group_id: "Group", tournament_id: "Mashindano",
  player_id: "Mchezaji", team_id: "Timu", restored_at: "Tarehe ya kurejesha",
};
const prettyValue = (value: unknown) => {
  if (value === null || value === undefined || value === "") return "Haijawekwa";
  if (typeof value === "boolean") return value ? "Ndiyo" : "Hapana";
  if (typeof value === "object") return JSON.stringify(value, null, 2) ?? "";
  return String(value);
};
const makeHtmlReport = (data: Record<string, any>) => {
  const tables = data.tables as Record<string, any[]>;
  const cards = Object.entries(tables).map(([table, rows]) => {
    const count = Array.isArray(rows) ? rows.length : 0;
    const title = table.replaceAll("_", " ").replace(/\b\w/g, (c) => c.toUpperCase());
    const records = (rows ?? []).map((row, index) => {
      const fields = Object.entries(row as Record<string, unknown>).map(([key, value]) =>
        `<div class="field"><span>${escapeHtml(fieldLabels[key] ?? key.replaceAll("_", " "))}</span><strong>${escapeHtml(prettyValue(value))}</strong></div>`
      ).join("");
      return `<article class="record"><h3>Taarifa ${index + 1}</h3>${fields}</article>`;
    }).join("");
    return `<section class="section"><header><h2>${escapeHtml(title)}</h2><b>${count}</b></header>${count ? records : '<p class="empty">Hakuna taarifa zilizohifadhiwa.</p>'}</section>`;
  }).join("");
  const group = (tables.groups ?? [])[0] ?? {};
  return `<!doctype html><html lang="sw"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
  <title>KICK OFF AND WINS • Taarifa za Backup</title>
  <style>
  *{box-sizing:border-box}body{margin:0;background:#101114;color:#f8fafc;font:15px system-ui, sans-serif}
  main{max-width:850px;margin:auto;padding:22px 15px 50px}.hero{padding:22px;border-radius:18px;background:linear-gradient(135deg,#14532d,#172554,#3b0764)}
  h1{margin:0 0 8px;font-size:23px}.muted{color:#cbd5e1}.pill{display:inline-block;background:#166534;color:#dcfce7;border-radius:20px;padding:5px 11px;font-size:12px}
  .summary,.section{background:#1b1d22;border:1px solid #30333a;border-radius:16px;padding:16px;margin-top:14px}
  .summary-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:12px;margin-top:14px}
  .summary-item{background:#202329;padding:12px;border-radius:12px;overflow-wrap:anywhere}.summary-item span,.field span{display:block;color:#a1a1aa;font-size:12px;margin-bottom:5px}
  .section header{display:flex;align-items:center;justify-content:space-between;gap:10px}.section h2{font-size:17px;margin:0;text-transform:capitalize}
  .section header b{background:#14532d;color:#dcfce7;border-radius:20px;padding:4px 10px}
  .record{margin-top:12px;padding:13px;border-radius:12px;background:#202329}.record h3{font-size:13px;color:#86efac;margin:0 0 10px}
  .field{padding:8px 0;border-bottom:1px solid #343740;overflow-wrap:anywhere}.field:last-child{border:0}.field strong{font-weight:600;white-space:pre-wrap;word-break:break-word}
  .empty{color:#a1a1aa;margin:12px 0 2px}.foot{color:#94a3b8;font-size:12px;text-align:center;margin-top:22px}
  </style><main><div class="hero"><span class="pill">BACKUP IMETENGENEZWA</span><h1>KICK OFF AND WINS 🏆</h1>
  <div class="muted">Muhtasari wa taarifa za Group</div></div>
  <div class="summary"><h2>Muhtasari wa Group</h2><div class="summary-grid">
  <div class="summary-item"><span>Jina la Group</span><strong>${escapeHtml(group.name ?? "Group")}</strong></div>
  <div class="summary-item"><span>Invite Code</span><strong>${escapeHtml(group.invite_code ?? "Haipo")}</strong></div>
  <div class="summary-item"><span>Tarehe ya backup</span><strong>${escapeHtml(data.generated_at ?? "")}</strong></div>
  <div class="summary-item"><span>Scope</span><strong>${escapeHtml(data.scope ?? "")}</strong></div>
  </div></div>${cards}<div class="foot">Imetengenezwa na KICK OFF AND WINS • Faili hili ni mwonekano wa kusomeka wa backup.</div></main></html>`;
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

    // Create a readable HTML report alongside the original JSON backup.
    // The JSON file remains unchanged and is still used for restoring data.
    const reportPath = `${user.id}/${backupLabel}/${requestId}.html`;
    const reportHtml = makeHtmlReport(exportData);
    const { error: reportUploadError } = await admin.storage.from("private-backups")
      .upload(reportPath, new Blob([reportHtml], { type: "text/html" }), {
        contentType: "text/html; charset=utf-8",
        cacheControl: "0",
        upsert: false,
      });
    if (reportUploadError) throw reportUploadError;

    const expiresAt = new Date(Date.now() + 60 * 60 * 1000).toISOString();
    const { error: updateError } = await admin.from("backup_export_requests")
      .update({ status: "ready", storage_path: path, expires_at: expiresAt })
      .eq("id", requestId);
    if (updateError) throw updateError;

    const { data: signed, error: signedError } = await admin.storage
      .from("private-backups").createSignedUrl(path, 60 * 60);
    if (signedError) throw signedError;
    const { data: reportSigned, error: reportSignedError } = await admin.storage
      .from("private-backups").createSignedUrl(reportPath, 60 * 60, { download: false });
    if (reportSignedError) throw reportSignedError;

    // Return a sanitized copy for the in-app table view; never send PIN hashes to the client.
    const reportData = JSON.parse(JSON.stringify(exportData));
    const reportTables = reportData.tables as Record<string, any[]>;
    reportTables.groups = (reportTables.groups ?? []).map((row: any) => {
      const { admin_pin_hash: _hiddenPinHash, ...safeRow } = row;
      return safeRow;
    });

    return json({
      success: true,
      message: "Backup imetengenezwa kikamilifu.",
      backup_id: requestId,
      file_name: `${backupLabel}.json`,
      expires_at: expiresAt,
      download_url: signed.signedUrl,
      view_url: reportSigned.signedUrl,
      report_data: reportData,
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
