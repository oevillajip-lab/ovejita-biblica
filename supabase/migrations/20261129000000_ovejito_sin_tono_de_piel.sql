-- Se elimina la elección de tono de piel. En su lugar, el jugador elige
-- entre la ovejita y el ovejito (dos personajes con el mismo cuerpo).
insert into public.characters (id, name, enabled, is_selectable_as_main) values ('ovejito', 'Ovejito', true, true)
on conflict (id) do update set enabled = true, is_selectable_as_main = true;

alter table public.mascots drop column skin_tone;
