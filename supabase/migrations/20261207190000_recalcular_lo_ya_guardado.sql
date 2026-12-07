-- Pasar el avance guardado al cálculo nuevo.
--
-- La migración del avance por nombre llenó map_paradas_hechas, pero dejó
-- map_progress con los números viejos. Acá se recalcula para todos, una vez.
--
-- Efecto esperado: los que habían pasado del Edén vuelven a Caída, el mundo
-- que se insertó y nunca jugaron. Lo que ya tenían hecho queda hecho: al
-- terminar Caída saltan a Babel, y de ahí para adelante se saltean solos
-- todos los mundos que ya habían completado.

do $$
declare
  r record;
begin
  for r in select user_id, slot from public.map_progress loop
    perform public._avance_recalcular(r.user_id, r.slot);
  end loop;
end
$$;
