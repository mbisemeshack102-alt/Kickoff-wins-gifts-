import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { success: false, error: "Method not allowed" });

  const authHeader = req.headers.get("Authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return reply(401, { success: false, error: "Ingia kwanza." });

  const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  const apiToken = Deno.env.get("MALIPOPAY_API_TOKEN") || "";
  if (!supabaseUrl || !anonKey || !serviceKey || !apiToken) {
    return reply(503, { success: false, error: "Malipo hayajasanidiwa bado. Admin aweke MALIPOPAY_API_TOKEN kwenye Supabase Secrets." });
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return reply(401, { success: false, error: "Session si halali. Ingia tena." });

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return reply(400, { success: false, error: "JSON si sahihi." }); }

  const tournamentId = String(body.tournament_id || "");
  const method = String(body.method || "");
  const phone = String(body.phone || "").replace(/[^\d]/g, "");
  if (!tournamentId || !["mpesa", "card"].includes(method)) {
    return reply(400, { success: false, error: "Taarifa za malipo hazijakamilika." });
  }
  if (method === "mpesa" && !/^255\d{9}$/.test(phone)) {
    return reply(400, { success: false, error: "Tumia namba ya simu ya Tanzania: 255XXXXXXXXX." });
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: tournament, error: tournamentError } = await admin
    .from("tournaments")
    .select("id,title,entry_fee_tzs,status")
    .eq("id", tournamentId)
    .maybeSingle();

  if (tournamentError || !tournament) return reply(404, { success: false, error: "Mashindano hayajapatikana." });
  if (tournament.status !== "open") return reply(409, { success: false, error: "Mashindano hayapokei washiriki." });
  const amount = Number(tournament.entry_fee_tzs || 0);
  if (!Number.isSafeInteger(amount) || amount <= 0) return reply(400, { success: false, error: "Mashindano haya hayana ada ya malipo." });

  const { data: existingPaid } = await admin.from("payment_intents")
    .select("id").eq("tournament_id", tournamentId)
    .eq("user_id", userData.user.id).eq("status", "paid").limit(1).maybeSingle();
  if (existingPaid) return reply(409, { success: false, error: "Malipo tayari yamepokelewa. Bonyeza Jiandikishe tena." });

  const { data: existingOpen } = await admin.from("payment_intents")
    .select("id,checkout_url,status")
    .eq("tournament_id", tournamentId)
    .eq("user_id", userData.user.id)
    .in("status", ["pending", "processing"])
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (existingOpen) {
    return reply(200, {
      success: true,
      payment_id: existingOpen.id,
      status: existingOpen.status,
      checkout_url: existingOpen.checkout_url || null,
      message: "Ombi la malipo tayari lipo. Kamilisha hilo kwanza; hatutaunda ombi la pili.",
    });
  }

  const { data: revenueCheck, error: revenueError } = await userClient.rpc(
    "check_tournament_revenue_limit",
    { p_tournament_id: tournamentId, p_amount_tzs: amount },
  );
  if (revenueError) {
    return reply(409, { success: false, error: "Imeshindikana kuthibitisha kikomo cha kifurushi. Jaribu tena." });
  }
  if (!revenueCheck || revenueCheck.allowed !== true) {
    const reason = String(revenueCheck?.reason || "");
    const message = reason === "income_report_required"
      ? "INCOME_REPORT_REQUIRED"
      : reason === "subscription_required"
        ? "SUBSCRIPTION_REQUIRED"
        : "PLAN_LIMIT_REACHED";
    return reply(409, {
      success: false,
      error: message,
      error_code: message,
      revenue_status: revenueCheck || null,
      upgrade_required: reason === "plan_limit_reached",
    });
  }

  const paymentId = crypto.randomUUID();
  const { error: insertError } = await admin.from("payment_intents").insert({
    id: paymentId,
    tournament_id: tournamentId,
    user_id: userData.user.id,
    provider: method,
    amount_minor: amount,
    currency: "TZS",
    status: "pending",
    checkout_reference: paymentId,
    customer_phone: method === "mpesa" ? phone : null,
  });
  if (insertError) {
    const text = String(insertError.message || "");
    const code = text.includes("INCOME_REPORT_REQUIRED") ? "INCOME_REPORT_REQUIRED"
      : text.includes("SUBSCRIPTION_REQUIRED") ? "SUBSCRIPTION_REQUIRED"
      : text.includes("PLAN_LIMIT_REACHED") ? "PLAN_LIMIT_REACHED" : "PAYMENT_CREATE_FAILED";
    return reply(code === "PAYMENT_CREATE_FAILED" ? 500 : 409, {
      success: false, error: code, error_code: code,
    });
  }

  try {
    let endpoint: string;
    let payload: Record<string, unknown>;
    if (method === "mpesa") {
      endpoint = "https://core-prod.malipopay.co.tz/api/v2/payment/collection";
      payload = {
        reference: paymentId,
        description: "Tournament entry: " + String(tournament.title),
        amount,
        service: "mobile",
        account: phone,
        amountType: "FULL",
        push: true,
      };
    } else {
      endpoint = "https://core-prod.malipopay.co.tz/api/v1/payment/card/intent";
      payload = {
        amount,
        currency: "TZS",
        description: "Tournament entry: " + String(tournament.title),
        customerReference: paymentId,
      };
    }

    const providerResponse = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json", "Accept": "application/json", "apiToken": apiToken },
      body: JSON.stringify(payload),
    });
    const result = await providerResponse.json().catch(() => ({}));
    if (!providerResponse.ok || result.success !== true || !result.data) {
      await admin.from("payment_intents").update({
        status: "failed",
        provider_status: String(result.message || "Provider rejected request").slice(0, 500),
      }).eq("id", paymentId);
      return reply(502, { success: false, error: String(result.message || "Malipo yamekataliwa na mtoa huduma.") });
    }

    const providerRef = String(result.data.reference || "");
    const checkoutUrl = String(result.data.checkoutUrl || result.data.link || "");
    if (!providerRef) {
      await admin.from("payment_intents").update({ status: "failed", provider_status: "Missing provider reference" }).eq("id", paymentId);
      return reply(502, { success: false, error: "Mtoa huduma hakurudisha payment reference." });
    }

    await admin.from("payment_intents").update({
      status: "processing",
      provider_reference: providerRef,
      checkout_url: checkoutUrl || null,
      provider_status: String(result.data.status || "PROCESSING"),
    }).eq("id", paymentId);

    return reply(200, {
      success: true,
      payment_id: paymentId,
      status: "processing",
      checkout_url: checkoutUrl || null,
      message: method === "mpesa" ? "Thibitisha ombi la malipo kwenye simu yako." : "Fungua ukurasa salama wa kadi kukamilisha malipo.",
    });
  } catch (_error) {
    await admin.from("payment_intents").update({ status: "failed", provider_status: "Provider connection error" }).eq("id", paymentId);
    return reply(502, { success: false, error: "Imeshindikana kuwasiliana na mfumo wa malipo. Jaribu tena." });
  }
});