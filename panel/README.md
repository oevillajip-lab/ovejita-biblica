# Panel de Ovi

Una sola página, sin compilar nada: se abre y anda.

## Qué hace

- **Reportes:** los problemas que mandan los jugadores, con quién lo mandó,
  su código, su liga y su versión de la app. Se responde desde acá y la
  respuesta le llega como aviso en la campanita del juego.
- **Jugadores:** buscar por nombre o código, ver su avance, su versión, cuánto
  juega y sus reportes, y poner o levantar una sanción.
- **Conexiones:** en línea ahora, cuántos jugaron hoy y en la semana, y qué
  versión tiene cada uno.
- **Versión:** la versión publicada y las compilaciones de prueba más
  nuevas; elegís una, escribís las novedades y tocás **Publicar** (función
  `publicar-version`, que solo deja a un administrador con su sesión). A
  todos les llega el aviso de actualización.
- **Retos (misiones especiales):** cargar, cambiar, prender o apagar retos con
  su juego, condición, meta, fechas y premio (talentos, espigas, lámparas o un
  accesorio). Avisa si el accesorio elegido también se vende en la tienda.

## Cómo entrar

Con tu correo y un código que llega por correo, igual que en el juego. Solo
entran los correos de `app_config.admins`.

## Dónde está la seguridad

**En el servidor, no acá.** Esta página usa la clave publicable de Supabase,
que está hecha para ir en el navegador y no es un secreto. Quién puede hacer
qué lo decide cada función del servidor, que comprueba el correo de quien
llama (`_es_admin`). Si alguien abre esta página con otra cuenta, no ve nada.

Lo que escribe un jugador se muestra siempre como **texto** (`textContent`),
nunca como HTML: por eso alguien no puede mandar algo que se ejecute acá.

## Probarlo

Abrir `index.html` en el navegador. Anda igual desde el disco.

## Dónde está publicado

https://oevillajip-lab.github.io/ovejita-actualizaciones/panel/

Es una copia de este `index.html` en `docs/panel/` del repo
ovejita-actualizaciones. Cuando se cambia el panel acá, hay que copiarlo allá
también.

## Otra opción: Cloudflare Pages

1. Entrar a dash.cloudflare.com → Workers y Pages → Crear → Pages →
   Conectar a Git → elegir el repo `ovejita-biblica`.
2. Configuración de compilación: ninguna (sin comando). Directorio de salida:
   `panel`.
3. Guardar: queda en una dirección `….pages.dev` y se actualiza solo en cada
   subida a main.
4. Recomendado: Zero Trust → Access → Aplicación para esa dirección, con
   permiso solo para tu correo. Así la página ni siquiera carga para otros
   (igual, sin ser administrador no se ve nada).
