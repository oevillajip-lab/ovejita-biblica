-- El registro de avisos al teléfono no lo ve ni lo toca ningún jugador.
select pg_temp.como(:'ana');
set role authenticated;
do $$ begin
  perform 1 from public.push_envios;
  raise exception 'FALLA: un jugador ve el registro de avisos';
exception when insufficient_privilege then null;
end $$;
reset role;
