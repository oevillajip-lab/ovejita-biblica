-- Con señal satelital (cortes de un par de segundos) la app pasaba a «sin
-- conexión» al primer corte (medía con 3 s) y no volvía a probar por 5
-- minutos. Ahora, antes de darse por desconectada, espera hasta 6 s, y si se
-- fue, prueba de nuevo a cada minuto. Los botones siguen esperando como
-- mucho 3 s (limite_ms).
update public.app_config
   set value = value || '{"espera_ms": 6000, "reintento_min": 1}'::jsonb
 where key = 'conexion';
