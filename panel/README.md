# Panel de Ovi

Una sola página, sin compilar nada: se abre y anda.

## Qué hace

- **Reportes:** los problemas que mandan los jugadores, con quién lo mandó,
  su código, su liga y su versión de la app. Se responde desde acá y la
  respuesta le llega como aviso en la campanita del juego.
- **Jugadores:** buscar por nombre o código, ver su avance y sus reportes, y
  poner o levantar una sanción.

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

## Publicarlo (opcional)

Cloudflare Pages, apuntando a este repo con la carpeta `panel/` como raíz.
Publica solo en cada push, sin ningún token. Encima conviene poner Cloudflare
Access con el correo, para que ni siquiera cargue la página quien no sea vos.
