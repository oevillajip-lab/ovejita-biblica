-- Biblia de estudio: marcadores de colores, favoritos y notas en versículos
-- o capítulos enteros (versiculo = 0). Se guardan por partida (niños o
-- mayores), como lo leído, así no se pierden al cambiar de teléfono.

create table public.biblia_marcas (
  user_id uuid not null references auth.users (id) on delete cascade,
  slot text not null check (slot in ('ninos', 'adultos')),
  libro text not null check (char_length(libro) between 1 and 40),
  capitulo smallint not null check (capitulo between 1 and 200),
  versiculo smallint not null check (versiculo between 0 and 200),
  color text check (color ~ '^[a-z_]{1,20}$'),
  favorito boolean not null default false,
  nota text not null default '' check (char_length(nota) <= 1000),
  actualizada timestamptz not null default now(),
  primary key (user_id, slot, libro, capitulo, versiculo)
);
alter table public.biblia_marcas enable row level security;
create policy "biblia marcas: ver las propias" on public.biblia_marcas
  for select to authenticated using (user_id = (select auth.uid()));
grant select on public.biblia_marcas to authenticated;

-- Las marcas de la partida que se está jugando.
create or replace function public.biblia_marcas()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'libro', m.libro, 'capitulo', m.capitulo, 'versiculo', m.versiculo,
           'color', m.color, 'favorito', m.favorito, 'nota', m.nota,
           'actualizada', m.actualizada)
         order by m.actualizada desc), '[]'::jsonb)
  from public.biblia_marcas m
  where m.user_id = auth.uid() and m.slot = public.save_slot();
$$;
revoke execute on function public.biblia_marcas() from public, anon;
grant execute on function public.biblia_marcas() to authenticated;

-- Guarda una marca. Sin color, sin favorito y sin nota, la marca se quita
-- (el jugador la desmarcó). Tope: 5000 marcas por partida.
create or replace function public.biblia_marcar(
  p_libro text, p_capitulo integer, p_versiculo integer,
  p_color text, p_favorito boolean, p_nota text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_slot text;
  v_nota text := left(trim(coalesce(p_nota, '')), 1000);
  v_color text := nullif(p_color, '');
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'not_signed_in');
  end if;
  if p_libro is null or char_length(p_libro) not between 1 and 40
     or p_capitulo is null or p_capitulo not between 1 and 200
     or p_versiculo is null or p_versiculo not between 0 and 200
     or (v_color is not null and v_color !~ '^[a-z_]{1,20}$') then
    return jsonb_build_object('ok', false, 'reason', 'invalid');
  end if;
  v_slot := public.save_slot();
  if v_color is null and not coalesce(p_favorito, false) and v_nota = '' then
    delete from public.biblia_marcas
      where user_id = me and slot = v_slot and libro = p_libro
        and capitulo = p_capitulo and versiculo = p_versiculo;
    return jsonb_build_object('ok', true, 'quitada', true);
  end if;
  if (select count(*) from public.biblia_marcas where user_id = me and slot = v_slot) >= 5000
     and not exists (select 1 from public.biblia_marcas
                     where user_id = me and slot = v_slot and libro = p_libro
                       and capitulo = p_capitulo and versiculo = p_versiculo) then
    return jsonb_build_object('ok', false, 'reason', 'lleno');
  end if;
  insert into public.biblia_marcas (user_id, slot, libro, capitulo, versiculo, color, favorito, nota)
  values (me, v_slot, p_libro, p_capitulo, p_versiculo, v_color, coalesce(p_favorito, false), v_nota)
  on conflict (user_id, slot, libro, capitulo, versiculo) do update
    set color = excluded.color, favorito = excluded.favorito, nota = excluded.nota,
        actualizada = now();
  return jsonb_build_object('ok', true);
end;
$$;
revoke execute on function public.biblia_marcar(text, integer, integer, text, boolean, text) from public, anon;
grant execute on function public.biblia_marcar(text, integer, integer, text, boolean, text) to authenticated;
