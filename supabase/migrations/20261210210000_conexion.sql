-- Cómo maneja la app la señal (sin compilar): cuánto espera al servidor
-- antes de seguir sin conexión y, con señal mala, cada cuánto vuelve a
-- probar en segundo plano. Sin red la app ni consulta.
insert into public.app_config (key, value, description)
values ('conexion', '{"espera_ms": 3000, "reintento_min": 5}'::jsonb,
        'Señal: espera_ms (cuánto se espera al servidor antes de entrar sin conexión) y reintento_min (con señal mala, cada cuánto se vuelve a probar).')
on conflict (key) do nothing;
