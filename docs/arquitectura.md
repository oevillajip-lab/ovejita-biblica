# Arquitectura

La app está pensada para que **casi todo se pueda cambiar sin tocar el código**: el personaje principal, el nombre de la moneda y qué minijuegos aparecen se controlan desde Supabase.

## Piezas

```
 Teléfono (app Flutter)                 Servidor (Supabase)
 ┌─────────────────────────┐            ┌──────────────────────────────┐
 │ Pantallas (features/)   │  lee  ───▶ │ app_config  (personaje,      │
 │ Minijuegos (games/)     │            │              moneda, flags)   │
 │ Registro de juegos      │  lee  ───▶ │ games       (activo, edades)  │
 │ Tema (colores, fuentes) │            │ characters  (personajes)      │
 │                         │  r/w  ───▶ │ profiles, mascots (del user)  │
 │ Solo clave PÚBLICA      │  llama ──▶ │ Funciones: dar Pasos, validar │
 └─────────────────────────┘            │ respuestas (con clave secreta)│
                                        └──────────────────────────────┘
```

## Carpetas de la app (`app/lib/`)

| Carpeta | Qué contiene |
| --- | --- |
| `core/config/` | Lectura de variables públicas (`env.dart`) y configuración remota (`remote_config.dart`) |
| `core/theme/` | Colores, tipografías y tema. Única fuente de estilo en código |
| `core/modules/` | El contrato que cumple todo minijuego (`game_module.dart`) y el registro (`game_registry.dart`) |
| `core/characters/` | Definición de personaje (`character_definition.dart`), para cambiar la ovejita por otro animal |
| `core/economy/` | Nombres de Pasos, Espigas, Talentos y niveles (desde `app_config.economy`) |
| `core/profile/` | Rangos de edad y perfil del jugador |
| `features/` | Una carpeta por pantalla o sección: `home/`, `story_map/`, `passport/`, `duel/`, `trivia/`, `onboarding/` |
| `games/` | Una carpeta por minijuego, independiente: `memoria/`, `rompecabezas/`, `pesca_milagrosa/`... |

## Cómo funciona lo modular

### Minijuegos

1. Cada minijuego vive en `app/lib/games/<id>/` y cumple la interfaz `GameModule` (id, nombre, rangos de edad, pantalla).
2. Se registra en una sola línea en `core/modules/game_registry.dart`.
3. En Supabase, la tabla `games` tiene una fila por juego con `enabled` (activo o no), las edades y el orden.
4. La app muestra un juego **solo si** está registrado en el código **y** activo en el servidor. Para apagar un juego esta semana: poner `enabled = false` en Supabase. Para quitarlo del todo: borrar su carpeta y su línea en el registro.

### Personaje principal

- La tabla `app_config` tiene la clave `main_character` con el id del personaje (hoy `ovejita`).
- Cada personaje tiene su carpeta en `app/assets/characters/<id>/` con `character.json` (nombre, archivo de animación, estados de ánimo, rasgos).
- Para cambiar la ovejita por un perro: crear `app/assets/characters/perrito/`, agregarlo a la tabla `characters` y cambiar `main_character` a `perrito`.

### Moneda

- La clave `economy` en `app_config` guarda los nombres de Pasos (experiencia), Espigas (comida), Talentos (monedas) y de cada nivel. Se cambian sin publicar otra versión.
- Cambiar el nombre de la moneda es editar ese valor en Supabase.

### Valores por defecto

Si no hay internet, la app usa valores por defecto definidos en `remote_config.dart` (ovejita, Pasos, juegos básicos), para que siempre funcione.

## Servidor (`supabase/`)

| Carpeta | Qué contiene |
| --- | --- |
| `migrations/` | Cambios de la base de datos en orden de fecha. Nunca se edita una migración ya aplicada; se crea una nueva |
| `functions/` | Funciones del servidor (Edge Functions). Aquí van las operaciones sensibles: dar Pasos, validar respuestas de duelos, enviar notificaciones |
| `seed.sql` | Datos iniciales para un proyecto nuevo |
