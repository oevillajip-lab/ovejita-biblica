# Convenciones

## Nombres de carpetas y archivos

- Carpetas y archivos en **minúsculas con guion bajo** en código Dart (`pesca_milagrosa/`, `game_module.dart`), como pide Flutter.
- Recursos gráficos en **minúsculas con guiones**: `icono-pasos.svg`, `ovejita-feliz.png`.
- Personajes: una carpeta por personaje con su nombre: `characters/ovejita/`, `characters/jesus/`, `characters/pedro/`, `characters/noe/`.
- Historias: una carpeta por historia con su libro y número de orden: `stories/genesis-01-creacion/`, `stories/genesis-07-noe/`.
- Minijuegos: una carpeta por juego con su id: `games/memoria/`, `games/pesca_milagrosa/`.

## Qué va en cada carpeta de personaje

```
characters/ovejita/
├── character.json      Ficha: nombre, estados de ánimo, rasgos (pestañas, cejas, mejillas)
├── ovejita.riv         Animación (Rive)
├── referencia/         Hoja de referencia: frente, perfil, colores, expresiones
└── README.md           Notas del personaje
```

## Qué va en cada carpeta de minijuego

```
games/memoria/
├── memoria_module.dart   Registro del juego (cumple GameModule)
├── memoria_screen.dart   Pantalla del juego
├── models/               Datos propios del juego
├── widgets/              Piezas visuales propias del juego
└── README.md             Qué historias usa y cómo se juega
```

Un minijuego **no importa archivos de otro minijuego**. Lo compartido va en `core/`.

## Commits

Mensajes cortos en español, empezando por el tipo de cambio:

- `juego: agrega minijuego de pesca milagrosa`
- `personaje: agrega ficha de Noé`
- `pantalla: mapa del modo historia`
- `servidor: tabla de progreso del pasaporte`
- `estilo: ajusta color dorado`
- `docs: actualiza guía de seguridad`
- `arreglo: corrige el puntaje del duelo`

## Ramas

- `main`: siempre estable.
- Una rama por tarea: `juego/pesca-milagrosa`, `pantalla/mapa`, `arreglo/puntaje-duelo`. Se une a `main` con un pull request.
