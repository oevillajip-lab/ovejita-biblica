-- Más preguntas de verdadero o falso y de "¿quién lo dijo?" (había muy
-- pocas para adolescentes y adultos y se repetían).
insert into public.trivia_questions (age_groups, question, options, correct_index, reference, category, format, book) values
('{teens_12_17,adults}'::public.age_group[], 'Caín y Abel eran hijos de Adán y Eva.', array['Verdadero', 'Falso'], 0, 'Génesis 4', 'personajes', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'Noé envió primero una paloma y después un cuervo desde el arca.', array['Verdadero', 'Falso'], 1, 'Génesis 8', 'antiguo', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'Abraham nació en Ur de los caldeos.', array['Verdadero', 'Falso'], 0, 'Génesis 11', 'personajes', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'Sara se rió cuando escuchó que tendría un hijo en su vejez.', array['Verdadero', 'Falso'], 0, 'Génesis 18', 'personajes', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'Esaú le vendió su primogenitura a Jacob por un plato de guiso.', array['Verdadero', 'Falso'], 0, 'Génesis 25', 'personajes', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'Jacob trabajó siete años por Raquel y luego le dieron a Lea.', array['Verdadero', 'Falso'], 0, 'Génesis 29', 'personajes', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'José fue vendido por sus hermanos a unos mercaderes ismaelitas.', array['Verdadero', 'Falso'], 0, 'Génesis 37', 'personajes', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'El faraón soñó con siete vacas gordas y siete vacas flacas.', array['Verdadero', 'Falso'], 0, 'Génesis 41', 'antiguo', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'Benjamín era el hijo mayor de Jacob.', array['Verdadero', 'Falso'], 1, 'Génesis 35', 'personajes', 'verdadero_falso', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], 'Moisés fue criado en el palacio por la hija del faraón.', array['Verdadero', 'Falso'], 0, 'Éxodo 2', 'personajes', 'verdadero_falso', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], 'Dios habló a Moisés desde una zarza que ardía sin consumirse.', array['Verdadero', 'Falso'], 0, 'Éxodo 3', 'milagros', 'verdadero_falso', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], 'Aarón era el hermano de Moisés.', array['Verdadero', 'Falso'], 0, 'Éxodo 4', 'personajes', 'verdadero_falso', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], 'En Egipto hubo cinco plagas.', array['Verdadero', 'Falso'], 1, 'Éxodo 7-12', 'antiguo', 'verdadero_falso', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], 'El pueblo de Israel comió maná en el desierto.', array['Verdadero', 'Falso'], 0, 'Éxodo 16', 'milagros', 'verdadero_falso', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], 'Los Diez Mandamientos fueron escritos en tablas de piedra.', array['Verdadero', 'Falso'], 0, 'Éxodo 31', 'antiguo', 'verdadero_falso', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], 'El becerro de oro fue hecho mientras Moisés estaba en el monte Sinaí.', array['Verdadero', 'Falso'], 0, 'Éxodo 32', 'antiguo', 'verdadero_falso', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], 'El pueblo de Israel estuvo cuarenta años en el desierto.', array['Verdadero', 'Falso'], 0, 'Números 14', 'antiguo', 'verdadero_falso', 'NUM'),
('{teens_12_17,adults}'::public.age_group[], 'La burra de Balaam habló.', array['Verdadero', 'Falso'], 0, 'Números 22', 'milagros', 'verdadero_falso', 'NUM'),
('{teens_12_17,adults}'::public.age_group[], 'Josué y Caleb fueron dos de los espías que confiaron en Dios.', array['Verdadero', 'Falso'], 0, 'Números 14', 'personajes', 'verdadero_falso', 'NUM'),
('{teens_12_17,adults}'::public.age_group[], 'Rahab escondió a los espías en Jericó.', array['Verdadero', 'Falso'], 0, 'Josué 2', 'personajes', 'verdadero_falso', 'JOS'),
('{teens_12_17,adults}'::public.age_group[], 'Las murallas de Jericó cayeron después de que el pueblo marchara alrededor durante siete días.', array['Verdadero', 'Falso'], 0, 'Josué 6', 'milagros', 'verdadero_falso', 'JOS'),
('{teens_12_17,adults}'::public.age_group[], 'Gedeón venció a los madianitas con un ejército de diez mil soldados.', array['Verdadero', 'Falso'], 1, 'Jueces 7', 'personajes', 'verdadero_falso', 'JDG'),
('{teens_12_17,adults}'::public.age_group[], 'La fuerza de Sansón estaba relacionada con su cabello.', array['Verdadero', 'Falso'], 0, 'Jueces 16', 'personajes', 'verdadero_falso', 'JDG'),
('{teens_12_17,adults}'::public.age_group[], 'Rut era moabita.', array['Verdadero', 'Falso'], 0, 'Rut 1', 'personajes', 'verdadero_falso', 'RUT'),
('{teens_12_17,adults}'::public.age_group[], 'Rut se casó con Booz.', array['Verdadero', 'Falso'], 0, 'Rut 4', 'personajes', 'verdadero_falso', 'RUT'),
('{teens_12_17,adults}'::public.age_group[], 'Ana oró en el templo pidiendo un hijo y nació Samuel.', array['Verdadero', 'Falso'], 0, '1 Samuel 1', 'personajes', 'verdadero_falso', '1SA'),
('{teens_12_17,adults}'::public.age_group[], 'Saúl fue el primer rey de Israel.', array['Verdadero', 'Falso'], 0, '1 Samuel 10', 'personajes', 'verdadero_falso', '1SA'),
('{teens_12_17,adults}'::public.age_group[], 'David venció a Goliat con una espada.', array['Verdadero', 'Falso'], 1, '1 Samuel 17', 'personajes', 'verdadero_falso', '1SA'),
('{teens_12_17,adults}'::public.age_group[], 'Jonatán, hijo de Saúl, fue gran amigo de David.', array['Verdadero', 'Falso'], 0, '1 Samuel 18', 'personajes', 'verdadero_falso', '1SA'),
('{teens_12_17,adults}'::public.age_group[], 'Salomón pidió a Dios sabiduría.', array['Verdadero', 'Falso'], 0, '1 Reyes 3', 'personajes', 'verdadero_falso', '1KI'),
('{teens_12_17,adults}'::public.age_group[], 'Elías fue alimentado por cuervos junto a un arroyo.', array['Verdadero', 'Falso'], 0, '1 Reyes 17', 'milagros', 'verdadero_falso', '1KI'),
('{teens_12_17,adults}'::public.age_group[], 'Elías subió al cielo en un carro de fuego.', array['Verdadero', 'Falso'], 0, '2 Reyes 2', 'milagros', 'verdadero_falso', '2KI'),
('{teens_12_17,adults}'::public.age_group[], 'Ester fue reina de Persia.', array['Verdadero', 'Falso'], 0, 'Ester 2', 'personajes', 'verdadero_falso', 'EST'),
('{teens_12_17,adults}'::public.age_group[], 'Daniel fue arrojado a un horno de fuego.', array['Verdadero', 'Falso'], 1, 'Daniel 6', 'personajes', 'verdadero_falso', 'DAN'),
('{teens_12_17,adults}'::public.age_group[], 'Sadrac, Mesac y Abed-nego salieron ilesos del horno de fuego.', array['Verdadero', 'Falso'], 0, 'Daniel 3', 'milagros', 'verdadero_falso', 'DAN'),
('{teens_12_17,adults}'::public.age_group[], 'Jonás fue enviado por Dios a predicar en Nínive.', array['Verdadero', 'Falso'], 0, 'Jonás 1', 'personajes', 'verdadero_falso', 'JON'),
('{teens_12_17,adults}'::public.age_group[], 'Jesús nació en Nazaret.', array['Verdadero', 'Falso'], 1, 'Lucas 2', 'nuevo', 'verdadero_falso', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], 'Juan el Bautista bautizó a Jesús en el río Jordán.', array['Verdadero', 'Falso'], 0, 'Mateo 3', 'nuevo', 'verdadero_falso', 'MAT'),
('{teens_12_17,adults}'::public.age_group[], 'Jesús ayunó cuarenta días en el desierto.', array['Verdadero', 'Falso'], 0, 'Mateo 4', 'nuevo', 'verdadero_falso', 'MAT'),
('{teens_12_17,adults}'::public.age_group[], 'El primer milagro de Jesús según Juan fue convertir agua en vino en Caná.', array['Verdadero', 'Falso'], 0, 'Juan 2', 'milagros', 'verdadero_falso', 'JHN'),
('{teens_12_17,adults}'::public.age_group[], 'Jesús alimentó a una multitud con cinco panes y dos peces.', array['Verdadero', 'Falso'], 0, 'Juan 6', 'milagros', 'verdadero_falso', 'JHN'),
('{teens_12_17,adults}'::public.age_group[], 'Pedro caminó sobre el agua hacia Jesús por un momento.', array['Verdadero', 'Falso'], 0, 'Mateo 14', 'milagros', 'verdadero_falso', 'MAT'),
('{teens_12_17,adults}'::public.age_group[], 'Zaqueo subió a un árbol para ver a Jesús.', array['Verdadero', 'Falso'], 0, 'Lucas 19', 'personajes', 'verdadero_falso', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], 'Lázaro era hermano de Marta y María.', array['Verdadero', 'Falso'], 0, 'Juan 11', 'personajes', 'verdadero_falso', 'JHN'),
('{teens_12_17,adults}'::public.age_group[], 'Jesús eligió a diez apóstoles.', array['Verdadero', 'Falso'], 1, 'Marcos 3', 'nuevo', 'verdadero_falso', 'MRK'),
('{teens_12_17,adults}'::public.age_group[], 'En la parábola del buen samaritano, el que ayudó al herido fue un sacerdote.', array['Verdadero', 'Falso'], 1, 'Lucas 10', 'nuevo', 'verdadero_falso', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], 'Jesús resucitó al tercer día.', array['Verdadero', 'Falso'], 0, 'Lucas 24', 'nuevo', 'verdadero_falso', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], 'En Pentecostés el Espíritu Santo descendió sobre los discípulos.', array['Verdadero', 'Falso'], 0, 'Hechos 2', 'nuevo', 'verdadero_falso', 'ACT'),
('{teens_12_17,adults}'::public.age_group[], 'Saulo se encontró con Jesús camino a Damasco.', array['Verdadero', 'Falso'], 0, 'Hechos 9', 'personajes', 'verdadero_falso', 'ACT'),
('{teens_12_17,adults}'::public.age_group[], 'Pablo y Silas cantaban en la cárcel cuando hubo un terremoto.', array['Verdadero', 'Falso'], 0, 'Hechos 16', 'milagros', 'verdadero_falso', 'ACT'),
('{teens_12_17,adults}'::public.age_group[], 'El libro de los Salmos tiene 150 salmos.', array['Verdadero', 'Falso'], 0, 'Salmos', 'libros', 'verdadero_falso', 'PSA'),
('{teens_12_17,adults}'::public.age_group[], 'El Nuevo Testamento comienza con el Evangelio de Juan.', array['Verdadero', 'Falso'], 1, 'Mateo 1', 'libros', 'verdadero_falso', 'MAT'),
('{teens_12_17,adults}'::public.age_group[], 'Apocalipsis es el último libro de la Biblia.', array['Verdadero', 'Falso'], 0, 'Apocalipsis', 'libros', 'verdadero_falso', 'REV'),
('{teens_12_17,adults}'::public.age_group[], 'Hechos de los Apóstoles fue escrito después del Evangelio de Lucas.', array['Verdadero', 'Falso'], 0, 'Hechos 1', 'libros', 'verdadero_falso', 'ACT'),
('{teens_12_17,adults}'::public.age_group[], 'Moisés entró en la tierra prometida.', array['Verdadero', 'Falso'], 1, 'Deuteronomio 34', 'personajes', 'verdadero_falso', 'DEU'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Aquí estoy, envíame a mí»?', array['Daniel', 'Jeremías', 'Isaías', 'Ezequiel'], 2, 'Isaías 6', 'personajes', 'quien_dijo', 'ISA'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Habla, Señor, que tu siervo escucha»?', array['Elí', 'David', 'Saúl', 'Samuel'], 3, '1 Samuel 3', 'personajes', 'quien_dijo', '1SA'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Donde tú vayas, iré yo; tu pueblo será mi pueblo»?', array['Noemí', 'Rut', 'Ana', 'Orfa'], 1, 'Rut 1', 'personajes', 'quien_dijo', 'RUT'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Yo y mi casa serviremos al Señor»?', array['Gedeón', 'Caleb', 'Josué', 'Moisés'], 2, 'Josué 24', 'personajes', 'quien_dijo', 'JOS'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «¿Acaso soy yo guarda de mi hermano?»', array['Set', 'Caín', 'Abel', 'Esaú'], 1, 'Génesis 4', 'personajes', 'quien_dijo', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «He aquí la sierva del Señor; hágase en mí según tu palabra»?', array['Ana', 'Marta', 'María', 'Isabel'], 2, 'Lucas 1', 'personajes', 'quien_dijo', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Tú eres el Cristo, el Hijo del Dios viviente»?', array['Juan', 'Tomás', 'Andrés', 'Pedro'], 3, 'Mateo 16', 'personajes', 'quien_dijo', 'MAT'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «¡Señor mío y Dios mío!»?', array['Mateo', 'Tomás', 'Felipe', 'Pedro'], 1, 'Juan 20', 'personajes', 'quien_dijo', 'JHN'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Este es el Cordero de Dios, que quita el pecado del mundo»?', array['Pedro', 'Pablo', 'Juan el Bautista', 'Simeón'], 2, 'Juan 1', 'personajes', 'quien_dijo', 'JHN'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Yo soy el buen pastor»?', array['David', 'Pedro', 'Moisés', 'Jesús'], 3, 'Juan 10', 'personajes', 'quien_dijo', 'JHN'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Señor, si quieres, puedes limpiarme»?', array['Zaqueo', 'Un leproso', 'Un centurión', 'Bartimeo'], 1, 'Marcos 1', 'personajes', 'quien_dijo', 'MRK'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Señor, la mitad de mis bienes doy a los pobres»?', array['José de Arimatea', 'Mateo', 'Nicodemo', 'Zaqueo'], 3, 'Lucas 19', 'personajes', 'quien_dijo', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «No tengo plata ni oro, pero lo que tengo te doy»?', array['Esteban', 'Juan', 'Pedro', 'Pablo'], 2, 'Hechos 3', 'personajes', 'quien_dijo', 'ACT'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién preguntó: «Señor, ¿qué quieres que yo haga?» en el camino a Damasco?', array['Ananías', 'Silas', 'Saulo', 'Bernabé'], 2, 'Hechos 9', 'personajes', 'quien_dijo', 'ACT'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Si perezco, que perezca» antes de presentarse ante el rey?', array['Rut', 'Abigail', 'Débora', 'Ester'], 3, 'Ester 4', 'personajes', 'quien_dijo', 'EST'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «El Señor dio y el Señor quitó; bendito sea el nombre del Señor»?', array['Job', 'Jonás', 'Elías', 'Eliseo'], 0, 'Job 1', 'personajes', 'quien_dijo', 'JOB'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Tú vienes a mí con espada y lanza; yo voy a ti en el nombre del Señor»?', array['David', 'Goliat', 'Saúl', 'Jonatán'], 0, '1 Samuel 17', 'personajes', 'quien_dijo', '1SA'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Dios proveerá el cordero»?', array['Noé', 'Abraham', 'Isaac', 'Jacob'], 1, 'Génesis 22', 'personajes', 'quien_dijo', 'GEN'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Deja ir a mi pueblo» de parte de Dios ante el faraón?', array['Josué', 'Moisés', 'José', 'Aarón'], 1, 'Éxodo 5', 'personajes', 'quien_dijo', 'EXO'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Dame, pues, ahora este monte» siendo ya anciano?', array['Gedeón', 'Josué', 'Moisés', 'Caleb'], 3, 'Josué 14', 'personajes', 'quien_dijo', 'JOS'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Si el Señor está con nosotros, ¿por qué nos ha sobrevenido todo esto?»', array['Gedeón', 'Barac', 'Sansón', 'Jefté'], 0, 'Jueces 6', 'personajes', 'quien_dijo', 'JDG'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Maestro, ¿qué haré para heredar la vida eterna?» antes de la parábola del buen samaritano?', array['Un fariseo', 'Un intérprete de la ley', 'Un pescador', 'Un recaudador'], 1, 'Lucas 10', 'personajes', 'quien_dijo', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Ahora, Señor, puedes dejar que tu siervo se vaya en paz»?', array['Juan', 'Zacarías', 'José', 'Simeón'], 3, 'Lucas 2', 'personajes', 'quien_dijo', 'LUK'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «Señor, no soy digno de que entres bajo mi techo»?', array['Nicodemo', 'Un centurión', 'Zaqueo', 'Jairo'], 1, 'Mateo 8', 'personajes', 'quien_dijo', 'MAT'),
('{teens_12_17,adults}'::public.age_group[], '¿Quién dijo: «He peleado la buena batalla, he terminado la carrera»?', array['Timoteo', 'Pablo', 'Pedro', 'Juan'], 1, '2 Timoteo 4', 'personajes', 'quien_dijo', '2TI');

-- Antes de repetir una pregunta vista, se usa otra no vista aunque sea de
-- otro tipo (verdadero/falso, completar...). Solo si ya vio todo, repite.
create or replace function public.get_trivia_round(
  round_size integer default 5,
  p_books text[] default null,
  p_formats text[] default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  my_age public.age_group;
  my_slot text := public.save_slot();
  n integer := least(greatest(round_size, 1), 10);
  ids bigint[] := '{}';
  more bigint[];
  picked jsonb;
  use_books boolean;
  use_formats boolean;
  allow_seen boolean;
begin
  if auth.uid() is null then
    return '[]'::jsonb;
  end if;
  select age_group into my_age from public.profiles where user_id = auth.uid();

  -- 1) esos libros y tipos, no vistas   2) cualquier libro, esos tipos
  -- 3) esos libros, cualquier tipo      4) cualquier libro y tipo
  -- 5) solo paradas: las vistas hace más tiempo, de esos tipos
  for step in 1..5 loop
    exit when coalesce(array_length(ids, 1), 0) >= n;
    use_books := step in (1, 3);
    use_formats := step in (1, 2, 5);
    allow_seen := step = 5;
    continue when use_books and p_books is null;
    continue when step = 5 and p_books is null;
    continue when step in (3, 4) and p_formats is null;
    select array_agg(id) into more from (
      select tq.id
      from public.trivia_questions tq
      left join public.trivia_seen s on s.question_id = tq.id and s.user_id = auth.uid() and s.slot = my_slot
      where tq.enabled and my_age = any (tq.age_groups)
        and (not use_formats or p_formats is null or tq.format = any (p_formats))
        and (not use_books or tq.book = any (p_books))
        and (allow_seen or s.last_seen is null or s.last_seen < now() - interval '7 days')
        and not tq.id = any (ids)
      order by s.last_seen nulls first, random()
      limit n - coalesce(array_length(ids, 1), 0)
    ) x;
    ids := ids || coalesce(more, '{}');
  end loop;

  if coalesce(array_length(ids, 1), 0) = 0 then
    return '[]'::jsonb;
  end if;

  select jsonb_agg(jsonb_build_object(
           'id', tq.id, 'question', tq.question, 'options', tq.options,
           'reference', tq.reference, 'category', tq.category, 'format', tq.format)
           order by array_position(ids, tq.id))
    into picked
  from public.trivia_questions tq
  where tq.id = any (ids);

  perform public.mark_trivia_seen(ids);
  return picked;
end;
$$;

-- Superusuario (los de la lista 'testers'): todos los accesorios y todo el
-- mapa abierto. Los accesorios nuevos se les dan solos al agregarlos.
create or replace function public.grant_testers_accessories()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.accessory_inventory (user_id, accessory_id)
  select u.id, c.id
  from auth.users u
  join public.app_config t on t.key = 'testers' and t.value ? lower(u.email)
  cross join public.accessory_catalog c
  where c.enabled
  on conflict do nothing;
  return null;
end;
$$;
revoke execute on function public.grant_testers_accessories() from public, anon, authenticated;

create trigger accessory_catalog_testers
  after insert or update of enabled on public.accessory_catalog
  for each statement execute function public.grant_testers_accessories();

-- Darles ya todo lo que existe.
insert into public.accessory_inventory (user_id, accessory_id)
select u.id, c.id
from auth.users u
join public.app_config t on t.key = 'testers' and t.value ? lower(u.email)
cross join public.accessory_catalog c
where c.enabled
on conflict do nothing;

-- Mapa completo (todas las partidas del superusuario).
update public.map_progress mp
set stops_done = greatest(mp.stops_done, 63), updated_at = now()
from auth.users u
join public.app_config t on t.key = 'testers' and t.value ? lower(u.email)
where mp.user_id = u.id;
