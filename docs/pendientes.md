# Pendientes

Lo que quedó decidido con Ozz pero todavía no se hizo. Al retomarlo, se borra
de acá.

## Aventura: estrellas por parada y precio del mundo (pide compilar)

- **Estrellas en cada parada** del mapa: 3 estrellas, las no logradas
  apagadas, y el total del mundo (por ejemplo «14 de 18 ★»). Las estrellas ya
  se guardan en el servidor (`map_progress.stars`, por índice de parada) y la
  app ya las lee (`AppState.mapStars`); falta dibujarlas en el mapa.
- **Precio del mundo siguiente según las estrellas del mundo terminado**
  (decidido): 90 % o más de las estrellas posibles → gratis; más del 50 % →
  5 talentos; si no → 10. Los porcentajes y precios van en `app_config`
  (`map`), y lo calcula `unlock_zone` en el servidor, con su prueba.
- **Arreglar de paso:** el cartel de abrir mundo tiene el «5» escrito en el
  código (`adventure_screen.dart`, «Abrir por 5 …» y el control de si
  alcanza). Tiene que mostrar el precio que da el servidor.
- **Ayudas:** explicarlo muy breve en las ayudas (`contenido/…/guias.json`:
  «mapa» y la guía completa).
- Idea a futuro: pasar la pantalla del mapa a HTML, como los juegos, para que
  su diseño se cambie sin compilar.

## Juegos del teléfono

- Arma la figura, Junta tu rebaño, ¿Dónde está la ovejita? y Trivia todavía
  son nativos: no tienen el resumen de estrellas ni la línea de estrellas en
  la entrada. Se suma al pasarlos a HTML.
