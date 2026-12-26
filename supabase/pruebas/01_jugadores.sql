-- Jugadores de prueba: Ana (adulta), Beto (niño 7-11), Caro (adulta), Dani (3-6).
insert into auth.users (id, email) values
 ('00000000-0000-0000-0000-00000000000a','ana@x'),
 ('00000000-0000-0000-0000-00000000000b','beto@x'),
 ('00000000-0000-0000-0000-00000000000c','caro@x'),
 ('00000000-0000-0000-0000-00000000000d','dani@x');
insert into public.profiles (user_id, display_name, age_group) values
 ('00000000-0000-0000-0000-00000000000a','Ana','adults'),
 ('00000000-0000-0000-0000-00000000000b','Beto','kids_7_11'),
 ('00000000-0000-0000-0000-00000000000c','Caro','adults'),
 ('00000000-0000-0000-0000-00000000000d','Dani','kids_3_6');
insert into public.mascots (user_id, character_id, name) values
 ('00000000-0000-0000-0000-00000000000a','ovejita','Lana'),
 ('00000000-0000-0000-0000-00000000000b','ovejito','Copito'),
 ('00000000-0000-0000-0000-00000000000c','ovejita','Nube'),
 ('00000000-0000-0000-0000-00000000000d','ovejita','Mimi');
insert into public.push_tokens (token, user_id) values
 ('tok-a','00000000-0000-0000-0000-00000000000a'),('tok-b','00000000-0000-0000-0000-00000000000b');

