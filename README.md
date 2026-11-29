# Ovi: aventura bíblica

Juego móvil para Android e iOS (en el teléfono se ve como **OVI: AB**, versión 1.0.0) donde cuidas a tu propia ovejita mientras recorres la Biblia: un modo historia con mapa desde Génesis, minijuegos educativos para niños, trivias y duelos por turnos para jóvenes y adultos.

El documento de diseño completo vive en Claude Docs. En `docs/` hay un resumen técnico de las decisiones que afectan al código.

## Tecnología

| Parte | Herramienta |
| --- | --- |
| App (Android e iOS) | Flutter |
| Animación de personajes | Rive (o Spine) |
| Cuentas, datos y configuración remota | Supabase |
| Notificaciones push | Firebase Cloud Messaging |
| Código | GitHub (este repositorio) |

## Estructura de carpetas

```
ovejita-biblica/
├── app/                      App Flutter
│   ├── assets/
│   │   ├── characters/       Un subcarpeta por personaje (ovejita/, jesus/, noe/...)
│   │   ├── icons/            Íconos de la interfaz, uno por archivo
│   │   ├── fonts/            Roboto (general) y Fredoka (perfil niños)
│   │   └── stories/          Ilustraciones y audios de cada historia
│   └── lib/
│       ├── core/             Configuración, tema, módulos, servicios compartidos
│       ├── features/         Pantallas: inicio, mapa, pasaporte, perfil...
│       └── games/            Un subcarpeta por minijuego, independiente del resto
├── design/                   Guía visual: colores, tipografías, tokens
├── docs/                     Arquitectura, estilo, seguridad y convenciones
└── supabase/
    ├── migrations/           Cambios de base de datos, en orden
    ├── functions/            Funciones del servidor (validar respuestas, dar Pasos)
    └── seed.sql              Datos iniciales (juegos, personaje, moneda)
```

## Qué funciona hoy

- Portada animada: el logo entra con un salto, "aventura bíblica" se escribe letra por letra con chispas, y aparecen JUGAR y Ajustes (la conexión arranca detrás, sin pantalla negra).
- Cuenta con correo o Google, elección de edad, ovejita u ovejito, nombre y PIN de adulto.
- Inicio con el personaje, Pasos reales del servidor, "Mis logros" y menú de minijuegos.
- **Trivia bíblica** (7-11, jóvenes y adultos): globo de diálogo, barra de progreso, reloj de 20 s solo para jóvenes y adultos, 4 respuestas de colores (lista blanca y dorada para mayores). El servidor elige las preguntas según la edad, corrige y da 10 Pasos por acierto (máximo 200 por día).
- **Economía**: *Pasos* = experiencia (solo suben y marcan el nivel: Corderito, Oyente, Caminante, Peregrino, Explorador, Sembrador, Pescador, Mensajero, Sabio, Pastor; después Pastor ★). *Espigas* = comida de la ovejita (se ganan en misiones y al acertar, hasta 10 por día con la trivia). *Talentos* = monedas que se gastan (mapa, tienda). Los nombres vienen de `app_config.economy`.
- **Panza**: la ovejita va teniendo hambre con el tiempo (+4 por hora); cada Espiga la llena un tercio.
- **Misiones diarias**: 3 por día (cambian a medianoche de Paraguay), con premios de Pasos, Espigas y Talentos.
- **Aventura (mapa)**: mapa general estilo atlas, mapa ampliado de Canaán y 11 zonas (63 paradas). Viaje en orden, con candados. Cada parada: una frase de la historia, un juego según la edad y premios del servidor (`complete_stop`).
  - Niños: elegir (por ejemplo, macho y hembra para el arca), atrapar lo que cae y carrera con saltos.
  - Jóvenes y adultos: trivia de la zona, unir con flecha y ordenar los hechos.
  - Contenido en `tool/contenido_paradas.py` → `app/assets/mapa/mapa.json`; dibujos en `app/assets/juegos/`.
- **Armario**: ovejita u ovejito y 29 accesorios (cabeza, ojos, cuello, ropa, espalda, mano) en `app/assets/accesorios/accesorios.json`.
- **Preguntas sin repetir**: el servidor da primero las que el jugador no vio (`trivia_seen`).
- **Ruleta bíblica** (estilo Preguntados): 5 categorías, 3 vidas. Se juega solo; "Buscar rival" llega con los duelos.
- **Biblia**: Versión Biblia Libre (VBL), en español actual, sin conexión. Licencia CC BY-SA 4.0 (ver `app/assets/biblia/vbl/LICENCIA.md`).
- **Perfil**: el ícono del jugador es la cabecita de su ovejita sobre un color que elige; se cambian nombre, nombre de la ovejita y color.
- **Ajustes**: notificaciones, sonidos, música y vibración (se guardan en el teléfono) y la versión.
- **Mis logros**: camino de estrellas y medallas según respuestas correctas, mejor racha y Pasos ganados.

## Ícono y pantalla de carga

Todo sale del logo (`app/assets/branding/logo.png`): el ícono usa la ovejita con OVI y el libro sobre blanco, y la pantalla de carga y la portada muestran el logo completo. Las imágenes están en `app/assets/branding/`. Después de cambiarlas:

```
cd app
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## Reglas del proyecto

1. **Todo modular.** Cada minijuego vive en su propia carpeta dentro de `app/lib/games/`. Cada personaje en su carpeta dentro de `app/assets/characters/`.
2. **Todo configurable desde el servidor.** El personaje principal, el nombre de la moneda y qué juegos aparecen se controlan desde las tablas `app_config` y `games` de Supabase, sin publicar otra versión de la app.
3. **Seguridad primero.** Ninguna clave secreta va dentro de la app ni dentro de este repositorio. Ver [docs/seguridad.md](docs/seguridad.md).
4. **Estilo consistente.** Fondo claro, íconos minimalistas con línea dorada fina, Roboto para adultos y Fredoka para niños. Ver [docs/guia-de-estilo.md](docs/guia-de-estilo.md).
5. **Nada en un solo archivo.** Un archivo por pantalla, por modelo y por servicio.

## Cómo correr la app

Requisitos: Flutter (canal stable).

```bash
cd app
flutter pub get
flutter run
```

La app ya apunta al proyecto de Supabase `ovejita-biblica`. Para usar otro proyecto (por ejemplo, uno de pruebas):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://OTRO-PROYECTO.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

La clave publicable está pensada para ir en la app; la protección real la dan las reglas de seguridad (RLS) de la base de datos. Para activar el acceso con Google, ver [docs/configurar-acceso.md](docs/configurar-acceso.md).

## Documentación

- [Arquitectura](docs/arquitectura.md)
- [Guía de estilo](docs/guia-de-estilo.md)
- [Seguridad](docs/seguridad.md)
- [Convenciones de carpetas, nombres y commits](docs/convenciones.md)
- [Cómo agregar un minijuego](docs/como-agregar-un-juego.md)
- [Cómo agregar o cambiar un personaje](docs/como-agregar-un-personaje.md)
- [Configurar el acceso con correo y Google](docs/configurar-acceso.md)
- [Compilar y probar (APK de Android, iOS)](docs/compilar-y-probar.md)
- [Ficha para el ilustrador: ovejita y ovejito](docs/ficha-ilustrador-ovejita.md)
- [Personaje animado: piezas, expresiones y cómo agregar más](docs/personaje-animado.md)

## Versiones y actualizaciones

- **Pruebas:** cada cambio en `app/` compila un APK con la versión siguiente a
  la publicada (publicada 1.0.0 → pruebas 1.0.1) y lo sube como *prueba* a
  [ovejita-actualizaciones](https://github.com/oevillajip-lab/ovejita-actualizaciones/releases).
- **Publicar:** Actions → **Publicar versión** → Run workflow (número de
  compilación, novedades, obligatoria). Guarda la versión en el servidor
  (`app_config.app_release`) y el juego muestra el cartel "Nueva versión";
  descarga, verifica la huella sha256 e instala encima.
- **Firma:** la arma la compilación con `tool/firma_android.py` desde la frase
  del secreto `ANDROID_SIGNING_SEED` (misma frase = misma firma). Otros secretos:
  `GH_PAT_RELEASES` (subir al repositorio de descargas) y `SUPABASE_DB_URL`.
