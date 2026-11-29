# Cómo agregar, apagar o quitar un minijuego

## Agregar

1. Crear la carpeta `app/lib/games/<id>/` (por ejemplo `games/pesca_milagrosa/`).
2. Crear `<id>_module.dart` con una clase que cumpla `GameModule` (ver `games/memoria/memoria_module.dart` como ejemplo).
3. Crear la pantalla `<id>_screen.dart` y un `README.md` con las historias que usa.
4. Registrar el juego en `app/lib/core/modules/game_registry.dart` (una línea).
5. En Supabase, agregar la fila en la tabla `games` con el mismo `id`, `enabled = true`, las edades y el orden. Conviene hacerlo con una migración nueva en `supabase/migrations/`.

## Apagar por un tiempo (sin publicar otra versión)

En el panel de Supabase → tabla `games` → poner `enabled = false` en la fila del juego. La próxima vez que la app cargue la configuración, el juego desaparece del menú.

## Volver a encender

Poner `enabled = true` en la misma fila.

## Quitar del todo

1. Borrar la carpeta `app/lib/games/<id>/`.
2. Borrar su línea en `game_registry.dart`.
3. Borrar o desactivar su fila en la tabla `games`.

## Ejemplo completo: la trivia

`games/trivia/` muestra un juego que habla con el servidor:

- `trivia_repository.dart` llama a `get_trivia_round` (preguntas sin respuesta) y `answer_trivia` (corrige y devuelve los Pasos y el saldo).
- `trivia_screen.dart` toma el cliente y el saldo con `AppScope.of(context)`.
- Ajustes desde la tabla `games` (columna `config`): `round_size` y `seconds`.
- Para sumar preguntas: insertar filas en `trivia_questions` (texto, 4 opciones, índice correcto, explicación, cita y rangos de edad). No hace falta publicar otra versión.
