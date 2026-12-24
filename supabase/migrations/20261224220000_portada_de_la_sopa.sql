-- La sopa de letras quedó sin portada: en la lista de minijuegos salía una
-- tarjeta de color con el nombre y nada más. Se le pone el dibujo de las
-- tablas, que es el mismo que usa su pantalla de entrada.
--
-- (Las portadas del elegidor de desafíos van aparte, en juegos.json →
-- «portadas», que es contenido y se publica sin compilar.)

update public.games
   set config = jsonb_set(config, '{web,portada}', '"objetos/tablas.png"')
 where id = 'sopa' and config ? 'web';
