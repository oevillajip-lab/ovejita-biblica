-- Los avisos de logros que se guardaron ANTES de que llevaran su medalla
-- tienen un destino general («logros»): al tocarlos abrían la pantalla en
-- cualquier grupo, sin mostrar cuál. Cada aviso se creó en la misma
-- transacción que la medalla (logros_ganados.ganado), así que se la vuelve a
-- encontrar por esa hora y el aviso pasa a llevar «logro:<ids>».
create or replace function public._destinos_de_logros_viejos()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  n integer;
begin
  with ids as (
    select a.id as aviso, string_agg(g.logro, ',' order by g.logro) as logros
      from public.avisos a
      join public.logros_ganados g
        on g.user_id = a.user_id
       and g.ganado between a.creado - interval '2 seconds' and a.creado + interval '2 seconds'
     where a.tipo = 'logro'
       and a.datos ->> 'destino' = 'logros'
     group by a.id
  )
  update public.avisos a
     set datos = a.datos || jsonb_build_object('destino', 'logro:' || ids.logros)
    from ids
   where a.id = ids.aviso;
  get diagnostics n = row_count;
  return n;
end;
$$;
revoke execute on function public._destinos_de_logros_viejos() from public, anon, authenticated;

select public._destinos_de_logros_viejos();
