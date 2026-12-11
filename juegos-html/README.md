# Fuentes de los juegos HTML

Lo que se publica está en `contenido/recursos/assets/juegos_web/<id>/index.html`
(ver `docs/juegos-web.md`). Acá están las fuentes para armarlo:

- `base/`: la base Ovi para juegos Phaser (`plantilla.html`, `ovi.js`): carga,
  presentación, tablero, sonidos, conexión con la app y `Ovi.phaser()` (Canvas
  nítido a la resolución del teléfono: WebGL rechaza los dibujos `file://`).
- `base/cruceta.js`: el control estilo NES (cruz + botones B y A, cartoon) que
  usan todos los juegos: `Cruceta.armar({ izq, der, arriba, abajo, a, b,
  aTexto, bTexto })`, cada uno `fn(apretado)`; un botón sin función no se ve.
  En la base Phaser se usa con `Ovi.controles(...)`.
- `pesca/`, `arca/`: juegos Phaser (`juego.js` y la lista de dibujos y sonidos).
  `python3 armar.py arca` arma un HTML suelto para probar en el teléfono;
  `python3 armar.py arca --carpeta arca_noe` arma el `index.html` para publicar.
  Phaser (MIT) va una sola vez en `juegos_web/_comun/phaser.min.js`.
- `aventura/`: La gran aventura (canvas, sin Phaser), mismo motor que la de la
  app. `armar_recursos.py` + `armar.py` (suelto) o `armar_carpeta.py` (publicar
  en `juegos_web/viajera/`). Los datos de los mundos salen de `juegos.json`
  (`aventura`) al armarlo: si se cambian, se vuelve a armar y publicar.
