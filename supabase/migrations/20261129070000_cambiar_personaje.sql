-- El jugador puede cambiar entre ovejita y ovejito (solo personajes elegibles).

create or replace function public.check_selectable_character()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.characters
    where id = new.character_id and enabled and is_selectable_as_main
  ) then
    raise exception 'personaje no disponible: %', new.character_id;
  end if;
  return new;
end;
$$;

create trigger mascots_selectable_character
  before insert or update of character_id on public.mascots
  for each row execute function public.check_selectable_character();

revoke execute on function public.check_selectable_character() from public, anon, authenticated;

grant update (character_id) on public.mascots to authenticated;
