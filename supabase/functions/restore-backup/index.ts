import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) return json({ error: "Ingia kwanza." }, 401);

  const token = authHeader.slice(7);
  const auth = createClient(url, anonKey, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await auth.auth.getUser(token);
  const user = authData?.user;
  if (authError || !user) return json({ error: "Session si halali. Ingia tena." }, 401);

  try {
    const body = await req.json();
    const backupId = typeof body.backup_id === "string" ? body.backup_id : "";
    if (!backupId) return json({ error: "backup_id inahitajika." }, 400);

    const { data: request, error: requestError } = await admin
      .from("backup_export_requests")
      .select("id,requested_by,scope,group_id,status,storage_path,restore_count")
      .eq("id", backupId).maybeSingle();
    if (requestError) throw requestError;
    if (!request || request.scope !== "group" || request.status !== "ready" || !request.storage_path) {
      return json({ error: "Backup haijapatikana au haiko tayari kurejeshwa." }, 404);
    }
    if (request.requested_by !== user.id) {
      return json({ error: "Ni mtu aliyeomba backup pekee anayeweza kuirejesha." }, 403);
    }

    const { data: file, error: downloadError } = await admin.storage
      .from("private-backups").download(request.storage_path);
    if (downloadError || !file) throw downloadError ?? new Error("Faili ya backup haijapatikana.");
    const backup = JSON.parse(await file.text());
    if (backup?.app !== "KICK OFF AND WINS" || backup?.scope !== "group" ||
        backup?.format_version !== 1 || !backup?.tables || !Array.isArray(backup.tables.groups) ||
        backup.tables.groups.length !== 1) {
      return json({ error: "Muundo wa backup si sahihi au hauungwi mkono." }, 400);
    }

    const tables = backup.tables as Record<string, unknown>;
    const archivedGroup = tables.groups[0] as Record<string, unknown>;
    const groupId = String(archivedGroup.id ?? "");
    if (!groupId) return json({ error: "Backup haina Group ID." }, 400);

    const { data: existingGroup, error: groupLookupError } = await admin
      .from("groups").select("id,owner_id").eq("id", groupId).maybeSingle();
    if (groupLookupError) throw groupLookupError;
    if (existingGroup) {
      const { data: member } = await admin.from("group_members")
        .select("role").eq("group_id", groupId).eq("user_id", user.id).maybeSingle();
      if (!member || !["owner", "admin"].includes(member.role)) {
        return json({ error: "Group bado lipo; ni Owner/Admin wa sasa pekee anayeweza kurejesha data zake." }, 403);
      }
    } else {
      const restoredGroup = { ...archivedGroup, owner_id: user.id };
      const { error } = await admin.from("groups").upsert(restoredGroup, { onConflict: "id" });
      if (error) throw error;

      const archivedMembers = Array.isArray(tables.group_members)
        ? tables.group_members as Array<Record<string, unknown>> : [];
      const safeMembers = archivedMembers.map((member) => ({
        group_id: groupId,
        user_id: member.user_id,
        role: member.user_id === user.id ? "owner" : "player",
        joined_at: member.joined_at,
      })).filter((member) => typeof member.user_id === "string");
      if (!safeMembers.some((member) => member.user_id === user.id)) {
        safeMembers.push({ group_id: groupId, user_id: user.id, role: "owner" });
      }
      const { error: membersError } = await admin.from("group_members")
        .upsert(safeMembers, { onConflict: "group_id,user_id" });
      if (membersError) throw membersError;
    }

    const restoreOrder = [
      "teams", "tournaments", "tournament_registrations", "tournament_schedule",
      "tournament_results", "tournament_teams", "tournament_matches",
      "tournament_chat_messages", "tournament_announcements", "tournament_payments",
      "payment_intents", "voice_chat_sessions", "voice_chat_participants",
      "voice_room_invites", "player_reports", "team_members",
    ];
    const restored: string[] = [];
    for (const table of restoreOrder) {
      const rows = tables[table];
      if (!Array.isArray(rows) || rows.length === 0) continue;
      const { error } = await admin.from(table).upsert(rows, { onConflict: "id" });
      if (error) throw new Error(`Kurejesha ${table} kumeshindikana: ${error.message}`);
      restored.push(table);
    }

    const { error: markError } = await admin.from("backup_export_requests")
      .update({
        restored_at: new Date().toISOString(),
        restore_count: (request.restore_count ?? 0) + 1,
      }).eq("id", backupId);
    if (markError) throw markError;

    return json({
      success: true,
      group_id: groupId,
      restored_tables: restored,
      message: existingGroup
        ? "Taarifa za Group zimeunganishwa tena. Roles za sasa zimehifadhiwa."
        : "Group limerejeshwa. Wewe ni Owner mpya; wanachama wengine wamerudishwa kama Players kwa usalama.",
    });
  } catch (error) {
    console.error("restore-backup error", error);
    return json({ error: error instanceof Error ? error.message : "Restore imeshindwa." }, 500);
  }
});
