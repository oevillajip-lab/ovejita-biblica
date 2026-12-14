'use strict';
// =====================================================================
// Bloques del templo (Nehemías 2–6) — Tetris, juego Phaser sobre la base
// Ovi. Igual que el de la app: 7 formas sacadas de una «bolsa» (todas antes
// de repetir), fila completa se borra y suma, se ve la que sigue, empieza
// lento y cada tantas filas va más rápido. La partida sigue hasta que las
// piedras llegan arriba; la meta de filas del nivel da las estrellas y sube
// el nivel. Tocar el tablero gira, arrastrar mueve, deslizar hacia abajo
// suelta; también ◀ ▶, A (girar) y B (soltar). Tablero y velocidades:
// juegos.json → bloques (R.datos.bloques), una lista por edad.
// =====================================================================
(() => {
  const R = Ovi.R;
  const M = 'assets/juegos/mundo/';
  const CONF = (R.datos && R.datos.bloques) || {};
  Ovi.pesos({ pieza: 10, fila: 100, doble: 100, triple: 300, tetris: 800 });

  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  // Desafío: el nivel del servidor y las mismas piedras para los dos.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio' ? Number(Ovi.desafio.nivel) || 1 : Ovi.datos.nivel) | 0);
  // Un número por edad de juegos.json → bloques (o el de fábrica).
  const ajuste = (k, d) => {
    const v = CONF[k];
    if (Array.isArray(v) && v.length) { const x = v[Math.min(edad(), v.length - 1)]; if (typeof x === 'number') return x; }
    return typeof v === 'number' ? v : d;
  };
  const dificultad = (n) => [0.7, 0.85, 1.0, 1.12][edad()] * (1 + Math.min(n - 1, 24) * 0.045);
  const meta = () => Math.min(30, 4 + nivel() + edad() * 2);

  // Piedra de cada forma: dibujo y tinte (como en la app).
  const LOOKS = [
    ['lab-pared', null], ['plat-piedra', null], ['lab-jeroglifico', null], ['lab-pared', '#B0BEC5'],
    ['lab-piso2', null], ['lab-pared', '#FFCC80'], ['plat-piedra', '#D7CCC8'],
  ];
  const FORMAS = [
    [[0, 0], [1, 0], [2, 0], [3, 0]],
    [[0, 0], [1, 0], [0, 1], [1, 1]],
    [[0, 0], [1, 0], [2, 0], [1, 1]],
    [[0, 0], [0, 1], [1, 1], [2, 1]],
    [[2, 0], [0, 1], [1, 1], [2, 1]],
    [[1, 0], [2, 0], [0, 1], [1, 1]],
    [[0, 0], [1, 0], [1, 1], [2, 1]],
  ];

  function presentacion() {
    return {
      titulo: 'El muro de Nehemías',
      referencia: 'Nehemías 2:17-18; 6:15',
      historia: 'Los muros de Jerusalén estaban caídos. Nehemías oró y animó a todos: «¡Levantémonos y edifiquemos!». Trabajando juntos, terminaron el muro en 52 días. ¡Acomoda las piedras!',
      consejos: [
        ['flechas', 'Arrastra el dedo o usa {izq} {der} para mover la piedra.'],
        ['A', 'Toca el muro o A para girarla.'],
        ['B', 'Desliza hacia abajo o toca B para soltarla.'],
        [M + 'lab-pared.png', 'Completa filas para levantar el muro: meta ' + meta() + ' filas.'],
        ['estrella', '{e3} ' + meta() + ' filas · {e2} ' + Math.ceil(meta() * 0.6) + ' · {e1} ' + Math.ceil(meta() * 0.25) + '.'],
      ],
      fondo: M + 'fondo-muro.jpg',
      dibujo: M + 'lab-jeroglifico.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Bloques extends Phaser.Scene {
    constructor() { super('bloques'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      this.load.on('progress', (p) => Ovi.carga(p));
      this.load.on('loaderror', (f) => Ovi.enviar({ tipo: 'error', mensaje: 'no cargó ' + f.key }));
    }

    create() {
      Ovi.camara(this);
      escena = this;
      Ovi.horizontal(false);
      this.jugando = false;
      this.texturasPiedras();
      this.fondo = this.add.image(0, 0, M + 'fondo-muro.jpg').setDepth(0);
      this.marco = this.add.graphics().setDepth(1);
      this.capa = this.add.container(0, 0).setDepth(2);
      this.flashG = this.add.graphics().setDepth(4);
      this.sigue = this.add.container(0, 0).setDepth(5);
      this.medidas();
      this.scale.on('resize', () => { this.medidas(); if (this.jugando) this.pintar(); });
      this.armarToques();
      Ovi.controles({
        izq: (si) => { if (si) this.mover(-1); },
        der: (si) => { if (si) this.mover(1); },
        a: (si) => { if (si) this.girar(); },
        b: (si) => { if (si) this.soltar(); },
        aTexto: 'girar', bTexto: 'soltar',
      });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    // Las piedras con tinte, hechas una vez (en Canvas no hay tinte en vivo).
    texturasPiedras() {
      LOOKS.forEach(([img, tinte], i) => {
        const src = this.textures.get(M + img + '.png').getSourceImage();
        const t = this.textures.createCanvas('piedra-' + i, src.width, src.height), c = t.getContext();
        c.drawImage(src, 0, 0);
        if (tinte) {
          c.globalCompositeOperation = 'multiply';
          c.fillStyle = tinte; c.fillRect(0, 0, src.width, src.height);
          c.globalCompositeOperation = 'destination-in';
          c.drawImage(src, 0, 0);
        }
        t.refresh();
      });
    }

    medidas() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      const src = this.textures.get(M + 'fondo-muro.jpg').getSourceImage();
      const k = Math.max(W / src.width, H / src.height);
      this.fondo.setPosition(W / 2, H / 2).setDisplaySize(src.width * k, src.height * k);
      this.cols = Math.max(5, Math.min(14, Math.round(ajuste('columnas', [7, 8, 10, 10][edad()]))));
      this.filas = Math.max(10, Math.min(26, Math.round(ajuste('filas', [13, 16, 20, 20][edad()]))));
      // Arriba el tablero de datos, abajo los botones.
      const arriba = 56, abajo = Math.min(175, H * 0.2);
      this.celda = Math.floor(Math.min((W - 16) / this.cols, (H - arriba - abajo - 10) / this.filas));
      this.bx = Math.round((W - this.celda * this.cols) / 2);
      this.by = Math.round(arriba + (H - arriba - abajo - this.celda * this.filas) / 2);
      const g = this.marco; g.clear();
      g.fillStyle(0xFFF3E0, 0.33);
      g.fillRoundedRect(this.bx - 3, this.by - 3, this.celda * this.cols + 6, this.celda * this.filas + 6, 8);
      g.lineStyle(3, 0x5D4037, 1);
      g.strokeRoundedRect(this.bx - 3, this.by - 3, this.celda * this.cols + 6, this.celda * this.filas + 6, 8);
    }

    // Toques en el tablero: tocar gira, arrastrar mueve, deslizar hacia abajo suelta.
    armarToques() {
      let ini = null, acc = 0;
      this.input.on('pointerdown', (p) => { ini = { x: p.worldX, y: p.worldY, t: this.time.now, movio: false }; acc = 0; });
      this.input.on('pointermove', (p) => {
        if (!ini || !p.isDown) return;
        const dx = p.worldX - (ini.ux ?? ini.x);
        acc = dx;
        const paso = this.celda * 0.8;
        while (acc > paso) { this.mover(1); ini.ux = (ini.ux ?? ini.x) + paso; acc -= paso; ini.movio = true; }
        while (acc < -paso) { this.mover(-1); ini.ux = (ini.ux ?? ini.x) - paso; acc += paso; ini.movio = true; }
      });
      this.input.on('pointerup', (p) => {
        if (!ini) return;
        const dy = p.worldY - ini.y, dt = Math.max(1, this.time.now - ini.t);
        if (dy > this.celda * 2 && dy / dt > 0.6) this.soltar();
        else if (!ini.movio && Math.abs(dy) < this.celda * 0.6) this.girar();
        ini = null;
      });
    }

    // ---- Partida --------------------------------------------------------
    empezar() {
      this.medidas();
      this.grilla = Array.from({ length: this.filas }, () => Array(this.cols).fill(-1));
      this.lineas = 0; this.piezas = 0; this.reloj = 0; this.acc = 0; this.flash = 0; this.fin = false;
      this.metaHecha = false;
      this.segundos = Ovi.modo() === 'desafio' ? (Number(Ovi.desafio.max_seg) || 900) : ajuste('minutos_max', 20) * 60;
      this.bolsa = [];
      this.siguiente = this.deLaBolsa();
      this.jugando = true;
      this.nueva();
      this.pintar();
    }

    deLaBolsa() {
      if (!this.bolsa.length) {
        const n = edad() === 0 ? 5 : FORMAS.length;
        this.bolsa = Array.from({ length: n }, (_, i) => i);
        for (let i = n - 1; i > 0; i--) {
          const j = Math.floor(Ovi.azar() * (i + 1));
          [this.bolsa[i], this.bolsa[j]] = [this.bolsa[j], this.bolsa[i]];
        }
      }
      return this.bolsa.pop();
    }

    // Velocidad: empieza lenta y cada tantas filas borradas va más rápido.
    get paso() {
      const vel = 1 + Math.floor(this.lineas / Math.max(1, Math.min(50, Math.round(ajuste('filas_por_velocidad', 8)))));
      const inicial = ajuste('caida_inicial', [1.0, 0.9, 0.8, 0.75][edad()]) / Math.sqrt(dificultad(nivel()));
      const acelera = Math.max(0.5, Math.min(1, ajuste('aceleracion', 0.86)));
      return Math.max(ajuste('caida_minima', 0.08), inicial * Math.pow(acelera, vel - 1));
    }

    nueva() {
      this.color = this.siguiente;
      this.siguiente = this.deLaBolsa();
      this.pieza = FORMAS[this.color].map((c) => c.slice());
      this.px = Math.floor((this.cols - 2) / 2);
      this.py = 0;
      this.pintarSigue();
      if (!this.entra(this.pieza, this.px, this.py)) this.terminar();
    }

    entra(p, x, y) {
      for (const [cx, cy] of p) {
        const gx = x + cx, gy = y + cy;
        if (gx < 0 || gx >= this.cols || gy >= this.filas) return false;
        if (gy >= 0 && this.grilla[gy][gx] >= 0) return false;
      }
      return true;
    }

    mover(dx) {
      if (!this.jugando || this.fin) return;
      if (this.entra(this.pieza, this.px + dx, this.py)) { this.px += dx; this.pintar(); }
    }

    girar() {
      if (!this.jugando || this.fin || this.color === 1) return;
      const rot = this.pieza.map(([x, y]) => [-y, x]);
      const mx = Math.min(...rot.map((c) => c[0])), my = Math.min(...rot.map((c) => c[1]));
      const norm = rot.map(([x, y]) => [x - mx, y - my]);
      for (const k of [0, -1, 1, -2, 2]) {
        if (this.entra(norm, this.px + k, this.py)) { this.pieza = norm; this.px += k; this.pintar(); return; }
      }
    }

    soltar() {
      if (!this.jugando || this.fin) return;
      while (this.entra(this.pieza, this.px, this.py + 1)) this.py++;
      this.bajar();
      this.pintar();
    }

    bajar() {
      if (this.entra(this.pieza, this.px, this.py + 1)) { this.py++; return; }
      for (const [cx, cy] of this.pieza) if (this.py + cy >= 0) this.grilla[this.py + cy][this.px + cx] = this.color;
      this.piezas++;
      Ovi.sumar('pieza');
      // La pieza se apoya: «tuf» y un toque suave.
      Ovi.sonar('tuf'); Ovi.vibrar('suave');
      let borradas = 0;
      for (let r = this.filas - 1; r >= 0; r--) {
        if (this.grilla[r].every((c) => c >= 0)) {
          this.grilla.splice(r, 1);
          this.grilla.unshift(Array(this.cols).fill(-1));
          borradas++; r++;
        }
      }
      if (borradas) {
        this.flash = 0.32;
        Ovi.sonar('romper');
        Ovi.sumar('fila', borradas);
        // Varias de una vez valen más (como en el Tetris).
        if (borradas >= 2) Ovi.sumar(borradas === 2 ? 'doble' : (borradas === 3 ? 'triple' : 'tetris'));
      }
      const antes = this.lineas;
      this.lineas += borradas;
      if (antes < meta() && this.lineas >= meta()) {
        // Meta cumplida: se festeja y se sigue jugando por puntos.
        Ovi.sonar('nivel');
        Ovi.aviso('¡Meta cumplida! Sigue sumando puntos', 1.6);
      }
      this.nueva();
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.05, dms / 1000);
      this.reloj += dt; this.acc += dt;
      this.flash = Math.max(0, this.flash - dt);
      if (this.reloj >= this.segundos) { this.terminar(); return; }
      if (this.acc >= this.paso) { this.acc = 0; this.bajar(); this.pintar(); }
      else if (this.flash > 0) this.pintar();
      this.tabT = (this.tabT || 0) - dt;
      if (this.tabT <= 0) { this.tabT = 0.25; this.tablero(); }
    }

    // ---- Dibujo ------------------------------------------------------------
    piedra(i, x, y, alfa = 1) {
      const im = this.add.image(this.bx + x * this.celda, this.by + y * this.celda, 'piedra-' + (i % LOOKS.length)).setOrigin(0, 0);
      im.setDisplaySize(this.celda, this.celda).setAlpha(alfa);
      this.capa.add(im);
    }

    pintar() {
      this.capa.removeAll(true);
      for (let y = 0; y < this.filas; y++) for (let x = 0; x < this.cols; x++) if (this.grilla[y][x] >= 0) this.piedra(this.grilla[y][x], x, y);
      if (!this.fin) {
        // Sombra de dónde cae la pieza.
        let sombra = this.py;
        while (this.entra(this.pieza, this.px, sombra + 1)) sombra++;
        for (const [cx, cy] of this.pieza) if (sombra + cy >= 0) this.piedra(this.color, this.px + cx, sombra + cy, 0.25);
        for (const [cx, cy] of this.pieza) if (this.py + cy >= 0) this.piedra(this.color, this.px + cx, this.py + cy);
      }
      const f = this.flashG; f.clear();
      if (this.flash > 0) { f.fillStyle(0xffffff, this.flash * 1.5); f.fillRect(this.bx, this.by, this.celda * this.cols, this.celda * this.filas); }
    }

    // La que sigue, chiquita, arriba a la derecha.
    pintarSigue() {
      const s = this.sigue; s.removeAll(true);
      const lado = 13, forma = FORMAS[this.siguiente];
      const an = Math.max(...forma.map((c) => c[0])) + 1, al = Math.max(...forma.map((c) => c[1])) + 1;
      const x0 = this.W - 92, y0 = 6;
      const g = this.add.graphics();
      g.fillStyle(0xFFFBF0, 0.93); g.fillRoundedRect(x0, y0, 84, 48, 14);
      g.lineStyle(2, 0x5D4037, 1); g.strokeRoundedRect(x0, y0, 84, 48, 14);
      s.add(g);
      s.add(this.add.text(x0 + 42, y0 + 9, 'Sigue', Ovi.letra({ fontFamily: 'Fredoka, system-ui', fontSize: '11px', fontStyle: '900', color: '#3E2723' })).setOrigin(0.5));
      for (const [x, y] of forma) {
        s.add(this.add.image(x0 + 42 - an * lado / 2 + x * lado, y0 + 18 + (28 - al * lado) / 2 + y * lado, 'piedra-' + this.siguiente).setOrigin(0, 0).setDisplaySize(lado, lado));
      }
    }

    tablero() {
      const m = meta(), h = Math.min(this.lineas, m);
      Ovi.tablero(Ovi.dato(M + 'lab-pared.png', h + ' / ' + m) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      const ms = Math.round(this.reloj * 1000);
      this.pintar();
      const r = this.lineas / meta();
      const estrellas = r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.25 ? 1 : 0));
      const gano = r >= 1;
      Ovi.sonar(gano ? 'ganar' : 'perder');
      const faltan = Math.max(0, meta() - this.lineas), f = faltan === 1 ? ' fila' : ' filas';
      const texto = Ovi.textoFin(estrellas, [
        '¡Se llenó el muro! Te faltaron ' + faltan + f,
        'Te faltaron ' + faltan + f + ', ¡a seguir!',
        '¡Bien! Te faltaron ' + faltan + f,
        '¡El muro está más alto!',
      ]);
      Ovi.aviso(texto, 2.4);
      this.time.delayedCall(1400, () => {
        this.jugando = false;
        const m = meta();
        Ovi.fin({ gano, estrellas, espigas: this.lineas, talentos: gano ? 1 : 0, titulo: texto, datos: { piezas: this.piezas },
          // Desafío: gana el que aguanta más; desempatan filas y piezas.
          marca: { ms, extra: this.lineas, completo: true, datos: { piezas: this.piezas } },
          consejo: '¡Completa más filas!' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#C8A27A', scene: [Bloques] });
  window.oviPrueba = { escena: () => escena };
})();
