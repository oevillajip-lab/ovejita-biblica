-- El rebaño del creador tampoco se lista.
--
-- El dueño ya está fuera de las listas y del ranking de jugadores, pero su
-- rebaño seguía apareciendo en los rankings de rebaños.
--
-- El nombre igual queda reservado: rebano_crear compara el nombre nuevo
-- contra todos los rebaños, visibles u ocultos, así que nadie puede crear
-- otro «La Pieba». Eso ya funcionaba y no se toca.


-- ----------------------------------------------------------------
create or replace function public.rebano_ranking()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with lista as (
    select r.*, rank() over (order by r.perlas desc) as puesto,
      (select count(*) from public.rebano_miembros m where m.rebano_id = r.id) as miembros
    from public.rebanos r
    where r.grupo = public._grupo_edad(auth.uid())
      -- El rebaño del creador no se lista.
      and not public._fuera_de_competencia(r.dueno)
  )
  select jsonb_build_object(
    'rangos', public._rebano_cfg() -> 'rangos',
    'lista', coalesce((
      select jsonb_agg(jsonb_build_object(
        'puesto', l.puesto, 'id', l.id, 'nombre', l.nombre, 'perlas', l.perlas,
        'rango', public._rebano_rango_de(l.id), 'miembros', l.miembros,
        'es_mio', l.id = public._rebano_de(auth.uid())) order by l.puesto, l.nombre)
      from (select * from lista order by puesto limit 100) l), '[]'::jsonb),
    'mio', (select jsonb_build_object('puesto', l.puesto, 'perlas', l.perlas)
            from lista l where l.id = public._rebano_de(auth.uid())))
  where auth.uid() is not null;
$$;

-- ----------------------------------------------------------------
create or replace function public.liga_sabiduria(p_general boolean default false)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with lista as (
    select r.id, r.nombre,
           public._rebano_semillas(r.id, not p_general) as semillas,
           public._rebano_semillas(r.id, false) as total
    from public.rebanos r
    where r.grupo = public._grupo_edad(auth.uid())
      -- El rebaño del creador no se lista.
      and not public._fuera_de_competencia(r.dueno)
  ), puestos as (
    select l.*, rank() over (order by l.semillas desc) as puesto from lista l where l.semillas > 0
  )
  select jsonb_build_object(
    'general', p_general,
    'lista', coalesce((
      select jsonb_agg(jsonb_build_object(
        'puesto', p.puesto, 'id', p.id, 'nombre', p.nombre, 'semillas', p.semillas,
        'titulo', public._rebano_titulo_de(p.id), 'es_mio', p.id = public._rebano_de(auth.uid()))
        order by p.puesto, p.nombre)
      from (select * from puestos order by puesto limit 100) p), '[]'::jsonb),
    'mio', (select jsonb_build_object('puesto', p.puesto, 'semillas', p.semillas)
            from puestos p where p.id = public._rebano_de(auth.uid())))
  where auth.uid() is not null;
$$;