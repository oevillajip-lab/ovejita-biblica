-- Desafíos: hasta 6 esperando y 4 horas para jugar (antes 3 y 24). Los que
-- ya estaban abiertos también pasan a vencer a las 4 horas de enviados: el
-- barrido de cada 10 minutos los cierra y avisa «no jugó».
update public.app_config
  set value = value || '{"cola_max": 6, "vence_horas": 4}'::jsonb
  where key = 'desafios';

update public.desafios
  set vence = enviado + interval '4 hours'
  where estado in ('esperando', 'rival')
    and enviado is not null
    and vence > enviado + interval '4 hours';
