-- Las funciones de los triggers no deben poder llamarse desde la API.
-- (Aviso del asesor de seguridad de Supabase.)
revoke execute on function public.create_wallet_for_new_user() from public, anon, authenticated;
revoke execute on function public.touch_updated_at() from public, anon, authenticated;
