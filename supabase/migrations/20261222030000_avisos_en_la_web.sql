-- Avisos (notificaciones) también en la web app (iPhone con el ícono en la
-- pantalla de inicio, Android y computadora). Cada destino guarda de qué
-- equipo es, así el aviso de «Nueva versión» (instalar la APK) no les llega
-- a los navegadores: la web se pone al día sola.
--
-- Compatible con la APK publicada: sigue llamando register_push_token(p_token)
-- y queda como 'android'. La web llama la versión con p_plataforma.

alter table public.push_tokens
  add column if not exists plataforma text not null default 'android';

alter table public.push_tokens
  drop constraint if exists push_tokens_plataforma_valida;
alter table public.push_tokens
  add constraint push_tokens_plataforma_valida check (plataforma in ('android', 'ios', 'web'));

create or replace function public.register_push_token(p_token text, p_plataforma text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or p_token is null or char_length(p_token) > 4096
     or p_plataforma not in ('android', 'ios', 'web') then
    return;
  end if;
  insert into public.push_tokens (token, user_id, plataforma)
  values (p_token, auth.uid(), p_plataforma)
  on conflict (token) do update
    set user_id = excluded.user_id, plataforma = excluded.plataforma, updated_at = now();
end;
$$;
revoke all on function public.register_push_token(text, text) from public, anon;
grant execute on function public.register_push_token(text, text) to authenticated;
