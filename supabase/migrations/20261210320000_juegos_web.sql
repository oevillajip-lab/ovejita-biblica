-- Juegos web: un juego nuevo es una fila de games con config.web (nombre,
-- descripción, portada, acostado...) y sus archivos en
-- contenido/recursos/assets/juegos_web/<id>/. No hace falta compilar.
--
-- «Solo probadores»: el juego se ve únicamente en las cuentas de prueba
-- (app_config.testers) hasta que se le saca la marca.

alter table public.games add column if not exists solo_probadores boolean not null default false;

-- ¿La cuenta que pregunta es de prueba? (la de adentro no se puede llamar
-- desde el teléfono; esta solo responde por uno mismo).
create or replace function public.veo_juegos_de_prueba()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null and public._fuera_de_competencia(auth.uid());
$$;
revoke all on function public.veo_juegos_de_prueba() from public;
grant execute on function public.veo_juegos_de_prueba() to anon, authenticated;

drop policy if exists "games: lectura pública" on public.games;
create policy "games: lectura pública"
  on public.games for select
  to anon, authenticated
  using (not solo_probadores or public.veo_juegos_de_prueba());

-- El primero: la pesca milagrosa (prototipo, solo para probar).
insert into public.games (id, name, enabled, sort_order, solo_probadores, config)
values ('pesca_milagrosa', 'La pesca milagrosa', true, 30, true,
        '{"web": {"nombre": "La pesca milagrosa", "descripcion": "Tira la red y junta los peces. ¡Echa la red a la derecha!", "portada": null, "horizontal": true}}'::jsonb)
on conflict (id) do update
  set enabled = true, solo_probadores = true, config = excluded.config;

-- Sus puntos (los valida el servidor, como en todos los juegos).
update public.app_config
  set value = value || '{"pesca_milagrosa": {"puntos": {"pez": 10, "pez_grande": 30, "red_llena": 100, "espiga": 10, "talento": 50}, "tope_min": {"red_llena": 4}}}'::jsonb
  where key = 'puntaje' and not (value ? 'pesca_milagrosa');
