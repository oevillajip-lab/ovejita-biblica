-- Catálogo de accesorios en el servidor: se agregan o quitan sin compilar.
-- imagen: 'assets/...' (viene con el juego) o una URL https (se descarga y
-- queda guardada en el teléfono).
create table public.accessory_catalog (
  id text primary key,
  nombre text not null check (char_length(nombre) <= 40),
  lugar text not null,
  imagen text not null,
  ancho real not null,
  alto real not null,
  x real not null,
  y real not null,
  w real not null,
  zona integer not null default 0,
  enabled boolean not null default true,
  sort integer not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.accessory_catalog enable row level security;
create policy "accessory_catalog: ver los activos"
  on public.accessory_catalog for select
  to anon, authenticated
  using (enabled);

insert into public.accessory_catalog (id, nombre, lugar, imagen, ancho, alto, x, y, w, zona, enabled, sort) values
  ('sombrero-explorador', 'Sombrero de explorador', 'cabeza', 'assets/accesorios/cabeza/sombrero-explorador.png', 685, 313, 450, 200, 700, 7, true, 0),
  ('sombrero-paja', 'Sombrero de paja', 'cabeza', 'assets/accesorios/cabeza/sombrero-paja.png', 689, 381, 450, 215, 740, 2, true, 1),
  ('corona', 'Corona', 'cabeza', 'assets/accesorios/cabeza/corona.png', 445, 305, 450, 105, 300, 8, true, 2),
  ('flores', 'Corona de flores', 'cabeza', 'assets/accesorios/cabeza/flores.png', 559, 288, 450, 165, 580, 1, true, 3),
  ('flores-2', 'Corona de flores rosada', 'cabeza', 'assets/accesorios/cabeza/flores-2.png', 552, 255, 450, 165, 580, 1, true, 4),
  ('gafas-sol', 'Gafas de sol', 'ojos', 'assets/accesorios/ojos/gafas-sol.png', 814, 347, 450, 440, 520, 0, true, 5),
  ('gafas-aviador', 'Gafas de aviador', 'ojos', 'assets/accesorios/ojos/gafas-aviador.png', 815, 323, 450, 440, 540, 11, true, 6),
  ('gafas-estrella', 'Gafas de estrella', 'ojos', 'assets/accesorios/ojos/gafas-estrella.png', 822, 397, 450, 440, 560, 9, true, 7),
  ('gafas-corazon', 'Gafas de corazón', 'ojos', 'assets/accesorios/ojos/gafas-corazon.png', 789, 336, 450, 440, 540, 2, true, 8),
  ('lentes-lectura', 'Lentes de lectura', 'ojos', 'assets/accesorios/ojos/lentes-lectura.png', 828, 310, 450, 440, 520, 4, true, 9),
  ('antiparras', 'Antiparras', 'ojos', 'assets/accesorios/ojos/antiparras.png', 821, 382, 450, 440, 560, 11, true, 10),
  ('bufanda-verde', 'Bufanda de lana', 'cuello', 'assets/accesorios/cuello/bufanda-verde.png', 481, 562, 455, 800, 330, 4, true, 11),
  ('panuelo-explorador', 'Pañuelo de explorador', 'cuello', 'assets/accesorios/cuello/panuelo-explorador.png', 517, 413, 455, 735, 300, 11, true, 12),
  ('chaleco', 'Chaleco de explorador', 'cuerpo', 'assets/accesorios/cuerpo/chaleco.png', 477, 502, 462, 830, 540, 7, true, 13),
  ('capa', 'Capa', 'espalda', 'assets/accesorios/espalda/capa.png', 776, 525, 462, 820, 720, 11, true, 14),
  ('mochila', 'Mochila de viaje', 'espalda', 'assets/accesorios/espalda/mochila.png', 511, 571, 700, 780, 320, 11, true, 15),
  ('banderita', 'Banderita', 'mano', 'assets/accesorios/mano/banderita.png', 351, 486, 850, 780, 170, 7, true, 16),
  ('mapa-enrollado', 'Mapa enrollado', 'mano', 'assets/accesorios/mano/mapa-enrollado.png', 616, 377, 830, 880, 230, 6, true, 17),
  ('mapa', 'Mapa abierto', 'mano', 'assets/accesorios/mano/mapa.png', 734, 527, 820, 880, 300, 6, true, 18),
  ('lampara', 'Lámpara de aceite', 'mano', 'assets/accesorios/mano/lampara.png', 558, 296, 830, 900, 230, 5, true, 19),
  ('pergamino', 'Pergamino', 'mano', 'assets/accesorios/mano/pergamino.png', 328, 547, 840, 870, 130, 5, true, 20),
  ('cayado', 'Cayado de pastor', 'mano', 'assets/accesorios/mano/cayado.png', 523, 1690, 860, 760, 130, 3, true, 21),
  ('turbante-abraham', 'Turbante de Abraham', 'cabeza', 'assets/accesorios/cabeza/turbante-abraham.png', 500, 311, 455, 228, 656, 3, true, 22),
  ('gorro-higuera', 'Gorrito de higuera', 'cabeza', 'assets/accesorios/cabeza/gorro-higuera.png', 602, 261, 479, 196, 810, 1, true, 23),
  ('shofar', 'Cuerno de Jericó', 'mano', 'assets/accesorios/mano/shofar.png', 326, 222, 835, 687, 428, 7, true, 24),
  ('canasta-panes-peces', 'Canastita de panes y peces', 'mano', 'assets/accesorios/mano/canasta-panes-peces.png', 356, 324, 689, 999, 394, 10, true, 25),
  ('llave-pedro', 'Llave de Pedro', 'mano', 'assets/accesorios/mano/llave-pedro.png', 259, 482, 861, 772, 340, 11, true, 26),
  ('arpa-david', 'Arpa de David', 'mano', 'assets/accesorios/mano/arpa-david.png', 311, 374, 806, 768, 409, 8, true, 27),
  ('honda-david', 'Honda de David', 'mano', 'assets/accesorios/mano/honda-david.png', 300, 387, 655, 964, 394, 8, true, 28),
  ('rama-olivo', 'Rama de olivo con paloma', 'mano', 'assets/accesorios/mano/rama-olivo.png', 298, 265, 859, 728, 392, 2, true, 29),
  ('alitas-angel', 'Alitas de ángel', 'espalda', 'assets/accesorios/espalda/alitas-angel.png', 836, 254, 461, 707, 936, 9, true, 30),
  ('manto-rey', 'Manto de rey', 'espalda', 'assets/accesorios/espalda/manto-rey.png', 658, 442, 457, 899, 866, 8, true, 31),
  ('canasta-espalda', 'Canasta de mimbre', 'espalda', 'assets/accesorios/espalda/canasta-espalda.png', 774, 684, 455, 622, 906, 10, true, 32),
  ('red-pesca', 'Red de pesca', 'espalda', 'assets/accesorios/espalda/red-pesca.png', 448, 413, 509, 874, 589, 10, true, 33),
  ('tunica-pastor', 'Túnica de pastor', 'cuerpo', 'assets/accesorios/cuerpo/tunica-pastor.png', 422, 390, 459, 865, 556, 6, true, 34),
  ('pechera-aaron', 'Pechera de Aarón', 'cuerpo', 'assets/accesorios/cuerpo/pechera-aaron.png', 484, 373, 457, 855, 636, 5, true, 35),
  ('chaleco-pescador', 'Chaleco de pescador', 'cuerpo', 'assets/accesorios/cuerpo/chaleco-pescador.png', 405, 388, 474, 863, 533, 10, true, 36),
  ('tunica-jose', 'Túnica de José', 'cuerpo', 'assets/accesorios/cuerpo/tunica-jose.png', 461, 386, 458, 861, 607, 4, true, 37),
  ('farol-belen', 'Farolito de Belén', 'mano', 'assets/accesorios/mano/farol-belen.png', 288, 560, 797, 789, 323, 9, true, 38),
  ('gorro-ovi', 'Gorrito OVI', 'cabeza', 'assets/accesorios/cabeza/gorro-ovi.png', 518, 288, 457, 230, 650, 0, false, 39),
  ('gorro-lana', 'Gorro de lana', 'cabeza', 'assets/accesorios/cabeza/gorro-lana.png', 515, 313, 450, 215, 651, 9, false, 40),
  ('gorra', 'Gorra', 'cabeza', 'assets/accesorios/cabeza/gorra.png', 460, 282, 463, 217, 577, 10, false, 41),
  ('panuelo-pastor', 'Pañuelo de pastor', 'cabeza', 'assets/accesorios/cabeza/panuelo-pastor.png', 640, 500, 457, 395, 780, 3, false, 42),
  ('bufanda-rayas', 'Bufanda a rayas', 'cuello', 'assets/accesorios/cuello/bufanda-rayas.png', 430, 280, 455, 735, 470, 0, true, 43),
  ('chaqueta', 'Chaleco rojo', 'cuerpo', 'assets/accesorios/cuerpo/chaqueta.png', 389, 298, 460, 850, 560, 11, false, 44),
  ('cantimplora', 'Cantimplora', 'mano', 'assets/accesorios/mano/cantimplora.png', 449, 378, 540, 870, 520, 6, true, 45),
  ('corona-olivo', 'Corona de olivo', 'cabeza', 'assets/accesorios/cabeza/corona-olivo.png', 534, 182, 455, 175, 620, 2, false, 46);

-- Los que no calzaron bien quedan apagados y fuera de los premios.
do $$
declare
  removed text[] := array['corona-olivo', 'gorro-ovi', 'gorro-lana', 'gorra', 'panuelo-pastor', 'chaqueta'];
begin
  update public.app_config c
  set value = jsonb_set(
    jsonb_set(c.value, '{free}', '["gafas-sol", "bufanda-rayas", "sombrero-paja", "flores"]'::jsonb),
    '{zones}',
    (
      select coalesce(jsonb_agg(
        (
          select coalesce(jsonb_agg(x order by xi), '[]'::jsonb)
          from jsonb_array_elements(z) with ordinality as t(x, xi)
          where not (x #>> '{}' = any(removed))
        ) order by zi
      ), '[]'::jsonb)
      from jsonb_array_elements(c.value -> 'zones') with ordinality as s(z, zi)
    )
  )
  where c.key = 'accessories';

  update public.mascots m
  set equipped_accessories = (
    select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb)
    from jsonb_each(coalesce(m.equipped_accessories, '{}'::jsonb)) e
    where not (e.value #>> '{}' = any(removed))
  )
  where exists (
    select 1 from jsonb_each(coalesce(m.equipped_accessories, '{}'::jsonb)) e
    where e.value #>> '{}' = any(removed)
  );
end $$;
