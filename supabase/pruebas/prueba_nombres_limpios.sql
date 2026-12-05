-- Nombres sin palabras feas: se frenan aunque los escondan, y los nombres
-- normales (de personas, de la Biblia, palabras comunes) pasan.
select pg_temp.debe(not public._nombre_limpio(x), 'frena: ' || x) from unnest(array[
  'Puta', 'pUtItO', 'Puuuuta', 'p_u_t_a', 'Put4', 'mi3rda', 'HijoDePuta', 'Perra22', 'p3rr4',
  'Pelotudo', 'culiao', 'CaraDeCulo', 'nderakore', 'Fuck', 'shit_head', 'b1tch', 'Hitler88',
  'satanas', 'el_666', 'Maricón', 'Zorra', 'v e r g a', 'Imbécil', 'idi0ta', 'tembo']) x;
select pg_temp.debe(public._nombre_limpio(x), 'deja pasar: ' || x) from unnest(array[
  'Emmanuel', 'Any', 'Timo', 'ada', 'Emma', 'Ñoe', 'jorgebenitez', 'Oscar', 'Noemi', 'Jorch',
  'Ozz', 'Adi', 'Diego', 'Ovecha', 'Mz', 'Lalola', 'FILIPENSES', 'La Pieba', 'Lana',
  'Computadora', 'Disputa', 'Penélope', 'Pijama', 'Vergara', 'Ridículo', 'Vehículo',
  'Pera', 'Pereira', 'Zoraida', 'Foro', 'Pedro', 'Pablo', 'Tito', 'Pito', 'Concepcion',
  'Abraham', 'Isaac', 'Jacob', 'Moisés', 'Josué', 'Débora', 'Sansón', 'Samuel', 'David',
  'Salomón', 'Elías', 'Eliseo', 'Isaías', 'Jeremías', 'Ezequiel', 'Daniel', 'Jonás',
  'María', 'José', 'Jesús', 'Pedro', 'Juan', 'Santiago', 'Mateo', 'Marcos', 'Lucas',
  'Tomás', 'Felipe', 'Bartolomé', 'Andrés', 'Simón', 'Judas', 'Pablo', 'Bernabé',
  'Timoteo', 'Tito', 'Filemón', 'Lidia', 'Priscila', 'Aquila', 'Rut', 'Noemí', 'Ester',
  'Raquel', 'Lea', 'Rebeca', 'Sara', 'Agar', 'Miriam', 'Ana', 'Elisabet', 'Marta',
  'Lázaro', 'Nicodemo', 'Zaqueo', 'Goliat', 'Caleb', 'Gedeón', 'Benjamín', 'Rubén',
  'Sofía', 'Valentina', 'Camila', 'Martina', 'Lucía', 'Mía', 'Isabella', 'Victoria',
  'Mateo', 'Santino', 'Thiago', 'Benjamin', 'Bautista', 'Joaquín', 'Lautaro', 'Agustín',
  'Facundo', 'Matías', 'Nicolás', 'Sebastián', 'Gabriel', 'Ezequiel', 'Rodrigo', 'Gustavo',
  'Derlis', 'Nelson', 'Celeste', 'Mirna', 'Liz', 'Fátima', 'Rocío', 'Araceli', 'Nilda',
  'Copito', 'Algodón', 'Nube', 'Lanita', 'Blanquita', 'Pompón', 'Ovejita', 'Corderito',
  'Estrella', 'Luna', 'Sol', 'Canela', 'Chispita', 'Pelusa', 'Bolita', 'Manchas',
  'Calculadora', 'Escultura', 'Película', 'Peces', 'Pendiente', 'Espera', 'Superman',
  'Pianista', 'Repetir', 'Sexto', 'Tembloroso', 'Analía', 'Canal', 'Dickens', 'Escupe',
  'Cocodrilo', 'Mariposa', 'Ovejas_Unidas', 'Los_Pastores', 'Rebaño_Feliz']) x;

-- La ovejita con nombre feo queda «Ovi»; el rebaño no se crea.
select pg_temp.como(:'ana');
update public.mascots set name = 'Put0' where user_id = :'ana';
select pg_temp.debe((select name from public.mascots where user_id = :'ana') = 'Ovi', 'ovejita sin nombre feo');
update public.mascots set name = 'Copito' where user_id = :'ana';
select pg_temp.debe((select name from public.mascots where user_id = :'ana') = 'Copito', 'nombre bonito se guarda');
select pg_temp.debe((public.nombre_limpio('mierda') ->> 'reason') = 'nombre_feo', 'la app puede preguntar');
select pg_temp.debe(not public._nombre_valido('Pelotudo'), 'nombre de jugador también');

-- Los disparadores de nombre corren con permisos del servidor: el jugador no
-- puede usar _nombre_limpio y crear la ovejita fallaba.
reset role;
select pg_temp.debe((select bool_and(prosecdef) from pg_proc
                     where proname in ('_mascota_nombre_limpio', '_rebano_nombre_limpio')),
                    'los disparadores de nombre son security definer');
select pg_temp.debe(not has_function_privilege('authenticated', 'public._nombre_limpio(text)', 'execute'),
                    'y el jugador sigue sin poder llamar _nombre_limpio directo');
