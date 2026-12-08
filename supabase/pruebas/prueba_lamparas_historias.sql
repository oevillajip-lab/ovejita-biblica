-- Mirar historias da Lámpara hasta el tope del día, aunque se repita la
-- historia; llegado el tope, ya no quedan (y la app deja de ofrecerlo).
update public.app_config set value = value || '{"lectura_por_dia": 2}'::jsonb where key = 'lamparas';

select pg_temp.como(:'dani');
select pg_temp.debe(public.bible_reads_left() = 2, 'arranca con el tope del día');

create function pg_temp.mirar() returns jsonb language plpgsql as $$
declare i bigint; r jsonb;
begin
  i := (public.empezar_lectura('historia', 'eden|La creación') ->> 'id')::bigint;
  reset role;
  update public.lecturas set started_at = now() - interval '5 minutes' where id = i;
  perform pg_temp.como('00000000-0000-0000-0000-00000000000d');
  r := public.terminar_lectura(i);
  return r;
end $$;

select pg_temp.debe((pg_temp.mirar() ->> 'lamps_awarded')::int = 1, 'la primera historia da Lámpara');
select pg_temp.debe((pg_temp.mirar() ->> 'lamps_awarded')::int = 1, 'la misma otra vez también');
select pg_temp.debe(public.bible_reads_left() = 0, 'y ya no quedan');
select pg_temp.debe((pg_temp.mirar() ->> 'quedan')::int = 0, 'una más no da nada y dice que no quedan');
