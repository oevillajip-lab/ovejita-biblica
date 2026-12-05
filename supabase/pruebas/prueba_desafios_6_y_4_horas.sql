-- Hasta 6 desafíos esperando y 4 horas para jugar.
select pg_temp.debe((select (value ->> 'cola_max')::int = 6 and (value ->> 'vence_horas')::int = 4
                     from public.app_config where key = 'desafios'), '6 esperando y 4 horas');
select pg_temp.debe(not exists (select 1 from public.desafios
                                where estado in ('esperando', 'rival') and vence > enviado + interval '4 hours'),
                    'ningún desafío abierto espera más de 4 horas');
