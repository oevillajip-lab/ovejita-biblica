-- ¡Salta!: sus números viven en el servidor y son todos números.
reset role;

select pg_temp.debe((select config -> 'web' ? 'salta' from public.games where id = 'salta'),
  '¡Salta! tiene sus perillas en games.config.web.salta');

-- Las que cambian de verdad cómo se juega: si falta alguna, el juego usa su
-- defecto y deja de poder tocarse desde acá, que es justo lo que no queremos.
do $$
declare
  falta text;
  claves text[] := array['alto_base', 'alto_por_nivel', 'corazones',
    'prob_resorte', 'prob_nube', 'impulso_nube', 'impulso_resorte',
    'rocas_desde_nivel', 'roca_cada', 'roca_velocidad',
    'nubes_que_se_mueven_desde', 'prob_premio', 'prob_talento',
    'dificultad_por_nivel', 'salto'];
begin
  foreach falta in array claves loop
    if not (select config -> 'web' -> 'salta' ? falta from public.games where id = 'salta') then
      raise exception 'FALLA: a ¡Salta! le falta la perilla «%» en el servidor', falta;
    end if;
  end loop;
end $$;
select pg_temp.debe(true, 'están todas las perillas que cambian cómo se juega');

-- Todas numéricas: un texto ahí adentro lo ignora el juego sin avisar.
select pg_temp.debe(not exists (
    select 1 from public.games g, jsonb_each(g.config -> 'web' -> 'salta') e
     where g.id = 'salta' and jsonb_typeof(e.value) <> 'number'),
  'todas las perillas son números');

-- Valores con sentido: el monte sube, hay al menos un corazón y las
-- probabilidades están entre 0 y 1.
select pg_temp.debe((select (config -> 'web' -> 'salta' ->> 'corazones')::int from public.games where id = 'salta') >= 1,
  'hay al menos un corazón');
select pg_temp.debe((select (config -> 'web' -> 'salta' ->> 'alto_base')::numeric from public.games where id = 'salta') > 0,
  'el monte tiene alto');
select pg_temp.debe(not exists (
    select 1 from public.games g, jsonb_each(g.config -> 'web' -> 'salta') e
     where g.id = 'salta' and e.key like 'prob\_%'
       and (e.value::numeric < 0 or e.value::numeric > 1)),
  'las probabilidades están entre 0 y 1');
