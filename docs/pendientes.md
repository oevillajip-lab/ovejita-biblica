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
