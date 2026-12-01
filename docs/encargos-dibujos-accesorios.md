# Encargos de dibujos: accesorios nuevos

Adjuntar SIEMPRE `referencias/accesorios/estilo-de-referencia.jpg` (los dos
personajes y el logo) y, como ejemplo de hoja, `referencias/accesorios/hoja-gafas-v1.jpg`.
Un pedido por mensaje: una hoja de 6 accesorios de un mismo lugar.

Para que no se vean cortados sobre la ovejita: cada accesorio se dibuja
**solo, entero y de frente**, sin la ovejita ni partes de su cuerpo, sin nada
que lo tape. El juego lo pone encima del personaje en su lugar.

## Texto base (reemplazar [LUGAR] y [LISTA])

```
Usando EXACTAMENTE el mismo estilo de la imagen adjunta (cartoon tierno, contorno marrón oscuro grueso y parejo, colores planos con sombreado suave), dibuja una HOJA DE 6 ACCESORIOS para ponerle a la ovejita del juego, todos para [LUGAR]. Cada accesorio solo, ENTERO y visto de FRENTE (simétrico), sin la ovejita ni partes del cuerpo, sin nada que lo tape ni lo corte, como en la segunda imagen adjunta. Distribución: 3 filas de 2, cada accesorio centrado en su cuadro imaginario, todos de tamaño parecido, con mucho espacio blanco entre uno y otro; nada se toca ni se superpone. Fondo blanco puro y liso, sin sombras en el piso, sin textos ni números. Imagen cuadrada, alta resolución.
Accesorios: [LISTA]
```

## Hojas

1. **Ojos** · LUGAR = `los ojos (anteojos que se apoyan sobre los ojos, con patillas cortas)`
   LISTA = `1) anteojos redondos dorados de sabio; 2) anteojos de sol con forma de nube; 3) antifaz de tela azul de fiesta; 4) monóculo dorado con cadenita; 5) anteojos con forma de estrella de Belén amarillos; 6) anteojos de cristal celeste con brillos`

2. **Cabeza** · LUGAR = `la cabeza (gorros y coronas que se apoyan arriba, entre las orejas)`
   LISTA = `1) corona de laurel verde; 2) turbante de tela rojo con joya; 3) corona de oro sencilla de rey David; 4) gorro de pastor de lana tejida; 5) aureola dorada brillante de ángel; 6) casco de soldado romano con penacho rojo`

3. **Cuello** · LUGAR = `el cuello (se ven de frente, como un collar o una bufanda vistos de frente)`
   LISTA = `1) collar con campanita de oveja; 2) pañuelo de tela atado; 3) collar de perlas; 4) collar con una pequeña estrella dorada; 5) bufanda de lana a rayas; 6) collar de flores de colores`

4. **Cuerpo** · LUGAR = `el cuerpo (ropa que cubre el pecho y la panza, vista de frente, con forma de chaleco o túnica corta, sin mangas)`
   LISTA = `1) túnica corta de colores como la de José; 2) chaleco de pastor de piel; 3) pechera dorada con 12 piedras de colores; 4) túnica blanca con cinturón de cuerda; 5) cota de soldado de cuero; 6) chaleco de pescador con bolsillos`

5. **Espalda** · LUGAR = `la espalda (se asoman por detrás del cuerpo, vistos de frente)`
   LISTA = `1) alitas de ángel blancas; 2) capa roja de rey con borde de piel; 3) arco iris pequeño de Noé; 4) odre de agua de cuero colgado; 5) bolso de viaje de tela; 6) escudo redondo de madera con una estrella`

6. **Mano** · LUGAR = `la mano (objetos chicos que se sostienen, en vertical, enteros)`
   LISTA = `1) pergamino enrollado con cinta; 2) lámpara de aceite encendida; 3) paloma blanca con rama de olivo; 4) pan y pez en una canastita; 5) honda de David con piedra; 6) cayado de pastor pequeño`

Cuando estén las hojas: recortar cada accesorio en `contenido/accesorios/<lugar>/`
(no hace falta compilar) y correr `python3 tool/limpiar_bordes.py` sobre la carpeta.
