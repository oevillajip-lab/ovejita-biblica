-- La escalera del rebaño trae rangos y títulos.
select pg_temp.como(:'ana');
select pg_temp.debe(jsonb_array_length(public.rebano_escalera() -> 'rangos') >= 5
                    and jsonb_array_length(public.rebano_escalera() -> 'titulos') >= 5, 'rangos y títulos');
