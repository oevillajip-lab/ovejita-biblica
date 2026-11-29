-- Ruleta bíblica (estilo Preguntados): categorías para las preguntas y una
-- función para pedir una pregunta de una categoría.
--
-- Categorías: antiguo (Antiguo Testamento), nuevo (Nuevo Testamento),
-- personajes, milagros, libros (Libros y datos de la Biblia).

alter table public.trivia_questions
  add column category text not null default 'antiguo'
  check (category in ('antiguo', 'nuevo', 'personajes', 'milagros', 'libros'));

-- Categorías de las preguntas que ya existen (por su texto).
update public.trivia_questions set category = c.category
from (values
  ('¿Quién construyó un arca para salvar a su familia y a los animales?', 'antiguo'),
  ('Según Génesis 1, ¿en cuántos días creó Dios todo?', 'antiguo'),
  ('¿Qué usó David para vencer al gigante Goliat?', 'personajes'),
  ('¿Qué animal se tragó a Jonás?', 'milagros'),
  ('¿En qué pueblo nació Jesús?', 'nuevo'),
  ('¿Cuántos discípulos eligió Jesús para que estuvieran con él?', 'nuevo'),
  ('¿A quién echaron al foso de los leones?', 'milagros'),
  ('Cuando el pueblo de Israel salió de Egipto, ¿qué abrió Dios para que pasaran?', 'milagros'),
  ('¿Cuántos panes y peces había cuando Jesús alimentó a la multitud?', 'milagros'),
  ('¿Quién fue la mamá de Jesús?', 'personajes'),
  ('¿Cómo se llamó el primer hombre que creó Dios?', 'personajes'),
  ('En la parábola de la oveja perdida, ¿cuántas ovejas tenía el pastor?', 'nuevo'),
  ('¿A quién se atribuye la mayor cantidad de salmos?', 'libros'),
  ('¿Qué libro de la Biblia tiene más capítulos?', 'libros'),
  ('¿Cuántos libros tiene el Nuevo Testamento?', 'libros'),
  ('¿Quién negó conocer a Jesús tres veces?', 'personajes'),
  ('¿Camino a qué ciudad tuvo Saulo su encuentro con Jesús?', 'nuevo'),
  ('¿Qué profeta enfrentó a los profetas de Baal en el monte Carmelo?', 'antiguo'),
  ('¿Quién le dijo a su suegra "donde tú vayas, iré yo"?', 'personajes'),
  ('Según el Evangelio de Juan, ¿cuál fue la primera señal milagrosa de Jesús?', 'milagros'),
  ('¿Cuántos años anduvo el pueblo de Israel por el desierto?', 'antiguo'),
  ('¿Qué reina arriesgó su vida para salvar a su pueblo?', 'personajes'),
  ('¿Quién fue vendido por sus hermanos y llegó a gobernar en Egipto?', 'antiguo'),
  ('¿Qué libro viene justo después de los cuatro Evangelios?', 'libros'),
  ('¿Cuál es el libro más corto del Antiguo Testamento?', 'libros'),
  ('¿Qué discípulo dijo que no creería hasta ver las marcas de los clavos?', 'personajes')
) as c(question, category)
where public.trivia_questions.question = c.question;

-- Preguntas nuevas para que cada categoría tenga al menos 3 por edad.
insert into public.trivia_questions (age_groups, category, question, options, correct_index, reference, explanation) values
('{kids_7_11}', 'antiguo', '¿Qué le dio Dios a Moisés en el monte Sinaí?', '{"Una corona","Los Diez Mandamientos","Una espada","Un barco"}', 1, 'Éxodo 20', 'Dios le dio a Moisés los Diez Mandamientos escritos en tablas de piedra.'),
('{kids_7_11}', 'libros', '¿Cuál es el primer libro de la Biblia?', '{Éxodo,Mateo,Génesis,Salmos}', 2, 'Génesis 1', 'Génesis significa "origen" y cuenta cómo Dios creó todo.'),
('{kids_7_11}', 'libros', '¿Cuál es el último libro de la Biblia?', '{Apocalipsis,Juan,Malaquías,Hechos}', 0, 'Apocalipsis', 'Apocalipsis es el último libro y habla de la victoria de Jesús.'),
('{kids_7_11}', 'libros', '¿Cómo se llaman los cuatro libros que cuentan la vida de Jesús?', '{Salmos,Evangelios,Proverbios,Cartas}', 1, 'Mateo, Marcos, Lucas y Juan', 'Los Evangelios son Mateo, Marcos, Lucas y Juan.'),
('{teens_12_17,adults}', 'nuevo', '¿En qué río fue bautizado Jesús?', '{Nilo,Éufrates,Jordán,Tigris}', 2, 'Mateo 3', 'Juan el Bautista bautizó a Jesús en el río Jordán.'),
('{teens_12_17,adults}', 'nuevo', '¿Qué pasó el día de Pentecostés?', '{"Jesús nació","El Espíritu Santo vino sobre los discípulos","Jesús fue bautizado","Pablo escribió su primera carta"}', 1, 'Hechos 2', 'En Pentecostés el Espíritu Santo llenó a los discípulos y comenzaron a anunciar a Jesús.'),
('{teens_12_17,adults}', 'milagros', '¿A quién resucitó Jesús después de cuatro días en la tumba?', '{Lázaro,Jairo,Pedro,Zaqueo}', 0, 'Juan 11', 'Jesús llamó a Lázaro y salió vivo de la tumba.'),
('{teens_12_17,adults}', 'milagros', '¿Qué hizo caer las murallas de Jericó?', '{"Un terremoto","Un ejército grande","Las trompetas y el grito del pueblo","Una tormenta"}', 2, 'Josué 6', 'El pueblo obedeció a Dios: tocaron las trompetas, gritaron y las murallas cayeron.');

-- Una pregunta al azar de una categoría, para el rango de edad del jugador,
-- SIN la respuesta correcta. Se responde con answer_trivia.
create or replace function public.get_trivia_question(p_category text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options,
                            'reference', q.reference, 'category', q.category)
  from public.trivia_questions q
  join public.profiles p on p.user_id = auth.uid()
  where q.enabled and q.category = p_category and p.age_group = any (q.age_groups)
  order by random()
  limit 1;
$$;

revoke execute on function public.get_trivia_question(text) from public, anon;
grant execute on function public.get_trivia_question(text) to authenticated;
