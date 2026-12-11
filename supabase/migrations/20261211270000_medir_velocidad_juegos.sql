-- Velocidad real de los juegos HTML en cada teléfono: cada partida guarda
-- (plays.datos) los cuadros por segundo (promedio y el peor 10 %), la memoria
-- y los núcleos del teléfono, la resolución de dibujo (×10) y si usó la placa
-- de video (webgl). También las cuentas nuevas de los juegos HTML (peces,
-- intentos, cambios, segundos).
update public.app_config
   set value = jsonb_set(value, '{claves}',
     (select jsonb_agg(distinct k) from jsonb_array_elements_text(
        value -> 'claves' || '["fps", "fps_bajo", "memoria_gb", "nucleos", "resolucion", "webgl", "peces", "intentos", "cambios", "segundos"]'::jsonb) as t(k)))
 where key = 'partida_datos';
