# Fuentes de los juegos HTML

Lo que se publica está en `contenido/recursos/assets/juegos_web/<id>/index.html`
(ver `docs/juegos-web.md`). Acá están las fuentes para armarlo:

- `base/`: la base Ovi para juegos Phaser (`plantilla.html`, `ovi.js`): carga,
  presentación, botones, tablero, sonidos y conexión con la app.
- `pesca/`, `arca/`: juegos Phaser (`juego.js` y la lista de dibujos y sonidos).
  `python3 armar.py arca` arma un HTML suelto para probar en el teléfono;
  `python3 armar.py arca --carpeta arca_noe` arma el `index.html` para publicar.
  Phaser (MIT) va una sola vez en `juegos_web/_comun/phaser.min.js`.
- `aventura/`: La gran aventura (canvas, sin Phaser), mismo motor que la de la
  app. `armar_recursos.py` + `armar.py` (suelto) o `armar_carpeta.py` (publicar
  en `juegos_web/viajera/`). Los datos de los mundos salen de `juegos.json`
  (`aventura`) al armarlo: si se cambian, se vuelve a armar y publicar.
