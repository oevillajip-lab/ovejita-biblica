-- La app se ponía «sin conexión» con internet funcionando: 3 s por consulta
-- era poco para un teléfono (conexión nueva, renovar la sesión). Cada botón
-- espera hasta 6 s, y antes de pasar a sin conexión se espera 8 s.
update public.app_config
   set value = value || jsonb_build_object('limite_ms', 6000, 'espera_ms', 8000)
 where key = 'conexion';
