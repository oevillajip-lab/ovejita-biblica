-- La Biblia entera: de 19 mundos a 33.
--
-- Se meten 14 mundos en el medio para que no queden saltos: Isaac y Jacob,
-- José, el tabernáculo, Moab, Samuel, Salomón, el reino dividido, Isaías,
-- Jeremías, Ezequiel, el regreso, Job, los salmos y las cartas.
--
-- Esto antes habría roto el avance de todos, porque las paradas se contaban
-- por posición. Ya no: desde la migración del avance por nombre, insertar un
-- mundo manda al jugador a él y después saltea solo lo que ya hizo.
--
-- Los accesorios y medallas que se ganan «por zona» ya fueron remapeados a
-- su número nuevo en contenido/accesorios/<lugar>/bloqueados/zona-N/.

update public.app_config
   set value = value
     || jsonb_build_object('zone_ids', '["eden", "caida", "diluvio", "babel", "abraham", "jacob", "jose", "egipto", "sinai", "tabernaculo", "desierto", "moab", "jerico", "jueces", "samuel", "david", "salomon", "reino-dividido", "elias", "isaias", "jeremias", "ezequiel", "profetas", "regreso", "job", "salmos", "belen", "galilea", "pascua", "iglesia", "pablo", "cartas", "apocalipsis"]'::jsonb)
     || jsonb_build_object('zone_stops', '[6, 6, 6, 6, 6, 6, 6, 6, 7, 6, 6, 6, 5, 6, 6, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 5, 6, 5, 6, 6, 6, 6]'::jsonb)
 where key = 'map';

-- El avance de cada jugador se recalcula contra el orden nuevo: al que le
-- falta un mundo insertado, lo manda ahí.
do $$
declare
  r record;
begin
  for r in select user_id, slot from public.map_progress loop
    perform public._avance_recalcular(r.user_id, r.slot);
  end loop;
end
$$;
