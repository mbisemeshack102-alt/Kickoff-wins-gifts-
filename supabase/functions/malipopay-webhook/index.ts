import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function equalHex(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

async function validSignature(raw: string, header: string, secret: string): Promise<boolean> {
  const provided = header.replace(/^sha256=/i, "").trim().toLowerCase();
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(raw));
  const expected = Array.from(new Uint8Array(signature))
    .map((byte) => byte.toString(16).padStart(2, "0")).join("");
  return equalHex(provided, expected);
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const secret = Deno.env.get("MALIPOPAY_WEBHOOK_SECRET") || "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  if (!secret || !supabaseUrl || !serviceKey) return new Response("Webhook not configured", { status: 503 });

  const raw = await req.text();
  const signature = req.headers.get("X-Malipopay-Signature") || "";
  if (!signature || !(await validSignature(raw, signature, secret))) {
    return new Response("Invalid signature", { status: 401 });
  }

  let event: Record<string, unknown>;
  try { event = JSON.parse(raw); } catch { return new Response("Invalid JSON", { status: 400 }); }
  if (event.service !== "Collection" || event.type !== "CHARGE") {
    return new Response(JSON.stringify({ received: true, ignored: true }), { status: 200 });
  }

  const customerReference = String(event.customerReference || "");
  const providerReference = String(event.reference || "");
  const eventName = String(event.event || "");
  const providerStatus = String(event.status || "");
  const amount = Number(event.amount || 0);
  if (!customerReference || !providerReference) return new Response("Missing payment reference", { status: 400 });

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: payment, error } = await admin.from("payment_intents")
    .select("id,tournament_id,user_id,amount_minor,status,provider_reference")
    .eq("checkout_reference", customerReference)
    .maybeSingle();
  if (error || !payment) return new Response("Payment not found", { status: 404 });
  if (payment.provider_reference !== providerReference) return new Response("Reference mismatch", { status: 409 });
  if (payment.status === "paid" || payment.status === "refunded") {
    return new Response(JSON.stringify({ received: true, duplicate: true }), { status: 200 });
  }

  let nextStatus = String(payment.status);
  if (eventName === "payment.confirmed" && ["SUCCESSFUL", "PAID", "PARTIAL"].includes(providerStatus)) {
    if (providerStatus === "PARTIAL" || !Number.isSafeInteger(amount) || amount < Number(payment.amount_minor)) {
      await admin.from("payment_intents").update({
        paid_amount: Math.max(0, Math.trunc(amount)),
        provider_status: "PARTIAL - awaiting full amount",
      }).eq("id", payment.id);
      return new Response(JSON.stringify({ received: true, partial: true }), { status: 200 });
    }
    nextStatus = "paid";
  } else if (eventName === "payment.failed") {
    nextStatus = "failed";
  } else if (eventName === "payment.refunded") {
    nextStatus = "refunded";
  } else {
    return new Response(JSON.stringify({ received: true, pending: true }), { status: 200 });
  }

  const { error: updateError } = await admin.from("payment_intents").update({
    status: nextStatus,
    paid_amount: Math.max(0, Math.trunc(amount)),
    provider_status: providerStatus,
    provider_transaction_id: String(event.transactionId || "").slice(0, 200) || null,
    updated_at: new Date().toISOString(),
  }).eq("id", payment.id);

  if (updateError) return new Response("Could not update payment", { status: 500 });
  return new Response(JSON.stringify({ received: true, status: nextStatus }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});