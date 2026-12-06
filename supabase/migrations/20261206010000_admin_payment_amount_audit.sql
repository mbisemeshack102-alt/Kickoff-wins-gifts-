-- Permit tournament admins to record the settled amount alongside manual approval.
grant update (paid_amount) on public.payment_intents to authenticated;