# Accesorios, estantes y tesoros (todo sin compilar)

Todo lo del armario se carga por servidor: imágenes en `contenido/accesorios/`,
datos en `contenido/accesorios.json` y secciones en
`contenido/recursos/assets/accesorios/secciones.json`. Al subirlo, la tarea
Contenido lo publica y el juego lo ve sin compilar.

## Secciones (pestañas del armario)

`secciones.json` define cada pestaña, en orden. Modos:

| modo | qué hace | ejemplos |
|---|---|---|
| `reemplaza` | cambia una pieza del cuerpo (`pieza`) por la imagen del accesorio, agrandada `caja` = [izq, arriba, der, abajo] | túnicas (pieza `cuerpo-lana`); gorros grandes (pieza `lana-cabeza`) |
| `encima` | se dibuja sobre el personaje, enganchado a un hueso con `@acc:<id>` en `piezas/armado.json` | gorros, gafas, bufandas, alas, bolsos |
| `mano` | encima del brazo, con `agarre` y `balanceo` (0 rígido, 1 cuelga y se mece) | cayado, banderas |
| `suelo` | al lado de la ovejita, en el piso (`escena`: lado, ancho, abajo) | canastas, cántaros, macetas |
| `estante` | un íconito redondo al lado de la ovejita (nunca el mueble grande); al tocarlo se ven sus tesoros en tarjetas (`escena`: boton, boton_min, boton_max, x, lado, alto) | estantes y vitrinas |
| `tesoro` | no se viste: va en un lugar del estante | lámparas, honda, olivo, relojito |

`espalda` dice qué se ve cuando la ovejita gira: `propia` (su imagen
`--espalda`), `espejo` (la de frente espejada) u `oculto` (gafas).

**Sección nueva** (por ejemplo, guantes): agregarla en `secciones.json`, crear
la carpeta `contenido/accesorios/guantes/` y, si es `encima`, poner
`@acc:guantes` en el hueso que corresponda de `armado.json`.

## Un accesorio

Carpeta = cómo se gana:

- `<sección>/` libre para todos.
- `<sección>/bloqueados/zona-N/` se gana al completar la zona N.
- `<sección>/bloqueados/` se gana al terminar el mapa.
- `<sección>/tienda/` (o `especiales/`, `eventos/`) no se gana por zonas: se
  compra (con `precio`) o se regala en eventos.

Imágenes (el id es el nombre del archivo):

- `<id>.png` puesto de frente. En una túnica, el cuerpo vestido: ancho como la
  lana, desde debajo de la cabeza hasta arriba de las patitas, abajo corte de
  tela recto. El juego lo estira a la caja de la sección, así siempre calza.
- `<id>--sola.png` la prenda suelta para el armario, la tienda, el álbum y el
  estante (sin el molde de la ovejita). Si no está, se usa la puesta.
- `<id>--espalda.png` de espaldas (sin nudos ni detalles del frente).
- `<id>--<pieza>.png` reemplaza otra pieza (por ejemplo `--brazo-izq`,
  `--brazo-der` para las mangas de un camperón) y `<id>--espalda-<pieza>.png`
  su versión de espaldas.

Recortar siempre con `scripts/recorte.py` (borde limpio, sin halo blanco).

Datos en `contenido/accesorios.json` (una línea por accesorio; la tarea los
agrega solos al subir una imagen nueva):

```json
{"id": "tunica-jose", "nombre": "Túnica de José", "texto": "La túnica de muchos colores… (Génesis 37:3).", "x": 458, "y": 861, "w": 607}
{"id": "estante-02", "nombre": "Repisa del techito", "texto": "…", "precio": 150, "lugares": {"columnas": 3, "filas": 1, "x0": 0.09, "y0": 0.40, "x1": 0.91, "y1": 0.83}}
{"id": "cayado", "nombre": "Cayado de pastor", "texto": "…", "x": 860, "y": 760, "w": 180, "agarre": [0.5, 0.3], "balanceo": 0}
```

- `texto`: explicación con referencia bíblica (se ve al tocarlo).
- `precio`: talentos en la tienda (sin precio, no se vende).
- `nivel`: nivel desde el que se puede comprar (sin nivel, desde el principio). Precios y niveles de los estantes: ver docs/economia.md.
- `lugares` (estantes): grilla de huecos dentro de la caja `x0,y0,x1,y1`
  (0 a 1 sobre la imagen).
- `agarre`, `balanceo` (mano), `caja` (reemplaza), `orden`, `activo: false`.

Borrar la imagen borra el accesorio de todo (catálogo, inventarios, lo puesto).

## Estante y tesoros

Los tesoros ganados van a los cajones (pestaña Cajones del armario). Para que
los demás los vean, se ponen en un estante. Ningún estante viene regalado: se
compran en la tienda (carpeta `estante/tienda/`, con `precio` y `nivel`). Si
todavía no tiene ninguno, Cajones y Estantes le sugieren conseguir uno.

Se pueden tener varios: cada estante es una hoja de la ventana (del más
barato al más caro) y al lado de la ovejita se ve un solo íconito, el del más
caro. La ventana no dibuja el mueble: muestra los lugares como tarjetas (las
columnas salen de `lugares`) y abajo invita a conseguir otro estante (lleva a
la tienda). La primera vez sale la ayuda `estante` de guias.json.

Lo puesto se guarda en los accesorios del jugador: `tesoro:<estante>:<n>`
para cada tesoro y `estante` = el del ícono. El servidor valida que tenga el
tesoro y el estante, que el lugar exista y que no se repita. La clave vieja
`tesoro:<n>` se sigue aceptando y la app la pasa a la nueva al guardar.

## Girar (vista de espaldas)

Cuando estén las piezas de espaldas de un personaje, se agrega en su
`armado.json` un bloque `"espalda"` con `carpeta`, `layers`, `esqueleto` y
`dibujo` (igual que los de frente). Desde ese momento la ovejita se da vuelta
al deslizarla de costado, y cada accesorio muestra su espalda según su sección.
