# Pendientes

Lo que quedó decidido con Ozz pero todavía no se hizo. Al retomarlo, se borra
de acá.

## Aventura

- Idea a futuro: pasar la pantalla del mapa a HTML, como los juegos, para que
  su diseño se cambie sin compilar.

## Juegos del teléfono

- Arma la figura, Junta tu rebaño, ¿Dónde está la ovejita? y Trivia todavía
  son nativos: no tienen el resumen de estrellas ni la línea de estrellas en
  la entrada. Se suma al pasarlos a HTML.

## Web app (22/12/2026)

Rama `web-app`, carpeta `web_app/` (ver su LEEME). Publicada en
https://pub-3199a90d279e4e33b0831beb1e2cdccc.r2.dev/web/index.html con la
tarea **Web app** (`gh workflow run web.yml --ref main -f rama=web-app`).
La APK no se toca.

1. Ozz prueba en iPhone: instalar (Compartir → Agregar a inicio), activar
   avisos, que lo desafíen y ver si llega la notificación.
2. Que **Publicar** (panel) también arme la web con el código de esa APK
   publicada (hoy se arma de la rama `web-app`, que tiene `app/` de esa
   noche): la tarea debe tomar `app/` del commit publicado y `web_app/` de
   la rama; el botón Publicar dispara la tarea (falta token de GitHub con
   permiso de Actions guardado en Supabase).
3. Dominio propio (Cloudflare) y pasar la web ahí; después Supabase Pro.

## Para el próximo commit de la app (25/12/2026)

Salieron en los correos de errores de la 1.0.18. Son código de la app, así que
entran en la web app enseguida y en el APK recién al compilarlo.

1. **Las preguntas guardadas se pueden corromper**
   (`preguntas_guardadas.leer — FormatException: Filter error, bad data`,
   `core/offline/preguntas_guardadas.dart:209`). `_guardar()` escribe encima
   del archivo bueno de una sola pasada: si el teléfono se apaga, Android mata
   la app o no hay espacio, queda cortado y al abrir no se puede descomprimir.
   El `catch` lo anota y sigue, así que el jugador arranca con CERO preguntas,
   no con pocas, y el aviso de «te quedan pocas» no salta: sin conexión se
   queda sin nada.
   - Escribir en un archivo aparte y recién después reemplazar el bueno, para
     que un corte deje el guardado anterior en lugar de nada.
   - Si igual no se puede leer, borrarlo y volver a bajarlo apenas haya
     conexión, en vez de quedarse callado con la lista vacía.

2. **El aviso «no se pudo jugar» revienta si la pantalla ya se cerró**
   (`_TypeError: Null check operator used on a null value`,
   `core/ui/lamp_toast.dart:49`, desde `game_dialog.dart:284`). `Navigator.of`
   sobre un contexto ya desmontado. Comprobar `mounted` antes de usarlo.

3. **La configuración del servidor se baja una sola vez, antes de
   identificarse** (`app/lib/app.dart`). Con la cuenta guardada se entra con la
   copia del teléfono y la bajada nueva solo se guarda para la próxima vez
   (`_ponerAlDia` descarta el resultado). Por eso un juego con
   `solo_probadores` no lo ve nadie, ni el probador (pasó con la sopa y con el
   crucigrama), y cualquier cambio del servidor tarda un arranque de más.
   Volver a pedirla una vez que la sesión está lista y USAR esa respuesta.
   Hasta que esto esté, un juego nuevo sale largado (ya está en CLAUDE.md).

## Para el próximo commit de la app (26/12/2026) — el candado

4. **El selector de desafíos no muestra el candado.** La lista de juegos para
   desafiar la arma la app con `JuegoDesafio.cargar(config.desafios)`, que es
   una lista global igual para todos, sin mirar qué tiene desbloqueado el
   jugador. Desde el servidor no se puede filtrar: no hay llamada por jugador
   en esa pantalla. El agujero ya está tapado (el servidor rechaza crear el
   desafío con «juego_bloqueado» y no crea nada), pero el jugador se entera
   recién al tocar. Falta dibujar el candado ahí, como en minijuegos.

5. **El candado de minijuegos muestra estado viejo.** Visto el 26/12: la app
   mostraba Sopa de letras, ¡Salta!, Bloques del templo y El laberinto con
   candado y precio 20, cuando en el servidor los cuatro estaban desbloqueados
   desde el 2 y el 5 de diciembre, con partidas jugadas. El precio sí era el
   correcto para 11 juegos abiertos, así que la app conocía la cuenta pero no
   la lista. Hay que revisar cuándo se carga `juegos_estado` y si se está
   usando una copia vieja (misma familia que el punto 3: pedir los datos antes
   de que la sesión esté lista).
   No es urgente por plata: `desbloquear_juego` comprueba `_juego_libre` antes
   de cobrar y devuelve «ya» sin tocar los talentos, así que tocar ese candado
   no cobra de nuevo.
