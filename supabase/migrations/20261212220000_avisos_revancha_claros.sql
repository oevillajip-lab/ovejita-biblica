-- Avisos de desafío más claros: la revancha se anuncia como revancha, y a
-- quien perdió (o empató) un desafío que le hicieron se le recuerda que
-- puede pedirla. El aviso ya lleva desafio_id: tocarlo abre ese desafío.
create or replace function public._aviso_desafio()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  juego text := case new.juego
    when 'trivia' then 'Trivia' when 'girar' then '¡A girar!' when 'laberinto' then 'El laberinto'
    when 'memoria' then 'Memoria' when 'bloques' then 'Bloques del templo'
    when 'rebano' then 'El rebaño' else 'La honda de David' end;
  datos jsonb := jsonb_build_object('desafio_id', new.id);
  u uuid;
  otro uuid;
  puede_revancha boolean;
begin
  if new.estado = old.estado then
    return new;
  end if;
  if new.estado = 'esperando' then
    if new.revancha_de is not null then
      perform public._aviso(new.rival, 'desafio', '¡Te pidieron la revancha!',
        public._desafio_nombre(new.retador) || ' quiere la revancha en ' || juego || '. ¡Juega ahora!',
        datos || jsonb_build_object('revancha', true));
    else
      perform public._aviso(new.rival, 'desafio', '¡Te desafiaron!',
        public._desafio_nombre(new.retador) || ' te desafió a ' || juego || '. ¡Juega ahora!', datos);
    end if;
  elsif new.estado = 'rechazado' then
    perform public._aviso(new.retador, 'desafio_resultado', 'Desafío rechazado',
      public._desafio_nombre(new.rival) || ' no aceptó tu desafío de ' || juego, datos);
  elsif new.estado = 'terminado' then
    foreach u in array array[new.retador, new.rival] loop
      otro := case when u = new.retador then new.rival else new.retador end;
      -- Solo el desafiado pide revancha, y no de una revancha.
      puede_revancha := u = new.rival and new.revancha_de is null and new.ganador is distinct from u;
      perform public._aviso(u, 'desafio_resultado',
        case when new.empate then '¡Empate!' when new.ganador = u then '¡Ganaste una perla!'
             else 'Desafío terminado' end,
        case when new.empate then 'Empataron con ' || public._desafio_nombre(otro) || ' en ' || juego
             when new.ganador = u then 'Le ganaste a ' || public._desafio_nombre(otro) || ' en ' || juego
             else 'Ganó ' || public._desafio_nombre(otro) || ' en ' || juego end
        || case when puede_revancha then '. ¡Toca para pedir la revancha!' else '' end,
        datos || case when puede_revancha then jsonb_build_object('revancha', true) else '{}'::jsonb end);
    end loop;
  end if;
  return new;
end;
$$;
revoke execute on function public._aviso_desafio() from public, anon, authenticated;
