-- Vuelven los accesorios rehechos (calzan bien) y se suma la Corona de olivo.
update public.app_config set value = jsonb_set(value, '{zones}', '[
  ["gorro-higuera", "flores", "flores-2"],
  ["rama-olivo", "sombrero-paja", "gafas-corazon"],
  ["turbante-abraham", "cayado", "panuelo-pastor", "corona-olivo"],
  ["tunica-jose", "bufanda-verde", "lentes-lectura"],
  ["pechera-aaron", "pergamino", "lampara"],
  ["tunica-pastor", "cantimplora", "mapa", "mapa-enrollado"],
  ["shofar", "banderita", "sombrero-explorador", "chaleco"],
  ["arpa-david", "honda-david", "corona", "manto-rey"],
  ["farol-belen", "alitas-angel", "gafas-estrella", "gorro-lana"],
  ["canasta-panes-peces", "chaleco-pescador", "red-pesca", "canasta-espalda", "gorra"],
  ["llave-pedro", "capa", "chaqueta", "mochila", "gafas-aviador", "antiparras", "panuelo-explorador"]
]'::jsonb)
|| '{"free": ["gorro-ovi", "gafas-sol", "bufanda-rayas", "sombrero-paja", "flores"]}'::jsonb
where key = 'accessories';

-- Devolver a cada jugador los rehechos de las zonas que ya completó.
insert into public.accessory_inventory (user_id, accessory_id)
select distinct zc.user_id, item
from public.zone_claims zc
cross join lateral jsonb_array_elements_text(
  (select c.value -> 'zones' -> (zc.zone - 1) from public.app_config c where c.key = 'accessories')
) as item
where item in ('gorro-lana', 'gorra', 'panuelo-pastor', 'chaqueta', 'cantimplora', 'corona-olivo')
on conflict do nothing;
