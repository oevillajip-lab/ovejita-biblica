# Cómo agregar o cambiar un personaje

## Agregar un personaje (por ejemplo, Noé)

1. Crear la carpeta `app/assets/characters/noe/`.
2. Agregar `character.json` copiando el de `ovejita/` y cambiando los valores.
3. Agregar la animación (`noe.riv`) y la hoja de referencia en `referencia/`.
4. En Supabase, agregar la fila en la tabla `characters` con `id = 'noe'`.

## Cambiar el personaje principal (por ejemplo, ovejita por perrito)

1. Crear `app/assets/characters/perrito/` con su `character.json` y su animación. Tiene que tener los mismos estados de ánimo que la ovejita (quieto, feliz, triste, comiendo, durmiendo, etc.) para que el juego funcione igual.
2. Agregarlo a la tabla `characters`.
3. En la tabla `app_config`, cambiar el valor de `main_character` a `"perrito"`.

Los accesorios funcionan con cualquier personaje que tenga los mismos espacios (cabeza, ojos, cuello, cuerpo, patas, mano).

## Bordes limpios (sin línea blanca)

Las piezas recortadas sobre fondo blanco suelen quedar con una línea blanca fina en el borde, que se nota sobre fondos oscuros (de noche). Después de agregar o cambiar piezas, correr:

```
python3 tool/limpiar_bordes.py app/assets/characters
```

El script quita el blanco del borde y lo convierte en transparencia, sin perder el borde suave. Se puede correr varias veces sin problema.
