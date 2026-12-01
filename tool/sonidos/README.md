# Sonidos propios del juego

`generar.py` compone los sonidos de arpa, lira, tambor de marco y cuerno
(ganar, perder, subir de nivel, fanfarria, patitas y salto), el «puig» de
las espigas y las voces de Goliat («¡OH!» y «¡Grrwaah!», con formantes de
voz grave), y el «¡wow!» y el brillo al ganar una perla. Necesita Python
con numpy y scipy:

```
python3 tool/sonidos/generar.py carpeta-de-salida
```

Escribe WAV; para el juego se pasan a OGG (por ejemplo con
`ffmpeg -i ganar.wav -c:a libvorbis -q:a 5 ganar-arpa.ogg`) y se suben a
`contenido/recursos/assets/sonidos/`. Qué archivo suena en cada momento se
elige en `sonidos.json`, sin compilar.
