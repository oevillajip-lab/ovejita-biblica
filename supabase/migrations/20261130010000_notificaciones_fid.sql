-- Los teléfonos se registran con el ID de instalación de Firebase (FID).
comment on table public.push_tokens is
  'ID de instalación de Firebase (FID) de cada teléfono, destino de los avisos.';

create or replace function public.unregister_push_token(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_tokens where token = p_token and user_id = auth.uid();
$$;
revoke all on function public.unregister_push_token(text) from public, anon;
grant execute on function public.unregister_push_token(text) to authenticated;
