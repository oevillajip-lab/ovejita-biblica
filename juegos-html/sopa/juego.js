'use strict';
// =====================================================================
// Sopa de letras bíblica — una grilla de letras arriba y la lista de
// palabras abajo, las dos SIEMPRE enteras en pantalla (nunca hay que
// deslizar para ver la lista). Se arrastra el dedo por las letras: mientras
// se arrastra se pinta el trazo, y al soltar, si la palabra está en la
// lista, queda marcada con su color y se tacha abajo.
// Las palabras salen del servidor (juegos.json → sopa) y son solo nombres
// propios y términos bíblicos: personajes, reyes, discípulos, ciudades,
// países, ángeles, libros y lugares, todos mezclados. En la lista se leen
// con tilde; en la grilla van sin tilde.
// La grilla y la cantidad de palabras crecen con el nivel y la edad: los más
// chiquitos juegan la misma sopa, con menos palabras y grilla más chica.
// Direcciones: al principio solo → y ↓; desde el nivel 3 también en
// diagonal, y desde el 6 al revés.
// Al final: palabras encontradas → estrellas (todas = {e3} y sube de nivel).
// Premio: 2 espigas por palabra y 1 talento si las encuentra todas.
// =====================================================================
(() => {
  const R = Ovi.R;
  const D = () => (R.datos && R.datos.sopa) || {};
  const ajustes = () => (Ovi.datos.ajustes || {}).sopa || {};
  const num = (v, si) => (Number.isFinite(Number(v)) ? Number(v) : si);
  // En un desafío el nivel lo pone el servidor, el mismo para los dos. Si
  // cada uno usara el suyo jugarían sopas distintas (una más grande y con
  // más palabras que la otra) y comparar las marcas no valdría nada.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio'
    ? Number(Ovi.desafio.nivel) || 1
    : Ovi.datos.nivel) | 0);
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));

  // Los más chiquitos (edad 0) juegan aparte: grilla de 6 para que las letras
  // salgan grandes, siempre 4 palabras y solo nombres cortos (hasta 6
  // letras), que son los fáciles de encontrar. Los demás arrancan en 8 y
  // crecen con la edad y el nivel.
  const chiquitos = () => edad() === 0;
  const lado = () => (chiquitos()
    ? Math.min(8, 6 + Math.floor((nivel() - 1) / 5))
    : Math.min(12, num(ajustes().grilla, 8) + Math.floor(edad() / 2) + Math.floor((nivel() - 1) / 3)));
  const cuantas = () => (chiquitos()
    ? 4
    : Math.min(num(ajustes().tope_palabras, 10), 5 + Math.floor((nivel() - 1) / 2)));
  // Para los chiquitos, nombres cortos aunque la grilla aguante más largos.
  const largoMax = () => (chiquitos() ? Math.min(6, lado()) : lado());
  // Buscar una palabra en una sopa lleva su rato: unos 25 segundos por
  // palabra, y 30 para los chiquitos, que recién leen.
  const segundos = () => Math.max(60, Math.min(300,
    num(ajustes().segundos, 30) + cuantas() * (chiquitos() ? 30 : 25) - nivel()));

  // Cómo termina la partida. OJO: el texto sale de las palabras encontradas,
  // NO de las estrellas. Con 1 de 7 no se llega a una estrella, pero decir
  // «no encontraste ninguna» cuando encontraste una es mentira.
  function resultado(h, total) {
    const todas = total > 0 && h >= total;
    const estrellas = todas ? 3 : (h * 2 >= total ? 2 : (h >= 1 ? 1 : 0));
    const titulo = todas ? '¡Encontraste todas!'
      : (h === 0 ? 'No encontraste ninguna' : 'Encontraste ' + h + ' de ' + total);
    return { estrellas, titulo, todas };
  }

  // Las ocho direcciones, siempre: a lo ancho, para abajo, en diagonal y al
  // revés (JESÚS puede estar escrito SUSEJ). Una sopa de verdad las tiene
  // todas desde el primer nivel; lo que cambia con la edad es el tamaño de
  // la grilla y cuántas palabras hay, no hacia dónde van.
  const DIRS = [[0, 1], [1, 0], [1, 1], [1, -1], [0, -1], [-1, 0], [-1, -1], [-1, 1]];

  const COLORES = [0xFFC93C, 0x6BCB4B, 0x4FC3F7, 0xFF8A65, 0xBA68C8, 0x4DB6AC, 0xF06292, 0x9CCC65, 0x7986CB, 0xFFB74D];
  const CREMA = 0xFFF6D8, TINTA = 0x2E2A28, CASILLA = 0xFFFFFF;

  // Sin tildes y en mayúsculas: así van las letras en la grilla.
  const pelar = (p) => p.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toUpperCase();

  // Todas las palabras del servidor, mezcladas y sin repetir.
  function bolsa() {
    const grupos = D().palabras || {};
    const vistas = new Set(), lista = [];
    for (const [nombre, g] of Object.entries(grupos)) {
      // Los nombres poco conocidos (Jedutún, Ahimaas) no van para los más
      // chiquitos: para ellos, solo los de siempre.
      if (chiquitos() && nombre === 'biblia_raras') continue;
      for (const p of g || []) {
        const letras = pelar(p);
        if (letras.length < 3 || vistas.has(letras)) continue;
        vistas.add(letras);
        lista.push({ texto: p, letras });
      }
    }
    return lista;
  }

  // Elige las palabras de la partida: entran en la grilla, no pasan del largo
  // permitido y no se repiten.
  function elegir(todas, n, cuantas, largo) {
    const tope = Math.min(n, largo || n);
    const caben = todas.filter((p) => p.letras.length <= tope);
    const sueltas = caben.slice();
    for (let i = sueltas.length - 1; i > 0; i--) {
      const j = Math.floor(Ovi.azar() * (i + 1));
      [sueltas[i], sueltas[j]] = [sueltas[j], sueltas[i]];
    }
    // Una palabra que es parte de otra se saltea: marcar «AMOS» dentro de
    // «AMOSX» no se entiende. Se comparan las letras, no el texto.
    const puestas = [];
    for (const p of sueltas) {
      if (puestas.length >= cuantas) break;
      if (puestas.some((q) => q.letras.includes(p.letras) || p.letras.includes(q.letras))) continue;
      puestas.push(p);
    }
    // Las largas primero: son las difíciles de ubicar.
    return puestas.sort((a, b) => b.letras.length - a.letras.length);
  }

  // Arma la grilla con las palabras adentro. Devuelve null si no entraron
  // (el que llama vuelve a probar con otras).
  function armar(palabras, n, dirs) {
    const g = Array.from({ length: n }, () => new Array(n).fill(''));
    const puestas = [];
    for (const p of palabras) {
      const L = p.letras.length;
      let listo = false;
      for (let intento = 0; intento < 240 && !listo; intento++) {
        const [dr, dc] = dirs[Math.floor(Ovi.azar() * dirs.length)];
        // De dónde puede arrancar para que entre entera.
        const r0 = dr > 0 ? 0 : (dr < 0 ? L - 1 : 0);
        const r1 = dr > 0 ? n - L : (dr < 0 ? n - 1 : n - 1);
        const c0 = dc > 0 ? 0 : (dc < 0 ? L - 1 : 0);
        const c1 = dc > 0 ? n - L : (dc < 0 ? n - 1 : n - 1);
        if (r1 < r0 || c1 < c0) continue;
        const r = r0 + Math.floor(Ovi.azar() * (r1 - r0 + 1));
        const c = c0 + Math.floor(Ovi.azar() * (c1 - c0 + 1));
        // Entra si cada casilla está vacía o ya tiene esa misma letra.
        const celdas = [];
        let entra = true;
        for (let i = 0; i < L; i++) {
          const rr = r + dr * i, cc = c + dc * i;
          const hay = g[rr][cc];
          if (hay && hay !== p.letras[i]) { entra = false; break; }
          celdas.push([rr, cc]);
        }
        if (!entra) continue;
        celdas.forEach(([rr, cc], i) => { g[rr][cc] = p.letras[i]; });
        puestas.push({ texto: p.texto, letras: p.letras, celdas, hallada: false });
        listo = true;
      }
      if (!listo) return null;
    }
    // El relleno usa solo las letras de las palabras: una K o una W sola
    // cantaría dónde NO hay nada.
    // Se reparten TODAS las letras de las palabras (sin sacar las repetidas):
    // así las comunes salen seguido y las raras poco, como en un texto de
    // verdad. Con las distintas nomás, una Q aparecía tanto como una A y la
    // grilla se notaba armada.
    const abc = palabras.map((p) => p.letras).join('');
    for (let r = 0; r < n; r++) {
      for (let c = 0; c < n; c++) {
        if (!g[r][c]) g[r][c] = abc[Math.floor(Ovi.azar() * abc.length)] || 'A';
      }
    }
    return { grilla: g, palabras: puestas };
  }

  // Arma una sopa completa, reintentando si alguna palabra no entró.
  function sopa(todas, n, cuantas, dirs, largo) {
    for (let vuelta = 0; vuelta < 30; vuelta++) {
      const elegidas = elegir(todas, n, cuantas, largo);
      if (!elegidas.length) return null;
      const hecha = armar(elegidas, n, dirs);
      if (hecha) return hecha;
    }
    return null;
  }

  function presentacion() {
    return {
      titulo: 'Sopa de letras',
      referencia: 'Salmo 119:105',
      historia: 'Tu palabra es una lámpara que alumbra mis pasos. En esta sopa están escondidos los nombres de la Biblia: personajes, reyes, discípulos, ciudades, países, ángeles y libros. ¡A buscarlos!',
      consejos: [
        ['toque', 'Arrastra el dedo por las letras, de la primera a la última.'],
        ['luz', 'Las palabras están en la lista de abajo: se tachan al encontrarlas.'],
        ['reloj', 'Encuentra todas antes de que se acabe el tiempo.'],
        ['estrella_si', 'Todas las palabras: {e3} y subes de nivel.'],
      ],
      dibujo: 'assets/juegos/objetos/tablas.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Sopa extends Phaser.Scene {
    constructor() { super('sopa'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      this.load.on('progress', (p) => Ovi.carga(p));
      this.load.on('loaderror', (f) => Ovi.enviar({ tipo: 'error', mensaje: 'no cargó ' + f.key }));
    }

    create() {
      Ovi.camara(this);
      escena = this;
      Ovi.horizontal(false);
      // Solo valen abierto suelto: adentro de la app los pone el servidor
      // (app_config.puntaje.sopa), que es el que recalcula y pone el tope.
      Ovi.pesos({ palabra: 30 });
      this.jugando = false;
      this.cosas = [];
      this.input.on('pointerdown', (p) => this.agarrar(p));
      this.input.on('pointermove', (p) => this.mover(p));
      this.input.on('pointerup', () => this.soltar());
      this.input.on('pointerupoutside', () => this.soltar());
      this.scale.on('resize', () => { if (this.jugando) this.dibujar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    empezar() {
      this.n = lado();
      const hecha = sopa(bolsa(), this.n, cuantas(), DIRS, largoMax());
      if (!hecha) { Ovi.aviso('No se pudo armar la sopa', 2); return; }
      this.grilla = hecha.grilla;
      this.palabras = hecha.palabras;
      this.palabras.forEach((p, i) => { p.color = COLORES[i % COLORES.length]; });
      this.halladas = 0;
      this.resta = segundos();
      this.fin = false;
      this.inicio = Date.now();
      this.trazo = null;
      this.dibujar();
      this.jugando = true;
    }

    // ---- Dibujo ----
    // Arriba la grilla (cuadrada) y abajo la lista, las dos enteras: la
    // grilla nunca pasa del 64 % del alto libre, y lo que sobra es de la
    // lista, con la letra achicada hasta que la palabra más larga entre.
    medidas() {
      const W = Ovi.ancho(), H = Ovi.alto(), m = 10, top = 56;
      const libre = H - top - m * 2;
      const col = (W - m * 3) / 2;
      const filas = Math.ceil(this.palabras.length / 2);
      // Primero la lista, que necesita lo justo: la letra se calcula para que
      // la palabra más larga entre en su columna, con un máximo para que con
      // pocas palabras no queden letras gigantes.
      const largo = Math.max(...this.palabras.map((p) => p.texto.length));
      const tam = Math.max(10, Math.min(24, Math.floor((col - 12) / (largo * 0.56))));
      const renglon = Math.round(tam * 1.95);
      const altoLista = filas * renglon;
      // La grilla se lleva todo lo que sobra, sin pasar del ancho.
      const ladoPx = Math.max(60, Math.min(W - m * 2, libre - altoLista - m));
      const celda = ladoPx / this.n;
      // Todo junto y centrado: sin huecos raros arriba ni abajo.
      const y0 = top + Math.max(m, (libre - ladoPx - m - altoLista) / 2);
      return { W, H, m, top, ladoPx, celda, x0: (W - ladoPx) / 2, y0,
        listaY: y0 + ladoPx + m, filas, renglon, col, tam };
    }

    dibujar() {
      for (const c of this.cosas) c.destroy();
      this.cosas = [];
      const add = (o) => { this.cosas.push(o); return o; };
      const M = this.medidas();
      this.M = M;

      const fondo = add(this.add.graphics().setDepth(0));
      fondo.fillStyle(CREMA, 1);
      fondo.fillRect(0, 0, M.W, M.H);

      // Casillas.
      const casillas = add(this.add.graphics().setDepth(1));
      casillas.fillStyle(CASILLA, 1);
      casillas.lineStyle(2, TINTA, 0.18);
      const r = Math.min(8, M.celda * 0.22);
      for (let f = 0; f < this.n; f++) {
        for (let c = 0; c < this.n; c++) {
          const x = M.x0 + c * M.celda + 1, y = M.y0 + f * M.celda + 1;
          casillas.fillRoundedRect(x, y, M.celda - 2, M.celda - 2, r);
          casillas.strokeRoundedRect(x, y, M.celda - 2, M.celda - 2, r);
        }
      }

      // Marcas de las palabras ya encontradas y del trazo que se arrastra.
      const marcas = add(this.add.graphics().setDepth(2));
      for (const p of this.palabras) if (p.hallada) this.capsula(marcas, p.celdas, p.color, 0.5);
      if (this.trazo) this.capsula(marcas, this.trazo, TINTA, 0.22);

      // Letras.
      const tamLetra = Math.round(M.celda * 0.56);
      for (let f = 0; f < this.n; f++) {
        for (let c = 0; c < this.n; c++) {
          add(this.add.text(M.x0 + (c + 0.5) * M.celda, M.y0 + (f + 0.5) * M.celda, this.grilla[f][c],
            Ovi.letra({ fontSize: tamLetra + 'px', color: '#2E2A28', fontStyle: 'bold' }))
            .setOrigin(0.5).setDepth(3));
        }
      }

      // Lista de palabras, en dos columnas, siempre entera.
      const tam = M.tam;
      this.palabras.forEach((p, i) => {
        const col = i % 2, fila = Math.floor(i / 2);
        const x = M.m + col * (M.col + M.m), y = M.listaY + (fila + 0.5) * M.renglon;
        const t = add(this.add.text(x, y, p.texto,
          Ovi.letra({ fontSize: tam + 'px', color: p.hallada ? '#8A8580' : '#2E2A28', fontStyle: 'bold' }))
          .setOrigin(0, 0.5).setDepth(3));
        // Si una palabra no entra en su columna, se achica solo esa.
        if (t.width > M.col - 8) t.setFontSize(Math.max(9, Math.floor(tam * (M.col - 8) / t.width)));
        if (p.hallada) {
          const tacha = add(this.add.graphics().setDepth(4));
          tacha.lineStyle(Math.max(2, tam * 0.12), p.color, 1);
          tacha.lineBetween(x - 2, y, x + t.width + 2, y);
        }
      });

      this.tablero();
    }

    // La marca de una palabra: una barra redondeada de la primera a la
    // última letra (una sola casilla queda como un círculo).
    capsula(g, celdas, color, alfa) {
      const M = this.M || this.medidas();
      const centro = ([f, c]) => [M.x0 + (c + 0.5) * M.celda, M.y0 + (f + 0.5) * M.celda];
      const [ax, ay] = centro(celdas[0]), [bx, by] = centro(celdas[celdas.length - 1]);
      const gruesa = M.celda * 0.78;
      g.lineStyle(gruesa, color, alfa);
      g.beginPath();
      g.moveTo(ax, ay);
      g.lineTo(bx, by);
      g.strokePath();
      g.fillStyle(color, alfa);
      g.fillCircle(ax, ay, gruesa / 2);
      g.fillCircle(bx, by, gruesa / 2);
    }

    // ---- Arrastrar ----
    celdaDe(p) {
      const M = this.M;
      if (!M) return null;
      const c = Math.floor((p.worldX - M.x0) / M.celda), f = Math.floor((p.worldY - M.y0) / M.celda);
      return (f >= 0 && f < this.n && c >= 0 && c < this.n) ? [f, c] : null;
    }

    agarrar(p) {
      if (!this.jugando || this.fin) return;
      const cel = this.celdaDe(p);
      if (!cel) return;
      this.desde = cel;
      this.trazo = [cel];
      Ovi.sonar('toque');
      this.dibujar();
    }

    mover(p) {
      if (!this.jugando || this.fin || !this.desde) return;
      const linea = this.lineaHacia(p.worldX, p.worldY);
      if (!linea) return;
      const fin = linea[linea.length - 1], antes = this.trazo && this.trazo[this.trazo.length - 1];
      if (antes && this.trazo.length === linea.length && antes[0] === fin[0] && antes[1] === fin[1]) return;
      this.trazo = linea;
      this.dibujar();
    }

    // De la casilla donde empezó el dedo hasta donde está ahora. Se toma la
    // de las ocho direcciones que MÁS SE PARECE al gesto y se cuenta cuántas
    // casillas avanzó en ella. Así marca deslizando en cualquier ángulo y
    // para cualquier lado, sin pedir que el dedo pase justo por el centro de
    // cada casilla (antes, si te desviabas un poco, no marcaba nada y había
    // que volver a intentarlo del otro lado).
    lineaHacia(x, y) {
      const M = this.M;
      if (!M) return null;
      const [f0, c0] = this.desde;
      const dx = (x - (M.x0 + (c0 + 0.5) * M.celda)) / M.celda;
      const dy = (y - (M.y0 + (f0 + 0.5) * M.celda)) / M.celda;
      if (Math.hypot(dx, dy) < 0.5) return [[f0, c0]];
      let mejor = DIRS[0], parecido = -Infinity;
      for (const [df, dc] of DIRS) {
        const p = (dx * dc + dy * df) / Math.hypot(df, dc);
        if (p > parecido) { parecido = p; mejor = [df, dc]; }
      }
      const [df, dc] = mejor;
      let pasos = Math.round((dx * dc + dy * df) / (df * df + dc * dc));
      // Sin salirse de la grilla.
      while (pasos > 0 && (f0 + df * pasos < 0 || f0 + df * pasos >= this.n ||
                           c0 + dc * pasos < 0 || c0 + dc * pasos >= this.n)) pasos--;
      const celdas = [];
      for (let i = 0; i <= Math.max(0, pasos); i++) celdas.push([f0 + df * i, c0 + dc * i]);
      return celdas;
    }

    soltar() {
      if (!this.jugando || this.fin || !this.desde) return;
      const trazo = this.trazo;
      this.desde = null;
      this.trazo = null;
      if (!trazo || trazo.length < 2) { this.dibujar(); return; }
      const letras = trazo.map(([f, c]) => this.grilla[f][c]).join('');
      const alReves = [...letras].reverse().join('');
      const p = this.palabras.find((q) => !q.hallada && (q.letras === letras || q.letras === alReves));
      if (!p) {
        Ovi.sonar('tuf');
        this.dibujar();
        return;
      }
      // Se guarda el trazo del jugador: la marca sigue por donde pasó.
      p.celdas = trazo;
      p.hallada = true;
      this.halladas++;
      Ovi.sonar('premio');
      Ovi.vibrar('suave');
      Ovi.sumar('palabra');
      this.dibujar();
      if (this.halladas >= this.palabras.length) {
        Ovi.aviso('¡Encontraste todas!', 1.2);
        this.time.delayedCall(900, () => this.terminar());
      }
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      this.resta -= Math.min(0.05, dms / 1000);
      this.tablero();
      if (this.resta <= 0) this.terminar();
    }

    tablero() {
      Ovi.tablero(
        Ovi.dato('puntos', this.halladas + ' / ' + this.palabras.length) +
        '<span>Nivel ' + nivel() + '</span>' +
        Ovi.dato('reloj', Math.max(0, Math.ceil(this.resta))));
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      this.jugando = false;
      const h = this.halladas, total = this.palabras.length;
      const { estrellas, titulo: texto, todas } = resultado(h, total);
      Ovi.sonar(todas ? 'perfecto' : (estrellas >= 1 ? 'ganar' : 'perder'));
      Ovi.aviso(texto, 1.4);
      this.time.delayedCall(1400, () => {
        Ovi.fin({
          gano: estrellas >= 1,
          estrellas,
          nivel: todas ? nivel() + 1 : nivel(),
          espigas: h * 2,
          talentos: todas ? 1 : 0,
          titulo: texto,
          datos: { palabras: h, de: total },
          // El servidor compara así: palabras x 1000 + 999 - extra. Si extra
          // va en 0, dos jugadores con las mismas palabras dan el MISMO
          // número y empatan aunque uno haya tardado la mitad. Mandando los
          // segundos como extra, el que tardó menos resta menos y gana.
          marca: { ms: Date.now() - this.inicio, puntos: h,
            extra: Math.min(999, Math.round((Date.now() - this.inicio) / 1000)),
            completo: todas, datos: { palabras: h } },
          consejo: 'Mira también en diagonal y al revés.',
        });
      });
    }
  }

  // La sopa está quieta: solo se redibuja al tocarla. Así que se dibuja a la
  // resolución de verdad de la pantalla (hasta 3×) y las letras salen
  // nítidas, sin costarle nada al teléfono.
  Ovi.nitidez(3);
  Ovi.phaser({ backgroundColor: '#FFF6D8', scene: [Sopa] });
  // Para probar desde afuera (y para las pruebas de la grilla).
  window.oviPrueba = { escena: () => escena, sopa, armar, elegir, bolsa, pelar, resultado };
})();
