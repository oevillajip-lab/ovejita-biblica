-- Preguntas variadas: cada libro de la aventura tiene de completar, de
-- verdadero o falso y de opciones; Juan y Marcos con un solo código.
select pg_temp.debe(not exists (select 1 from public.trivia_questions where book in ('JHN', 'MRK')),
  'Juan y Marcos tienen un solo código');
select pg_temp.debe(not exists (
  select 1 from unnest(array['GEN','EXO','NUM','JOS','JDG','RUT','1SA','2SA','1KI','2KI','JON','DAN','EST','NEH',
                             'LUK','MAT','MAR','JOH','ACT','1CO','GAL','EPH','REV']) b
  where (select count(*) from public.trivia_questions t where t.book = b and t.enabled
         and t.format in ('completar', 'verdadero_falso')) < 2),
  'cada libro de la aventura tiene preguntas de completar o verdadero/falso');
select pg_temp.debe((select count(*) from public.trivia_questions where format = 'completar') >= 100,
  'hay al menos 100 de completar el versículo');
select pg_temp.debe(not exists (
  select question from public.trivia_questions group by question having count(*) > 1 and min(id) > 708),
  'las nuevas no se duplican');
