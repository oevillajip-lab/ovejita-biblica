# Web app de Ovi (para iPhone y cualquier navegador)

La APK de Android **no se toca**: se sigue compilando de `app/` como siempre.
La web app vive entera en esta carpeta y nunca escribe en `app/`.

## Cómo se arma

`python web_app/armar.py` (lo corre la tarea **Web app** de GitHub):

1. Copia `app/` a `web_app/_copia/` (solo lee `app/`).
2. Saca de la copia lo que solo usa el teléfono (`quitar.txt`).
3. Pone encima los archivos de `reemplazos/` (versiones web completas) y la
   carpeta `web/` (página, ícono y el ayudante de los juegos `juegos/sw.js`).
4. Aplica los `parches/<ruta>.json`: cambios chicos y exactos
   (`buscar` → `poner`) sobre la copia.
5. Revisa la copia (`flutter analyze`, sin avisos) y compila la web.

Así la web toma sola cada cambio de la app. Si en `app/` cambia justo algo
que la web reemplaza o parcha, el armado frena y dice qué revisar: se traba
la web, nunca la APK. Después de revisar un reemplazo completo:
`python web_app/armar.py --anotar` (guarda las huellas en `reemplazos.json`).

## Qué cambia en la web

- **Contenido** (`reemplazos/lib/core/resources/recursos.dart`): no hay
  carpeta propia; cada archivo se pide a su dirección del servidor y lo
  guarda el navegador.
- **Juegos web** (`reemplazos/lib/games/web/juego_web.dart` + `web/juegos/sw.js`):
  el juego va en un iframe y el ayudante entrega sus archivos desde el
  servidor; el puente con la app (`partes/puente.dart`) es el mismo.
- **Equipo**: anota el navegador en vez del teléfono.
- **Parches**: sonido y música desde la dirección del servidor; lámparas sin
  `/proc/uptime`; red sin consulta de bajo nivel; preguntas guardadas en el
  navegador; compartir versículo sin archivo; sin instalador de versiones;
  Google vuelve a la misma página.

## Aviso para instalar

`web/instalar.js`: en Android y computadora frena el aviso genérico del
navegador y muestra el de Ovi (botón Instalar → «¡Listo!»). En iPhone/iPad
guía los pasos (Compartir → Agregar a inicio), porque Apple no deja instalar
con un botón. Abierta desde el acceso directo no aparece; con «Ahora no»
vuelve a los 3 días.

## Avisos (notificaciones)

- `reemplazos/lib/core/push/push_service.dart`: Firebase con la config web
  pública y la clave VAPID; registra el destino como `plataforma = 'web'`.
  No pide permiso solo: espera el evento `ovi-avisos`.
- `web/instalar.js`: tarjeta «Activa los avisos» (el iPhone solo deja pedir
  el permiso con un toque y con Ovi instalada en la pantalla de inicio).
- `web/firebase-messaging-sw.js`: muestra el aviso con el juego cerrado y al
  tocarlo abre el juego.
- Servidor: los mismos envíos de siempre (FCM por FID); «Nueva versión» no
  va a los navegadores.

## Dónde se publica

Tarea **Web app** (a mano) → Cloudflare R2, carpeta `web/`, junto a las
imágenes del juego:
https://pub-3199a90d279e4e33b0831beb1e2cdccc.r2.dev/web/index.html

La tarea Contenido no borra `web/` (`--exclude "web/*"`).

Para entrar con Google desde la web, la dirección tiene que estar en
Supabase → Authentication → URL Configuration → Redirect URLs.
