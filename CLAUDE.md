# Reglas del proyecto Ovi: aventura bíblica

## Calidad: nunca parches
- Ningún error, advertencia o falla se ignora, se apaga, se silencia ni se
  esquiva. Siempre se busca la causa real, se arregla y se verifica.
- Eso vale también para los comandos: prohibido `|| true`, `2>/dev/null` y
  cualquier cosa que se trague un error. Pasó: un `|| true` al final de un
  push se tragó el fallo y se dio por subido algo que no estaba. Para subir se
  usa `scripts/subir.sh`, que corre las pruebas, se pone al día y corta a la
  vista si algo falla.
- No depende de acordarse: `scripts/sin_parches.py` busca los silenciadores
  en todo el repositorio (`|| true`, `2>/dev/null`, `set +e`, `--no-verify`,
  `push --force`, `catch (_)`, `catch {}`, `// ignore:`, `# noqa`,
  `when others then null`) y corta. Corre al subir y en la revisión de
  GitHub. Si uno hace falta de verdad, se declara en la misma línea con
  `parche-permitido: motivo`, para que quede a la vista y con su razón.
- Prohibido desactivar controles (lint, tests, análisis) para que algo pase.
- Prohibido `// ignore:` u otros silenciadores salvo que la causa esté
  documentada y no exista alternativa correcta; en ese caso se consulta antes.
- El código queda ordenado, limpio y sin advertencias (`flutter analyze`
  sin issues, tests en verde, compilación sin errores).

## Estructura (ver docs/estructura.md)
- Cada juego en `app/lib/games/<juego>/`; cada pantalla en
  `app/lib/features/<pantalla>/`. Nada de un juego fuera de su carpeta.
- Cada juego existe UNA sola vez y se abre solo con
  `CatalogoJuegos.abrir(id, partida)` (lista, desafíos, aventura, todo). Si
  está en HTML en el servidor, no queda copia en la app.
- Archivo de más de ~500 líneas se parte por función en `partes/` y
  `widgets/` (part de la misma biblioteca).
- Nunca `catch (_)` callado: `Errores.anotar(fallo, pila, 'lugar')`.
- Todo se ve al instante, con o sin conexión: al tocar, la pantalla cambia
  ya (estado local), y el servidor se entera por detrás (`ColaAcciones`
  para lo que no da premio). Los numeritos viven en `Pendientes`; una
  pantalla con datos de otras usa `AlVolver` para ponerse al día sola.
- Diseño: textos con `TextoUnaLinea` / `TamanoComun` (core/ui/diseno.dart).
- Todo texto visible va con `Interfaz.t('clave', 'texto')`, todo `AppButton`
  lleva `id:` y otros botones van en `BotonServidor`; las pantallas se abren
  con `RutaServidor`. Después: `python scripts/interfaz_inventario.py`.
- Toda lista de niveles, rangos o títulos va de menor a mayor.
- Un juego nuevo sale LARGADO (`solo_probadores = false`). El modo pruebas no
  sirve: la app pide la lista de juegos antes de identificarse, así que un
  juego en pruebas no lo ve nadie, ni el probador.
- Un juego nuevo se juega solo Y se desafía, con su ganador y sus desempates.
  Lo controla `supabase/pruebas/prueba_todo_juego_nuevo.sql`: portada, tope de
  puntaje, caso en `_desafio_filas` y los datos que ese desempate lee guardados
  en `desafio_mini_terminar`. Si no se puede desafiar, va escrito por qué en
  `config.web.sin_desafio` + `sin_desafio_por_que`.
- Arreglar el código de un juego HTML no alcanza: hasta rearmarlo, la gente
  sigue jugando el HTML viejo. Se rearman todos con
  `python3 -I scripts/armar_juegos.py` (las carpetas del servidor no siempre
  se llaman igual que el juego: están en `juegos-html/publicados.json`).
- `scripts/probar_juegos.py` abre cada juego en un navegador de verdad, lo
  hace empezar y corta si hay errores, archivos que faltan, pantalla vacía o
  dibujos que el juego no declara. Corre solo al subir cuando se tocó un
  juego. Existe porque estos fallos no tiran error: el rompecabezas repartía
  candados y espigas, la sopa se quedaba colgada en la carga.
- Un juego donde hay que DISTINGUIR un dibujo de otro (memoria, el
  rompecabezas, Todos al arca, Elegir, ¿Dónde está la ovejita?, Arma la
  figura) lo declara con `"dibujos_distintos": true` en su recursos.json, y
  no puede tener dos dibujos iguales entre los suyos: saldrían cuatro cartas idénticas en dos parejas y dos iguales no
  valdrían como pareja. Lo controla `scripts/probar_juegos.py` comparando los
  dibujos en color; los parecidos a propósito (la oveja crema y la gris, el
  arca en etapas) no cuentan.
- Un juego que ELIGE un dibujo elige sobre `R.propios`, nunca sobre `R.img`:
  `R.img` trae además los íconos de la app. El armado no deja construir un
  juego que lo haga mal.
- Toda regla nueva del servidor lleva su prueba en `supabase/pruebas/`.
  Una migración que borra filas lo declara (`-- permite-borrar: tabla`).

## Trabajo
- Responder siempre en español.
- Secretos solo en el servidor o en GitHub Secrets; nunca en el código ni en
  el teléfono.
- La lógica de economía se valida en el servidor.
- Ningún texto (ayudas, avisos, mensajes, web) lleva números o nombres de la
  economía escritos a mano: se usan `{{valores}}` de app_config (ver
  docs/servidor-control.md, «Textos con valores»).
- Contenido (historias, accesorios, preguntas) va por servidor / carpeta
  `contenido/`; se compila solo para cambios de app.
- REGLA ABSOLUTA: cambiar o agregar imágenes, mapas, personajes, accesorios
  (y su armado: tamaños, posiciones, orden de capas, emociones) NUNCA
  requiere compilar el APK. Todo eso vive en `contenido/` y el juego lo lee
  del servidor. Si algo de contenido quedó en el código, se pasa a datos;
  jamás se resuelve con una compilación.
- El APK se compila solo a mano (botón en GitHub) y con confirmación
  explícita del usuario. Antes de cada subida se dice si toca código de la
  app.

## Cómo trabajar (para no desperdiciar)
- Antes de escribir una clase o función nueva, buscar el nombre en el repo.
  Puede ya existir y estar mejor resuelta.
- Un fallo que no se arregla desde acá (facturación, cuota, red, permisos):
  avisar y parar. Cero reintentos.
- Una sola consulta por vez para saber un resultado. Nunca una en segundo
  plano y otra directa a la vez.
- No subir hasta haber corrido todo lo que se puede correr local
  (`dart format`, pruebas SQL). Cada vuelta de CI son 2 minutos y medio.
- Dart no acepta tildes ni eñes en los nombres: `final llegó` no compila.
- Insertar un mundo en el mapa corre de lugar todo lo que se gana «por zona»:
  los accesorios de `contenido/accesorios/<lugar>/bloqueados/zona-N/` hay que
  remapearlos a su mundo de siempre, o se desbloquean en el equivocado.
- Para saltear nulos en una lista va `?expresion`, no `if (x case final y?) y`:
  el análisis lo exige (`use_null_aware_elements`).
- Un archivo `part of` no tiene imports propios: lo que use va importado en
  la biblioteca padre.

## Ritmo de trabajo (el usuario paga cada minuto)
- Un cambio, se sube, y **se corta ahí**: «subí esto, estamos acá». No seguir
  de largo con lo siguiente sin que el usuario lo pida.
- Nunca dejarlo esperando sin noticias. Si algo va a tardar, decirlo y parar.
- Si algo falla: un intento, y si vuelve a fallar se le avisa. Nunca insistir
  solo.
- No quedarse mirando un workflow. Se avisa que está corriendo y se corta.
- Decidir el enfoque **antes** de programar. No construir tres versiones
  mientras se conversa cuál conviene.
