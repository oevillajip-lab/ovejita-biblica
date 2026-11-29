# Personaje animado (ovejita y ovejito)

El personaje se arma por capas con imágenes PNG y se anima en la app, sin herramientas externas.

## Dónde está cada cosa

| Qué | Dónde |
| --- | --- |
| Cuerpo (compartido) | `app/assets/characters/ovejita/piezas/` + `armado.json` (posición y orden) |
| Cara de la ovejita | `app/assets/characters/ovejita/cara/` |
| Cara del ovejito | `app/assets/characters/ovejito/cara/` |
| Bocas y símbolos (compartidos) | `app/assets/characters/comun/bocas/`, `comun/simbolos/` |
| Posición de ojos, boca, cejas y símbolo | sección `rig` de cada `character.json` |
| Expresiones de cada estado de ánimo | `app/lib/features/mascot/puppet/mood_look.dart` |
| Animación | `app/lib/features/mascot/puppet/sheep_puppet.dart` |

## Estados de ánimo

Tranquila, feliz, celebrando, triste, con hambre, comiendo, pensando, durmiendo, sorprendida, ¡uy! (respuesta incorrecta), saludando y jugando.

Movimientos: respira, parpadea cada pocos segundos, mueve las orejas, salta, levanta los brazos, saluda, mastica y mueve la boca al hablar. Los símbolos (corazón, Zzz, ?, !, gota, brillos, notas) flotan sobre la cabeza.

## Agregar una expresión o pieza nueva

1. Guardar el PNG con fondo transparente en la carpeta que corresponda (por ejemplo, `ovejita/cara/ojos-guino.png`).
2. Ejecutar `python3 tool/manifiesto_piezas.py`.
3. Usarla en `mood_look.dart`.

Las pruebas (`app/test/puppet_test.dart`) avisan si una expresión usa una pieza que no existe.
