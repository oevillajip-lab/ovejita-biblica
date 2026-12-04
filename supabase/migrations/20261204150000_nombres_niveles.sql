-- Nombres nuevos de los niveles por Pasos: los anteriores (Corderito,
-- Peregrino, Sabio, Pastor) se confundían con las ligas de desafíos. El
-- último es el nivel especial de los que llegan al máximo. Se siguen
-- cambiando desde app_config 'economy' → levels, sin compilar.
update public.app_config set value = jsonb_set(value, '{levels}',
  '["Semillita", "Oyente", "Caminante", "Aprendiz", "Explorador", "Sembrador", "Pescador", "Mensajero", "Discípulo", "Siervo fiel", "Siervo fiel de oro"]'::jsonb)
where key = 'economy';
