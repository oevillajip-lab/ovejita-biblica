# Traspaso: dónde quedó «Ovi: aventura bíblica»

Documento para que cualquier persona o IA retome el trabajo exactamente
donde quedó. Última actualización: 3 de diciembre de 2026 (b172).

Leer primero, en este orden: `CLAUDE.md` (reglas obligatorias),
`docs/estructura.md`, `docs/diseno.md`, `docs/servidor-control.md`,
`docs/compilar-y-probar.md`.

---

## 1. Qué es

Juego móvil cristiano (Android) para niños, jóvenes y adultos: una ovejita
mascota que se cuida, aventura con mapa, trivia, minijuegos, historias,
Biblia con estudio y planes, desafíos entre amigos, rebaños (grupos) con
retos de lectura y ligas.

- **Autor / dueño:** Oscar «Ozz». Habla español con voseo (Paraguay).
- **App:** Flutter (`app/`). Paquete propio `material_ui` en lugar de
  `material`.
- **Servidor:** Supabase (proyecto `vpsalqovbrxzeubajsid`,
  `ovejita-biblica`, región sa-east-1). Toda la lógica de economía se valida
  en el servidor (funciones SQL `security definer`).
- **Contenido:** carpeta `contenido/` (imágenes, historias, preguntas,
  JSON de configuración). Se sube al servidor solo y la app lo descarga
  por hash. Cambiar contenido **nunca** requiere compilar.
- **Repo:** `oevillajip-lab/ovejita-biblica` (privado). Las APK se publican
  en `oevillajip-lab/ovejita-actualizaciones` (releases `bNNN`).

## 2. Cómo trabajar con Ozz (importante)

- Responder siempre en español, con voseo, corto y claro (lee en el
  celular).
- Él dicta; yo enumero lo que voy a hacer; él aprueba («dale», «sí»).
- **Nunca compilar sin su confirmación explícita.** Antes de compilar,
  decir si toca código de la app.
- Cambios grandes de pantalla: primero un ejemplo visual (HTML/imagen) y
  después código.
- Todo modular, en carpetas separadas, sin parches (ver `CLAUDE.md`).
- No le gustan los espacios vacíos ni las pantallas apretadas; prefiere
  todo en una pantalla, sin scroll del marco.
- Rechazó: la grilla en la Biblia (dos veces). La Biblia queda con su
  diseño de lista.

## 3. Ramas y estado actual

| Rama | Para qué | Estado |
|---|---|---|
| `main` | Producción. Un push aplica migraciones (workflow Supabase) y sube contenido (workflow Contenido). | **Desde el 3/12 incluye toda la rama `diseno/nuevo-orden`** (temas, diseño nuevo, voz, buscador de estudio) más lo de la sección 5b. |
| `pantalla/amigos-en-linea` | Rama de trabajo anterior (b169). | Ya está en `main`. |
| `diseno/nuevo-orden` | Rediseño estilo «juego» (tipo Clash). | Ya juntada con `main`: se trabaja en `main`. |

Compilaciones de prueba (prerelease, no les llegan a los jugadores):
b170, b171, b172 (rama de diseño), b174 (salió de `main` SIN la rama: no
usar). La siguiente sale de `main` ya juntado.

**Antes de trabajar, mirar todas las ramas** (`git branch -a` y
`git log origin/main..origin/<rama>`): la b174 salió sin los temas por
trabajar solo sobre `main`.

## 4. Lo que tiene la rama `diseno/nuevo-orden`

### Molde de pantallas (docs/diseno.md)
- `app/lib/core/ui/disposicion/`:
  - `PantallaFija`: arriba fijo, cuerpo que llena, barra abajo.
  - `AjustarAlto`: achica el contenido entero si no entra.
  - `BarraAbajo`: barra fija de 5 botones, el del medio grande.
  - `FilaBotones`: botones iguales en fila.
  - `DisenoDatos`: lee `contenido/recursos/assets/diseno/diseno.json`
    (qué botón va a cada lado de la ovejita, la barra de abajo, títulos,
    colores, imágenes, ovejita paseando). Sin compilar.
- `app/lib/features/mascot/ovejita_paseando.dart` y
  `lista_con_ovejita.dart`: rellenan huecos con la ovejita caminando.

### Pantallas
- **Inicio** (`features/home/`): cabecera de siempre, ovejita al centro
  con Armario/Gestos/Rebaño a la izquierda y Álbum/Historias/Biblia a la
  derecha, Panza con «Comer», barra abajo: Amigos, Desafíos, ¡Jugar!,
  Misiones, Logros. Destinos en `partes/destinos.dart`; «¡Jugar!» abre
  `partes/jugar.dart` (modos + minijuegos).
- **Trivia:** la pregunta se achica; «Siguiente» fijo abajo.
- **Rebaño:** fila Mensajes/Invitar/Código/Salir y pestañas
  Retos/Miembros.
- **Ajustes, Información, Guía:** `ListaConOvejita`.
- **Biblia:** volvió a su diseño de lista (a pedido de Ozz).

### Temas (Ajustes → Temas)
- `core/theme/temas.dart` + `features/temas/temas_screen.dart`.
- Predefinido para todos: **Niños** (estilo colorido). Otros: Blanco,
  Arena, Cielo, Pastel, Menta (estilo liso). Grilla 3×2.
- `AppColors` ya **no es const**: los colores cambian en vivo al elegir
  tema (se guardan en el teléfono). Lista y colores en
  `contenido/recursos/assets/temas/temas.json`.
- El estilo ya no depende de la edad; solo del tema.

### Compartir versículo
- Fondo: el logo de Ovi repetido al azar, apenas visible. Configurable en
  `contenido/recursos/assets/compartir/compartir.json` + `marca.png`.

### Buscador de Mi estudio
- `features/bible/estudio/buscar_estudio.dart`: busca en el texto de cada
  versículo marcado (antes solo libro/capítulo/nota), sin tildes, a medio
  escribir, plurales, sinónimos y citas («Deuteronomio 5:10»); resalta.

### Voz (lectura en voz alta)
- `core/sound/voz.dart`: lee en partes lo largo, sabe quién habla, se
  calla al navegar (`VozAlNavegar` en `app.dart`).
- `core/ui/boton_leer.dart`: parlante que late al aparecer, se vuelve
  «parar», se calla si el texto cambia o desaparece.
- Está en: trivia (se calla al elegir), Biblia (capítulo entero), Mi
  estudio (cada tarjeta), versículo del día, ventanas de ayuda.
- Historias: se narran solas al entrar y avanzan al terminar; el parlante
  del globito las silencia (queda guardado).

## 5. Lo que ya está en producción (`main`), en resumen

Etapas 0–4 (migraciones `20261202220000` a `20261202260000`):
economía segura (topes, una vez por pregunta, sin trampas offline),
reloj del servidor, envíos con esperas tras rechazo, rebaños con
semillas/títulos/retos de lectura/examen/reto del día/ligas, competencias
entre rebaños con premio en talentos, juegos bloqueados con talentos,
tienda, compartir versículo (2 por día), racha, planes de lectura, «Para
padres» (límite de minutos con PIN), buscador de Biblia, progreso
público/privado. Cada regla tiene su prueba en `supabase/pruebas/`.

## 5b. Agregado el 3/12 (después de b172)

- Mi rebaño: el código chico bajo el nombre con un ícono para copiar; el
  engranaje del nombre tiene copiar código y salir (o eliminar, si el
  pastor quedó solo). Salir explica que las semillas quedan en el rebaño
  (son su aporte) y las perlas se van con el jugador.
- Ficha de cualquier rebaño (tocándolo desde rankings y Liga de
  Sabiduría): semillas, título con ícono y semillas de cada miembro.
- Íconos de títulos de semillas y de la semilla: contenido
  (`assets/rebanos/titulos/`, `assets/iconos/semilla.png`), con respaldo
  mientras no estén.
- Nombre de jugador: un solo cambio (`profiles.nombre_cambios`); el nombre
  del rebaño no se cambia nunca; `rebano_eliminar` solo pastor y solo.
- Lecturas cortas: el servidor guarda versículos leídos
  (`biblia_versos_leidos`); «Leer y ganar» pide `lectura_sugerida` (~30 s
  sin leer, primero Evangelios), 1 Lámpara (tope 5/día). Al completar los
  versículos de un capítulo, queda leído. El pastor ve `rebano_lectura` y
  `rebano_pasaje_sugerido`.
- Lo básico del contenido viene dentro del APK (`scripts/fabrica.py`, con
  hashes): solo se baja lo bloqueado o lo que cambió.
- Fondos de carrera por capas: `contenido/capas/carrera/` (ver su LEEME),
  los arma `scripts/armar_fondos.py` en la tarea Contenido.
- Imágenes pendientes con sus prompts: ver el LEEME de cada carpeta.

## 6. Pendiente (en orden)

1. Que Ozz pruebe la compilación que sale de `main` ya juntado.
2. Pasar al molde nuevo: Desafíos, Amigos y la pantalla de «sin rebaño».
3. Más adelante: resto de la auditoría de seguridad; panel web (workflow
   con `GH_PAT_RELEASES` hacia `ovejita-actualizaciones`); compras reales
   en Play Store; moderación del logo de iglesia; iOS.
4. Tareas de Ozz: precios de la tienda, activar protección de contraseñas
   filtradas en Supabase, secretos SMTP; subir las imágenes pendientes.

## 7. Cómo verificar y compilar

- No hay Flutter local en el entorno de la IA: el control lo hace la CI.
  Formatear con `dart format lib test` dentro de `app/`.
- **Revisar** (CI, en cada push): `dart format`, `flutter analyze` (sin
  issues), `flutter test`, `supabase/pruebas/correr.sh`. Tiene que quedar
  en verde antes de compilar.
- Pruebas del servidor en local: Postgres 16 en `/tmp/pg`, puerto 5433:
  `PGHOST=/tmp/pg PGPORT=5433 PGUSER=postgres supabase/pruebas/correr.sh`.
- Compilar (solo con confirmación de Ozz):
  `gh workflow run android.yml --ref <rama>`. Sale como prerelease `bNNN`
  en `ovejita-actualizaciones`. Desde una rama que no es `main` no se
  publica a los jugadores.
- Commits: terminar con las líneas de atribución que pida la sesión.

## 8. Convenciones rápidas

- Un juego por carpeta en `app/lib/games/<juego>/`; una pantalla por
  carpeta en `app/lib/features/<pantalla>/`.
- Archivos de más de ~500 líneas se parten en `partes/` (part) y
  `widgets/`.
- Nunca `catch (_)` callado: `Errores.anotar(fallo, pila, 'lugar')`.
- Textos con `TextoUnaLinea` / `TamanoComun` (`core/ui/diseno.dart`).
- Config del servidor en `app_config` (claves: economia, semillas,
  desbloqueos, competencias, compartir, racha, envios, reloj, desafios,
  minigames, lamparas); textos del servidor en `mensajes_servidor`.
- Una migración que borra filas lo declara: `-- permite-borrar: tabla`.
- Progreso guardado por separado para niños y mayores (`save_slot`:
  jóvenes y adultos usan «adultos»). Cambiar la edad cambia qué progreso
  se ve; no se borra nada.
