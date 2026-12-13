-- permite-borrar: accessory_inventory
-- Volver normal una cuenta de prueba: sale de la lista de probadores
-- (app_config.testers) y su armario queda solo con lo que el servidor puede
-- COMPROBAR que ganó: lo libre de siempre, los premios de las zonas que
-- reclamó (zone_claims) y los accesorios de los logros que ganó
-- (logros_ganados.regalo). Lo demás (los que regaló el modo prueba) se quita.
--
-- Nada se pierde sin copia: antes de tocar, lo que había queda guardado en
-- public.respaldo_cuentas. Billetera, mapa, paradas hechas y logros no se
-- tocan: son lo que el servidor registró que jugó.

create table if not exists public.respaldo_cuentas (
  id bigserial primary key,
  user_id uuid not null,
  tabla text not null,
  fila jsonb not null,
  motivo text not null,
  creado timestamptz not null default now()
);
alter table public.respaldo_cuentas enable row level security;
revoke all on public.respaldo_cuentas from anon, authenticated;

create or replace function public._volver_cuenta_normal(p_email text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  u uuid;
  antes integer;
  despues integer;
begin
  select id into u from auth.users where lower(email) = lower(p_email);
  if u is null then
    return jsonb_build_object('ok', false, 'motivo', 'no existe');
  end if;

  -- La copia de lo que había.
  insert into public.respaldo_cuentas (user_id, tabla, fila, motivo)
  select u, 'accessory_inventory', to_jsonb(i), 'cuenta normal'
    from public.accessory_inventory i where i.user_id = u;
  insert into public.respaldo_cuentas (user_id, tabla, fila, motivo)
  select u, 'mascots', to_jsonb(m), 'cuenta normal'
    from public.mascots m where m.user_id = u;
  select count(*) into antes from public.accessory_inventory where user_id = u;

  -- Fuera de la lista de probadores (y por eso vuelve a las listas y rankings).
  update public.app_config
     set value = coalesce((select jsonb_agg(x) from jsonb_array_elements_text(value) x
                            where lower(x) <> lower(p_email)), '[]'::jsonb)
   where key = 'testers';

  -- El armario: se arma de nuevo solo con lo comprobable.
  delete from public.accessory_inventory where user_id = u;
  insert into public.accessory_inventory (user_id, accessory_id, qty)
  select u, f.a, count(*)
    from (
      select jsonb_array_elements_text(c.value -> 'free') as a
        from public.app_config c where c.key = 'accessories'
      union all
      select e.a
        from public.zone_claims z
        join public.app_config c on c.key = 'accessories',
        lateral jsonb_array_elements_text(c.value -> 'zones' -> (z.zone - 1)) as e(a)
       where z.user_id = u
      union all
      select e.a
        from public.logros_ganados g,
        lateral jsonb_array_elements_text(g.regalo -> 'accesorios') as e(a)
       where g.user_id = u and g.regalo ? 'accesorios'
    ) f
   group by f.a;
  select count(*) into despues from public.accessory_inventory where user_id = u;

  -- Lo que llevaba puesto y ya no tiene, se saca.
  update public.mascots m
     set equipped_accessories = coalesce((
           select jsonb_object_agg(e.key, e.value)
             from jsonb_each_text(coalesce(m.equipped_accessories, '{}'::jsonb)) e
            where exists (select 1 from public.accessory_inventory i
                           where i.user_id = u and i.accessory_id = e.value and i.qty > 0)
              -- y que siga en un lugar válido (un tesoro en un estante que
              -- ya no tiene deja de poder estar ahí).
              and not exists (
                select 1 from public.accessory_catalog c
                 where c.id = e.value
                   and case when c.lugar = 'tesoro' then not public._lugar_tesoro_ok(u, e.key)
                            else e.key <> c.lugar end)),
           '{}'::jsonb)
   where m.user_id = u;

  return jsonb_build_object('ok', true, 'accesorios_antes', antes, 'accesorios_despues', despues);
end;
$$;
revoke execute on function public._volver_cuenta_normal(text) from public, anon, authenticated;

-- Tu cuenta: normal desde ahora.
select public._volver_cuenta_normal('ozkrv1@gmail.com');
