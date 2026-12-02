-- Envíos repetidos: el servidor no deja mandar dos veces lo mismo.
select pg_temp.como(:'ana');
select public.send_friend_request(:'caro');
select public.send_friend_request(:'caro');
reset role;
select pg_temp.debe((select count(*) from public.friendships
  where (requester = :'ana' and addressee = :'caro') or (requester = :'caro' and addressee = :'ana')) = 1,
  'dos solicitudes de amistad dejan una sola');
