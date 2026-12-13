-- Qué juegos se pueden desafiar ya no está escrito en la app: la lista,
-- con nombres, reglas y cómo se muestra la marca, vive acá
-- (app_config desafios.juegos). Los minijuegos se abren del catálogo de la
-- app por su id: si el juego está en HTML (games.config.web), se juega el
-- HTML. Sumar o sacar un juego de los desafíos es cambiar esta lista (y, si
-- es un minijuego nuevo, sus reglas de marca en desafio_mini_terminar).

update public.app_config
   set value = value || jsonb_build_object('juegos', jsonb_build_array(
     jsonb_build_object('id', 'trivia', 'tipo', 'preguntas', 'nombre', 'Trivia', 'corto', 'Trivia',
       'reglas', 'Juegas tú primero, hasta tu primer error. Después le toca a tu rival con las mismas preguntas. Gana el que acierta más; si empatan, el que respondió más rápido.'),
     jsonb_build_object('id', 'girar', 'tipo', 'preguntas', 'ruleta', true, 'nombre', '¡A girar!', 'corto', '¡A girar!',
       'reglas', 'Juegas tú primero, hasta tu primer error. Después le toca a tu rival con las mismas preguntas. Gana el que acierta más; si empatan, el que respondió más rápido.'),
     jsonb_build_object('id', 'laberinto', 'tipo', 'mini', 'marca', 'tiempo', 'nombre', 'El laberinto', 'corto', 'Laberinto',
       'reglas', 'Los dos juegan el mismo laberinto. Gana el que sale más rápido; si empatan, el que perdió menos corazones y después el que juntó más espigas.'),
     jsonb_build_object('id', 'memoria', 'tipo', 'mini', 'marca', 'tiempo', 'nombre', 'Memoria', 'corto', 'Memoria',
       'reglas', 'Las mismas cartas para los dos. Gana el que encuentra todas las parejas más rápido; si empatan, el que usó menos intentos.'),
     jsonb_build_object('id', 'bloques', 'tipo', 'mini', 'marca', 'tiempo_extra', 'unidad', jsonb_build_array('línea', 'líneas'),
       'nombre', 'Bloques del templo', 'corto', 'Bloques',
       'reglas', 'Las mismas piedras para los dos. Gana el que aguanta más tiempo; si empatan, el que hizo más filas y después el que puso más piezas.'),
     jsonb_build_object('id', 'honda', 'tipo', 'mini', 'marca', 'puntos', 'unidad', jsonb_build_array('punto', 'puntos'),
       'nombre', 'La honda de David', 'corto', 'La honda',
       'reglas', 'Un minuto para sumar puntos: cada pedrada a Goliat suma y vencerlo suma más. Si una roca te pega, pierdes puntos. Si empatan, gana el que tiró menos piedras y después el que recibió menos golpes.'),
     jsonb_build_object('id', 'rebano', 'tipo', 'mini', 'marca', 'puntos', 'unidad', jsonb_build_array('oveja', 'ovejas'),
       'nombre', 'Junta tu rebaño', 'corto', 'Rebaño',
       'reglas', 'Un minuto con las mismas ovejas para los dos. Gana el que junta más ovejas; si empatan, el que juntó la última antes.')))
 where key = 'desafios' and not value ? 'juegos';

-- Los juegos de desafío, de la lista (si faltara, los de siempre).
create or replace function public._desafio_juegos()
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select array_agg(j ->> 'id') from jsonb_array_elements(public._desafio_cfg() -> 'juegos') j),
    array['trivia', 'girar', 'laberinto', 'memoria', 'bloques', 'honda', 'rebano']);
$$;
revoke execute on function public._desafio_juegos() from public, anon, authenticated;

-- Minijuego = todo juego de la lista que no es de preguntas.
create or replace function public._desafio_es_mini(p_juego text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select (j ->> 'tipo') is distinct from 'preguntas'
       from jsonb_array_elements(public._desafio_cfg() -> 'juegos') j
      where j ->> 'id' = p_juego),
    p_juego in ('laberinto', 'memoria', 'bloques', 'honda', 'rebano'));
$$;
revoke execute on function public._desafio_es_mini(text) from public, anon, authenticated;

create or replace function public._desafio_juego_ok(p_juego text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_juego = any (public._desafio_juegos());
$$;
revoke execute on function public._desafio_juego_ok(text) from public, anon, authenticated;

-- Los avisos usan el nombre del juego de la lista.
create or replace function public._aviso_desafio()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  -- El nombre del juego, de la lista de desafíos.
  juego text := coalesce(
    (select j ->> 'nombre' from jsonb_array_elements(public._desafio_cfg() -> 'juegos') j
      where j ->> 'id' = new.juego), new.juego);
  datos jsonb := jsonb_build_object('desafio_id', new.id);
  u uuid;
  otro uuid;
  puede_revancha boolean;
begin
  if new.estado = old.estado then
    return new;
  end if;
  if new.estado = 'esperando' then
    if new.revancha_de is not null then
      perform public._aviso(new.rival, 'desafio', '¡Te pidieron la revancha!',
        public._desafio_nombre(new.retador) || ' quiere la revancha en ' || juego || '. ¡Juega ahora!',
        datos || jsonb_build_object('revancha', true));
    else
      perform public._aviso(new.rival, 'desafio', '¡Te desafiaron!',
        public._desafio_nombre(new.retador) || ' te desafió a ' || juego || '. ¡Juega ahora!', datos);
    end if;
  elsif new.estado = 'rechazado' then
    perform public._aviso(new.retador, 'desafio_resultado', 'Desafío rechazado',
      public._desafio_nombre(new.rival) || ' no aceptó tu desafío de ' || juego, datos);
  elsif new.estado = 'terminado' then
    foreach u in array array[new.retador, new.rival] loop
      otro := case when u = new.retador then new.rival else new.retador end;
      -- Solo el desafiado pide revancha, y no de una revancha.
      puede_revancha := u = new.rival and new.revancha_de is null and new.ganador is distinct from u;
      perform public._aviso(u, 'desafio_resultado',
        case when new.empate then '¡Empate!' when new.ganador = u then '¡Ganaste una perla!'
             else 'Desafío terminado' end,
        case when new.empate then 'Empataron con ' || public._desafio_nombre(otro) || ' en ' || juego
             when new.ganador = u then 'Le ganaste a ' || public._desafio_nombre(otro) || ' en ' || juego
             else 'Ganó ' || public._desafio_nombre(otro) || ' en ' || juego end
        || case when puede_revancha then '. ¡Toca para pedir la revancha!' else '' end,
        datos || case when puede_revancha then jsonb_build_object('revancha', true) else '{}'::jsonb end);
    end loop;
  end if;
  return new;
end;
$$;
revoke execute on function public._aviso_desafio() from public, anon, authenticated;
