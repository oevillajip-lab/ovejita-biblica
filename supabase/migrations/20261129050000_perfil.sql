-- Perfil: color del ícono del jugador. El ícono es la cabecita de su propia
-- ovejita sobre este color.

alter table public.profiles
  add column avatar_color text not null default 'celeste'
  check (avatar_color in ('celeste', 'amarillo', 'naranja', 'rosa', 'violeta', 'verde', 'turquesa', 'coral'));

-- El jugador puede cambiar su nombre visible y el color de su ícono
-- (la edad sigue protegida por el PIN de adulto).
grant update (display_name, avatar_color, updated_at) on public.profiles to authenticated;
