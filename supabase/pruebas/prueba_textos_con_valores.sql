-- Los textos del servidor salen con los valores de hoy y cambian solos.
select pg_temp.debe(public._texto_con_valores('Monte Sion pide {{rebanos.rangos.4.desde}} perlas') = 'Monte Sion pide 35.000 perlas',
                    'número con punto de miles');
select pg_temp.debe(public._texto_con_valores('{{rebanos.rangos.1.nombre}}') = 'Aprisco', 'texto');
update public.app_config set value = jsonb_set(value, '{rangos,4,desde}', '40000') where key = 'rebanos';
select pg_temp.debe(public._texto_con_valores('{{rebanos.rangos.4.desde}}') = '40.000', 'si cambia el valor, cambia el texto');
select pg_temp.debe((public.mensajes_motivos() ->> 'dias_invalidos') ~ '^El reto dura entre \d+ y \d+ días\.$',
                    'los mensajes salen ya completos');
select pg_temp.debe(public._texto_con_valores('{{no.existe}}') = '{{no.existe}}', 'lo que no existe queda a la vista');
select pg_temp.debe((public.web_valores() ->> 'zonas')::int > 0, 'la web lee las zonas');
