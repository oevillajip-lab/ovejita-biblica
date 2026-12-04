-- Textos con valores: en un mensaje del servidor, {{clave.ruta}} se cambia
-- por el valor de app_config (las listas se cuentan desde 0). Así un texto
-- nunca queda con un número viejo: se cambia el valor y el texto lo sigue.
-- Lo mismo hace scripts/valores.py con las ayudas de contenido/ al publicar.

create or replace function public._valor_texto(p_ruta text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  partes text[] := string_to_array(p_ruta, '.');
  v jsonb;
begin
  select value #> partes[2:] into v from public.app_config where key = partes[1];
  if v is null then
    return '{{' || p_ruta || '}}';
  end if;
  if jsonb_typeof(v) = 'number' and v::text ~ '^-?\d+$' then
    -- Punto de miles: 35000 → 35.000.
    return regexp_replace(reverse(regexp_replace(reverse(v::text), '(\d{3})(?=\d)', '\1.', 'g')), '^-\.', '-');
  end if;
  if jsonb_typeof(v) = 'number' then
    return replace(v::text, '.', ',');
  end if;
  if jsonb_typeof(v) = 'boolean' then
    return case when v::text = 'true' then 'sí' else 'no' end;
  end if;
  return v #>> '{}';
end;
$$;
revoke execute on function public._valor_texto(text) from public, anon, authenticated;

create or replace function public._texto_con_valores(p_texto text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t text := p_texto;
  m text[];
begin
  if t is null or position('{{' in t) = 0 then
    return t;
  end if;
  for m in select regexp_matches(p_texto, '\{\{\s*([A-Za-z0-9_.]+)\s*\}\}', 'g') loop
    t := regexp_replace(t, '\{\{\s*' || replace(m[1], '.', '\.') || '\s*\}\}', public._valor_texto(m[1]), 'g');
  end loop;
  return t;
end;
$$;
revoke execute on function public._texto_con_valores(text) from public, anon, authenticated;

-- Los textos del servidor ya salen con los valores de hoy.
create or replace function public.mensajes_motivos()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_object_agg(m.motivo, public._texto_con_valores(m.texto)), '{}'::jsonb)
  from public.mensajes_servidor m;
$$;
revoke execute on function public.mensajes_motivos() from public;
grant execute on function public.mensajes_motivos() to anon, authenticated;

-- La página web: datos públicos del juego que cambian solos (zonas,
-- historias, lecturas, última versión publicada). Nada de jugadores.
create or replace function public.web_valores()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'zonas', (select jsonb_array_length(value -> 'zone_ids') from public.app_config where key = 'map'),
    'historias', (select count(*) from public.stories where enabled),
    'lectura_segundos', (select value #> '{lectura,pasaje_segundos}' from public.app_config where key = 'economia'),
    'lecturas_por_dia', (select value -> 'lectura_por_dia' from public.app_config where key = 'lamparas'),
    'rebano_max', (select value -> 'max_miembros' from public.app_config where key = 'rebanos'),
    'version', (select value ->> 'version' from public.app_config where key = 'app_release'),
    'publicada', (select value ->> 'published_at' from public.app_config where key = 'app_release'));
$$;
revoke execute on function public.web_valores() from public;
grant execute on function public.web_valores() to anon, authenticated;

update public.mensajes_servidor set texto = 'El reto dura entre {{semillas.reto.dias_min}} y {{semillas.reto.dias_max}} días.'
  where motivo = 'dias_invalidos';
update public.mensajes_servidor set texto = 'El examen se abre al terminar la lectura y dura {{semillas.reto.examen_horas}} horas.'
  where motivo = 'fuera_de_tiempo';
update public.mensajes_servidor set texto = 'La competencia es de hasta {{competencias.rebanos_max}} rebaños de tu grupo (contando el tuyo), con suficientes miembros.'
  where motivo = 'rebanos_invalidos';

-- Textos de la app que llevan números: viven acá con sus valores.
insert into public.mensajes_servidor (motivo, texto) values
  ('texto_rechazo_desafio', '{nombre} no gana nada y podrá desafiarte en {{desafios.rechazo_horas}} horas.'),
  ('texto_lamparas_recarga', 'Se enciende una cada {{economia.lamparas.recarga_min}} minutos.')
on conflict (motivo) do update set texto = excluded.texto;
