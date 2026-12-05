-- El perfil dice cómo está la amistad conmigo.
select pg_temp.como(:'ana');
select pg_temp.debe((public.perfil_jugador(:'caro') ->> 'amistad') is null, 'sin amistad');
insert into public.friendships (requester, addressee, status) values (:'ana', :'caro', 'pending') on conflict do nothing;
select pg_temp.debe((public.perfil_jugador(:'caro') ->> 'amistad') = 'enviada', 'la mandé yo');
select pg_temp.como(:'caro');
select pg_temp.debe((public.perfil_jugador(:'ana') ->> 'amistad') = 'recibida', 'me la mandaron');
update public.friendships set status = 'accepted' where requester = :'ana' and addressee = :'caro';
select pg_temp.debe((public.perfil_jugador(:'ana') ->> 'amistad') = 'amigos', 'somos amigos');
