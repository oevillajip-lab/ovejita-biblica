-- Crear el perfil como lo hace la app (con nombre_cambios) funciona, y el
-- servidor arranca los cambios de nombre en 0 aunque el teléfono mande otra cosa.
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000f1', 'nuevo@x');
select pg_temp.como('00000000-0000-0000-0000-0000000000f1');
set role authenticated;
insert into public.profiles (user_id, age_group, display_name, avatar_color, cumple_dia, cumple_mes, nombre_cambios)
values ('00000000-0000-0000-0000-0000000000f1', 'adults', 'Nuevo', 'celeste', null, null, -50);
reset role;
select pg_temp.debe((select nombre_cambios from public.profiles
                     where user_id = '00000000-0000-0000-0000-0000000000f1') = 0,
                    'se crea y los cambios de nombre arrancan en 0');
