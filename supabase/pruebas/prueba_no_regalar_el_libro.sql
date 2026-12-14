-- Dentro de un mundo no se pregunta de qué libro es la cita: la respuesta
-- sería el libro del mundo y se acierta sin leer.

-- Se regala cuando la respuesta correcta es el libro de su referencia.
select pg_temp.debe(
  public._pregunta_se_regala(
    array['Mateo', 'Éxodo', 'Génesis', 'Salmos'], 2::smallint, 'Génesis 31'),
  'respuesta «Génesis» con referencia «Génesis 31» se regala');
select pg_temp.debe(
  public._pregunta_se_regala(
    array['Jueces', '1 Samuel'], 1::smallint, '1 Samuel 13'),
  'un libro con número adelante también se regala');
select pg_temp.debe(
  public._pregunta_se_regala(array['Rut'], 0::smallint, 'Rut'),
  'referencia sin capítulo igual se regala');

-- No se regala cuando la respuesta no es el libro de la referencia.
select pg_temp.debe(
  not public._pregunta_se_regala(
    array['Abraham', 'Moisés'], 0::smallint, 'Génesis 12'),
  'una pregunta sobre el contenido no se regala');
select pg_temp.debe(
  not public._pregunta_se_regala(
    array['Verdadero', 'Falso'], 0::smallint, 'Apocalipsis 1'),
  'verdadero o falso nunca se regala');
select pg_temp.debe(
  not public._pregunta_se_regala(array['Juan'], 0::smallint, '1 Juan 3'),
  '«Juan» no se come la referencia «1 Juan 3»: son libros distintos');

-- Datos de mala forma no voltean nada.
select pg_temp.debe(
  not public._pregunta_se_regala(array['Rut'], 0::smallint, null),
  'sin referencia no se regala');
select pg_temp.debe(
  not public._pregunta_se_regala(array['Rut'], 7::smallint, 'Rut 1'),
  'un índice fuera de la lista no se regala');
select pg_temp.debe(
  not public._pregunta_se_regala(null, 0::smallint, 'Rut 1'),
  'sin opciones no se regala');

-- ---------------------------------------------------------------------------
-- En la ronda: con p_books (una parada) la que se regala no sale; sin
-- p_books (la ruleta, los retos) sí, porque ahí la cita no delata nada.
-- Dos preguntas de un libro inventado, para no depender del banco real.
insert into public.trivia_questions
  (age_groups, category, format, book, question, options, correct_index,
   reference, explanation, enabled)
values
  ('{adults}', 'libros', 'opciones', 'ZZZ',
   '¿De qué libro de la Biblia es esto? «cita de prueba»',
   array['Mateo', 'Prueba', 'Salmos', 'Hechos'], 1, 'Prueba 9',
   'Se regala: la respuesta es el libro de la cita.', true),
  ('{adults}', 'personajes', 'opciones', 'ZZZ',
   '¿Quién dijo la cita de prueba?',
   array['Moisés', 'David', 'Pedro', 'Pablo'], 2, 'Prueba 9',
   'No se regala: pregunta por el contenido.', true);

select pg_temp.como(:'ana');

-- Cada ronda marca sus preguntas como vistas y no las repite por 7 días, así
-- que se pide una sola vez y se revisa todo sobre ese mismo resultado.
create temp table ronda as
select q from jsonb_array_elements(
  public.get_trivia_round(10, array['ZZZ'], null)) q;

select pg_temp.debe(
  not exists (select 1 from ronda where q -> 'options' ->> 1 = 'Prueba'),
  'dentro del mundo no sale la pregunta que se regala');

select pg_temp.debe(
  exists (select 1 from ronda where q ->> 'question' like '¿Quién dijo%'),
  'dentro del mundo sí salen las otras preguntas del libro');

-- Apagando la regla desde el servidor vuelve a salir, sin compilar la app.
update public.app_config
   set value = jsonb_set(value, array['preguntas', 'sin_regalar_el_libro'],
                         'false'::jsonb)
 where key = 'aventura';
delete from public.trivia_seen
 where question_id in (select id from public.trivia_questions where book = 'ZZZ');

select pg_temp.debe(
  exists (
    select 1
    from jsonb_array_elements(public.get_trivia_round(10, array['ZZZ'], null)) q
    where q -> 'options' ->> 1 = 'Prueba'),
  'con la regla apagada la pregunta vuelve a salir');

-- El lote para el teléfono tampoco trae, de los libros de un mundo, preguntas
-- cuya respuesta es el libro de su propia cita.
reset role;
update public.app_config
   set value = jsonb_set(value, array['preguntas', 'sin_regalar_el_libro'], 'true'::jsonb)
 where key = 'aventura';
-- Solo las de los libros del mundo (sin las de categoría, que son de la ruleta).
update public.app_config set value = value || '{"activo": true, "por_categoria": 0}' where key = 'trivia_offline';
select pg_temp.como(:'ana');
select pg_temp.debe(
  not exists (
    select 1
    from jsonb_array_elements(public.trivia_lote(array['GEN']) -> 'preguntas') q
    where q ->> 'l' = 'GEN'
      and public._pregunta_se_regala(
        array(select jsonb_array_elements_text(q -> 'o')), (q ->> 'c')::smallint, q ->> 'r')),
  'el lote de un mundo no trae preguntas que regalan el libro');
select pg_temp.debe(
  jsonb_array_length(public.trivia_lote(array['GEN']) -> 'preguntas') > 0,
  'el lote de un mundo trae preguntas de su libro');

-- Tampoco por las de categoría: con las de categoría encendidas, del libro del
-- mundo no llega ninguna que regale el libro.
reset role;
update public.app_config set value = value || '{"activo": true, "por_categoria": 200}' where key = 'trivia_offline';
select pg_temp.como(:'ana');
select pg_temp.debe(
  not exists (
    select 1
    from jsonb_array_elements(public.trivia_lote(array['GEN', 'EXO']) -> 'preguntas') q
    where q ->> 'l' in ('GEN', 'EXO')
      and public._pregunta_se_regala(
        array(select jsonb_array_elements_text(q -> 'o')), (q ->> 'c')::smallint, q ->> 'r')),
  'ni por categoría llega una que regale el libro de los mundos');
select pg_temp.debe(
  exists (
    select 1
    from jsonb_array_elements(public.trivia_lote(null) -> 'preguntas') q
    where public._pregunta_se_regala(
        array(select jsonb_array_elements_text(q -> 'o')), (q ->> 'c')::smallint, q ->> 'r')),
  'sin mundos (la ruleta) siguen llegando: ahí la cita puede ser de cualquier libro');
