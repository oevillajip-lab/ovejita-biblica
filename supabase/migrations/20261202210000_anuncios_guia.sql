-- Avisos que abren una guía por pasos (guias.json del contenido, sección
-- «guias»): con «guia» la tarjeta del inicio tiene el botón «Ver guía»; con
-- «abrir» además la guía sale sola al entrar (una vez por jugador).
alter table public.anuncios
  add column guia text check (guia ~ '^[a-z0-9_-]{1,40}$'),
  add column abrir boolean not null default false;

create or replace function public.anuncios_activos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id, 'titulo', a.titulo, 'texto', a.texto, 'imagen', a.imagen, 'hasta', a.hasta,
    'guia', a.guia, 'abrir', a.abrir)
    order by a.desde desc), '[]'::jsonb)
  from public.anuncios a
  where now() between a.desde and a.hasta
    and (a.edades is null or cardinality(a.edades) = 0
         or (select p.age_group from public.profiles p where p.user_id = auth.uid()) = any (a.edades))
    and not exists (select 1 from public.anuncios_cerrados c
                    where c.anuncio_id = a.id and c.user_id = auth.uid());
$$;
