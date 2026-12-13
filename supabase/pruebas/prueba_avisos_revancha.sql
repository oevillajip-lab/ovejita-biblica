-- Los avisos de desafío dicen cuándo hay revancha.
insert into public.desafios (id, juego, retador, rival, preguntas, categorias, estado, creado)
  values (900, 'honda', :'ana', :'caro', '{}', '{}', 'esperando', now());
update public.desafios set estado = 'terminado', terminado = now(), ganador = :'ana' where id = 900;
select pg_temp.debe((select cuerpo like '%revancha%' from public.avisos
                     where user_id = :'caro' and tipo = 'desafio_resultado' and (datos ->> 'desafio_id')::int = 900),
  'a quien perdió el desafío que le hicieron se le ofrece la revancha');
select pg_temp.debe((select cuerpo not like '%revancha%' from public.avisos
                     where user_id = :'ana' and tipo = 'desafio_resultado' and (datos ->> 'desafio_id')::int = 900),
  'a quien desafió y ganó, no');

insert into public.desafios (id, juego, retador, rival, preguntas, categorias, estado, creado, revancha_de)
  values (901, 'honda', :'caro', :'ana', '{}', '{}', 'retador', now(), 900);
update public.desafios set estado = 'esperando' where id = 901;
select pg_temp.debe((select titulo = '¡Te pidieron la revancha!' from public.avisos
                     where user_id = :'ana' and (datos ->> 'desafio_id')::int = 901),
  'la revancha se anuncia como revancha');
