-- Panel: la lista de juegos para elegir en un reto (en vez de escribir el id).
create or replace function public.panel_juegos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when not public._es_admin() then '[]'::jsonb else
    jsonb_build_array(
      jsonb_build_object('id', 'todos', 'nombre', 'Cualquier juego'),
      jsonb_build_object('id', 'parada', 'nombre', 'Paradas de la Aventura'),
      jsonb_build_object('id', 'trivia', 'nombre', 'Trivia'))
    || coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'nombre', g.name)
                                  order by g.sort_order, g.name)
                   from public.games g
                  where g.enabled and g.id not in ('trivia', 'parada', 'todos')), '[]'::jsonb)
  end;
$$;
grant execute on function public.panel_juegos() to authenticated;
