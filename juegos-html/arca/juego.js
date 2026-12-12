'use strict';
// =====================================================================
// El arca de Noé (Génesis 6-7) — juego de parejas sobre la base Ovi.
// Abajo, una cuadrícula con los animales: de cada especie hay una pareja
// (macho y hembra). Deslizando, se cambia un animal con el de al lado; si
// la pareja queda junta, sube al arca con estrellitas. Caen los de arriba,
// entran parejas nuevas y el arca de arriba se va construyendo.
// =====================================================================
(() => {
  const R = Ovi.R;
  const A = (k) => 'assets/' + k;
  const ANI = (n) => A('juegos/animales/' + n + '.png');
  // Parejas: macho y hembra con dibujo propio; las demás, el mismo dibujo.
  const ESPECIES = [
    ['leon', 'leona'], ['carnero', 'oveja'], ['conejo', 'coneja'], ['toro', 'vaca'], ['gallo', 'gallina'],
    ['elefante', 'elefanta'], ['caballo', 'yegua'], ['ciervo', 'cierva'], ['camello', 'camella'],
    ['jirafa', 'jirafa-hembra'], ['oso', 'osa'], ['pavo-real', 'pava-real'],
    ['tortuga'], ['burro'], ['paloma'], ['zorro'], ['ardilla'], ['cuervo'], ['mariposa'], ['abeja'], ['codorniz'], ['gorrion'],
  ];
  Ovi.horizontal(false);
  Ovi.pesos({ pareja: 10, combo: 5, movimiento: 5 });

  // Cómo es cada nivel: más especies, cuadrícula más grande, menos margen.
  function nivelDatos(n) {
    // Siempre una cantidad par de casillas (cada especie es una pareja).
    const tam = [[4, 4], [4, 5], [4, 6], [5, 6], [6, 6], [6, 7]][Math.min(5, Math.floor((n - 1) / 2))];
    const [cols, filas] = tam;
    const especies = Math.min(ESPECIES.length, (cols * filas) / 2 + Math.min(6, Math.floor(n / 2)));
    const parejas = Math.min(60, 6 + 3 * n);
    const movimientos = Math.max(parejas, Math.ceil(parejas * (1.9 - Math.min(0.7, n * 0.05))) + 3);
    // Movimientos que tienen que sobrar al terminar para ★★★ y ★★.
    const sobra3 = Math.floor(movimientos * 0.3) + 1, sobra2 = Math.floor(movimientos * 0.12) + 1;
    return { cols, filas, especies, parejas, movimientos, sobra3, sobra2 };
  }
  const nivel = () => Math.max(1, Ovi.datos.nivel | 0);

  function presentacion() {
    const d = nivelDatos(nivel());
    return {
      titulo: 'El arca de Noé',
      referencia: 'Génesis 6-7',
      historia: 'Dios le pidió a Noé que construyera un arca y subiera a los animales «de dos en dos, macho y hembra». ¡Junta ' + d.parejas + ' parejas y ayuda a terminar el arca antes de la lluvia!',
      consejos: [
        ['toque', 'Desliza un animal para cambiarlo con el de al lado.'],
        ['pareja', 'Cuando la pareja queda junta, sube al arca.'],
        ['estrella', 'Si al caer se juntan otras parejas, ¡es un combo!'],
        ['toque', 'Tienes ' + d.movimientos + ' movimientos.'],
        ['estrella', '★★★ si te sobran ' + d.sobra3 + ' movimientos · ★★ si sobran ' + d.sobra2 + ' · ★ justos. ¡Usa pocos!'],
      ],
      dibujo: A('juegos/arca/etapas/arca-7.png'),
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Arca extends Phaser.Scene {
    constructor() { super('arca'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      this.load.on('progress', (p) => Ovi.carga(p));
      this.load.on('loaderror', (f) => Ovi.enviar({ tipo: 'error', mensaje: 'no cargó ' + f.key }));
    }

    create() {
      Ovi.camara(this);
      escena = this;
      this.etapas = this.prepararEtapas();
      this.textura('estrellita', (c, s) => {
        c.fillStyle = '#FFE066'; c.strokeStyle = '#E8A317'; c.lineWidth = 2; c.beginPath();
        for (let i = 0; i < 10; i++) { const r = i % 2 ? s * 0.22 : s * 0.48, a = -Math.PI / 2 + i * Math.PI / 5; c.lineTo(s / 2 + Math.cos(a) * r, s / 2 + Math.sin(a) * r); }
        c.closePath(); c.fill(); c.stroke();
      }, 32);
      this.textura('gota', (c, s) => { c.fillStyle = 'rgba(160,210,255,0.9)'; c.beginPath(); c.ellipse(s / 2, s / 2, s * 0.12, s * 0.45, 0, 0, Math.PI * 2); c.fill(); }, 16);
      this.jugando = false;
      this.armarEscenario();
      this.scale.on('resize', () => { this.armarEscenario(); if (this.tablero) this.ubicarTodo(false); });
      this.input.on('pointerdown', (p) => this.tocar(p));
      this.input.on('pointermove', (p) => this.arrastrar(p));
      this.input.on('pointerup', () => { this.agarrado = null; });
      Ovi.controles({});
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    textura(clave, dibujar, s) {
      const t = this.textures.createCanvas(clave, s, s);
      dibujar(t.getContext(), s);
      t.refresh();
    }

    // Las etapas del arca: si están los dibujos por etapa (arca-1 … arca-8)
    // se usan esos; si no, se arma con las piezas que hay.
    prepararEtapas() {
      const propias = [];
      for (let i = 1; i <= 12; i++) { const k = A('juegos/arca/etapas/arca-' + i + '.png'); if (this.textures.exists(k)) propias.push(k); }
      if (propias.length >= 2) return propias.map((k) => [{ k, x: 0.5, y: 1, w: 1.1 }]);
      // Provisorias con las piezas (posiciones relativas al arca completa).
      const casco = { k: A('juegos/arca/casco.png'), x: 0.5, y: 1, w: 0.98 };
      const casa = { k: A('juegos/arca/casa.png'), x: 0.5, y: 0.62, w: 0.6 };
      const techo = { k: A('juegos/arca/techo.png'), x: 0.5, y: 0.36, w: 0.66 };
      return [[casco], [casa, casco], [techo, casa, casco], [{ k: A('juegos/arca/completa.png'), x: 0.5, y: 1, w: 1 }]];
    }

    armarEscenario() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.arribaH = Math.max(150, H * 0.3); // zona del arca
      if (this.fijo) this.fijo.destroy(true);
      const f = this.add.container(0, 0).setDepth(0);
      this.fijo = f;
      const noche = !!Ovi.datos.noche;
      const cielo = this.add.graphics();
      Ovi.degrade(cielo, 0, 0, W, H, noche ? 0x1B2A55 : 0x52B2E4, noche ? 0x3C4F86 : 0xCDEEFF);
      f.add(cielo);
      const loma = this.add.graphics();
      loma.fillStyle(noche ? 0x2E4A3A : 0x7CC95A, 1);
      loma.beginPath(); loma.moveTo(0, this.arribaH);
      const borde = (x) => this.arribaH - 18 - 10 * Math.sin(x * 0.02);
      for (let x = 0; x < W; x += 16) loma.lineTo(x, borde(x));
      loma.lineTo(W, borde(W)); loma.lineTo(W, H); loma.lineTo(0, H); loma.closePath(); loma.fillPath();
      f.add(loma);
      // Tablero de madera clara para la cuadrícula.
      this.marco = this.add.graphics().setDepth(1);
      this.arcaCapa = this.arcaCapa || this.add.container(0, 0).setDepth(2);
      this.pintarArca(this.etapa || 0, false);
    }

    pintarArca(i, animar) {
      this.etapa = i;
      const c = this.arcaCapa; c.removeAll(true);
      const ancho = Math.min(this.W * 0.62, this.arribaH * 1.35);
      const base = this.arribaH - 10, cx = this.W / 2;
      for (const pz of this.etapas[Math.min(i, this.etapas.length - 1)]) {
        if (!this.textures.exists(pz.k)) continue;
        const src = this.textures.get(pz.k).getSourceImage();
        const w = ancho * pz.w, h = w * src.height / src.width;
        const alto = ancho * 0.64; // alto del arca completa en esta medida
        c.add(this.add.image(cx + (pz.x - 0.5) * ancho, base - alto * (1 - pz.y), pz.k).setOrigin(0.5, 1).setDisplaySize(w, h));
      }
      if (animar) {
        c.setScale(1.08); this.tweens.add({ targets: c, scale: 1, duration: 300, ease: 'Back.Out' });
        c.x = 0; c.y = 0;
        this.chispas(cx, base - ancho * 0.3, 14);
      }
    }

    empezar() {
      const n = nivel();
      this.d = nivelDatos(n);
      this.parejas = 0; this.movs = this.d.movimientos; this.combo = 0; this.ocupado = false;
      this.espigas = 0;
      this.pintarArca(0, false);
      // Especies de este nivel (las primeras salen en la cuadrícula).
      this.pool = Phaser.Utils.Array.Shuffle(ESPECIES.slice(0, this.d.especies).map((e, i) => i));
      if (this.tablero) for (const fila of this.tablero) for (const t of fila) if (t) t.s.destroy();
      this.llenarInicial();
      this.jugando = true;
      this.pintarTablero();
      Ovi.aviso('¡Junta ' + this.d.parejas + ' parejas!', 2);
    }

    // Una ficha: especie e (índice), sexo 0/1 (o -1 si es el mismo dibujo).
    ficha(e, sexo) {
      const nombre = ESPECIES[e][sexo === 1 && ESPECIES[e].length > 1 ? 1 : 0];
      const s = this.add.container(0, 0).setDepth(5);
      const fondo = this.add.graphics();
      const img = this.add.image(0, 0, ANI(nombre));
      s.add([fondo, img]);
      if (ESPECIES[e].length > 1) {
        const marca = this.add.text(0, 0, sexo === 1 ? '♀' : '♂', Ovi.letra({ fontFamily: 'system-ui', fontSize: '14px', fontStyle: '900', color: sexo === 1 ? '#E85A9A' : '#2F7FD1', stroke: '#fff', strokeThickness: 4 })).setOrigin(0.5);
        s.add(marca);
      }
      return { e, sexo: ESPECIES[e].length > 1 ? sexo : -1, s, fondo, img };
    }

    medida() {
      const { cols, filas } = this.d;
      const libreH = this.H - this.arribaH - 24;
      const celda = Math.floor(Math.min((this.W - 24) / cols, libreH / filas));
      const x0 = (this.W - celda * cols) / 2, y0 = this.arribaH + 12 + (libreH - celda * filas) / 2;
      return { celda, x0, y0 };
    }
    posicion(c, f) { const m = this.medida(); return [m.x0 + m.celda * (c + 0.5), m.y0 + m.celda * (f + 0.5)]; }

    dibujarFicha(t) {
      const m = this.medida(), s = m.celda * 0.92;
      t.fondo.clear();
      t.fondo.fillStyle(0xFFFBF0, 1).fillRoundedRect(-s / 2, -s / 2, s, s, s * 0.18);
      t.fondo.lineStyle(2.5, t.sexo === 1 ? 0xF4A6C8 : t.sexo === 0 ? 0x9CC9F2 : 0xD8C6A8, 1).strokeRoundedRect(-s / 2, -s / 2, s, s, s * 0.18);
      const src = t.img.texture.getSourceImage(), k = Math.min((s * 0.82) / src.width, (s * 0.82) / src.height);
      t.img.setScale(k);
      const marca = t.s.list[2];
      if (marca) marca.setPosition(s * 0.34, -s * 0.34).setFontSize(Math.max(12, s * 0.2));
    }

    llenarInicial() {
      const { cols, filas } = this.d;
      for (let intento = 0; intento < 50; intento++) {
        const fichas = [];
        const usar = this.pool.slice(0, (cols * filas) / 2);
        for (const e of usar) { fichas.push([e, 0], [e, 1]); }
        Phaser.Utils.Array.Shuffle(fichas);
        const tab = [];
        for (let f = 0; f < filas; f++) { tab.push([]); for (let c = 0; c < cols; c++) tab[f].push(fichas[f * cols + c]); }
        // Que no empiece con parejas ya juntas, y que haya jugada.
        let junta = false;
        for (let f = 0; f < filas; f++) for (let c = 0; c < cols; c++) {
          if (c + 1 < cols && this.pareja(tab[f][c], tab[f][c + 1])) junta = true;
          if (f + 1 < filas && this.pareja(tab[f][c], tab[f + 1][c])) junta = true;
        }
        if (junta && intento < 49) continue;
        this.pool = this.pool.slice(usar.length).concat(usar); // las que esperan, primero
        this.tablero = tab.map((fila) => fila.map(([e, s]) => this.ficha(e, s)));
        break;
      }
      this.ubicarTodo(true);
    }

    pareja(a, b) {
      if (!a || !b) return false;
      const ea = Array.isArray(a) ? a[0] : a.e, eb = Array.isArray(b) ? b[0] : b.e;
      const sa = Array.isArray(a) ? a[1] : a.sexo, sb = Array.isArray(b) ? b[1] : b.sexo;
      if (ea !== eb) return false;
      return ESPECIES[ea].length === 1 || sa !== sb;
    }

    ubicarTodo(entrar) {
      const { cols, filas } = this.d;
      for (let f = 0; f < filas; f++) for (let c = 0; c < cols; c++) {
        const t = this.tablero[f][c];
        if (!t) continue;
        this.dibujarFicha(t);
        const [x, y] = this.posicion(c, f);
        if (entrar) {
          t.s.setPosition(x, y - this.H * 0.6);
          this.tweens.add({ targets: t.s, y, duration: 450 + f * 40 + c * 25, ease: 'Bounce.Out' });
          t.s.x = x;
        } else t.s.setPosition(x, y);
      }
      const m = this.medida();
      this.marco.clear();
      this.marco.fillStyle(0xC98A4B, 0.92).fillRoundedRect(m.x0 - 8, m.y0 - 8, m.celda * cols + 16, m.celda * filas + 16, 16);
      this.marco.lineStyle(3, 0x5D4037, 1).strokeRoundedRect(m.x0 - 8, m.y0 - 8, m.celda * cols + 16, m.celda * filas + 16, 16);
    }

    celdaDe(px, py) {
      const m = this.medida();
      const c = Math.floor((px - m.x0) / m.celda), f = Math.floor((py - m.y0) / m.celda);
      if (c < 0 || f < 0 || c >= this.d.cols || f >= this.d.filas) return null;
      return [c, f];
    }

    tocar(p) {
      if (!this.jugando || this.ocupado) return;
      const cf = this.celdaDe(p.worldX, p.worldY);
      this.agarrado = cf ? { cf, x: p.worldX, y: p.worldY } : null;
      if (cf) { const t = this.tablero[cf[1]][cf[0]]; this.tweens.add({ targets: t.s, scale: 1.08, duration: 80, yoyo: true }); }
    }

    arrastrar(p) {
      const a = this.agarrado;
      if (!a || !p.isDown || this.ocupado) return;
      const dx = p.worldX - a.x, dy = p.worldY - a.y, umbral = this.medida().celda * 0.3;
      if (Math.abs(dx) < umbral && Math.abs(dy) < umbral) return;
      const [c, f] = a.cf;
      const [c2, f2] = Math.abs(dx) > Math.abs(dy) ? [c + Math.sign(dx), f] : [c, f + Math.sign(dy)];
      this.agarrado = null;
      if (c2 < 0 || f2 < 0 || c2 >= this.d.cols || f2 >= this.d.filas) return;
      this.cambiar(c, f, c2, f2);
    }

    cambiar(c, f, c2, f2) {
      this.ocupado = true;
      const T = this.tablero, a = T[f][c], b = T[f2][c2];
      T[f][c] = b; T[f2][c2] = a;
      Ovi.sonar('salto');
      const [ax, ay] = this.posicion(c2, f2), [bx, by] = this.posicion(c, f);
      this.tweens.add({ targets: a.s, x: ax, y: ay, duration: 160 });
      this.tweens.add({
        targets: b.s, x: bx, y: by, duration: 160, onComplete: () => {
          const juntas = this.buscarParejas();
          if (!juntas.length) { // no sirve: vuelven a su lugar, sin gastar movimiento
            T[f][c] = a; T[f2][c2] = b;
            Ovi.sonar('tuf');
            this.tweens.add({ targets: a.s, x: bx, y: by, duration: 160 });
            this.tweens.add({ targets: b.s, x: ax, y: ay, duration: 160, onComplete: () => { this.ocupado = false; } });
            return;
          }
          this.movs--;
          this.combo = 0;
          this.resolver(juntas);
        },
      });
    }

    buscarParejas() {
      const { cols, filas } = this.d, T = this.tablero, usadas = new Set(), res = [];
      for (let f = 0; f < filas; f++) for (let c = 0; c < cols; c++) {
        const k = f * cols + c;
        if (usadas.has(k) || !T[f][c]) continue;
        for (const [c2, f2] of [[c + 1, f], [c, f + 1]]) {
          const k2 = f2 * cols + c2;
          if (c2 < cols && f2 < filas && !usadas.has(k2) && this.pareja(T[f][c], T[f2][c2])) {
            usadas.add(k); usadas.add(k2); res.push([[c, f], [c2, f2]]); break;
          }
        }
      }
      return res;
    }

    resolver(juntas) {
      this.combo++;
      for (const [[c, f], [c2, f2]] of juntas) {
        const a = this.tablero[f][c], b = this.tablero[f2][c2];
        this.tablero[f][c] = null; this.tablero[f2][c2] = null;
        this.parejas++;
        Ovi.sumar('pareja');
        if (this.combo > 1) Ovi.sumar('combo', this.combo - 1);
        Ovi.sonar(this.combo > 1 ? 'perfecto' : 'espiga');
        this.alArca(a); this.alArca(b);
        const [x1, y1] = this.posicion(c, f), [x2, y2] = this.posicion(c2, f2);
        this.chispas((x1 + x2) / 2, (y1 + y2) / 2, 10);
        this.pool.push(a.e); // la especie vuelve a la fila de espera
      }
      if (this.combo > 1) Ovi.aviso('¡Combo x' + this.combo + '!', 1);
      // El arca crece según las parejas juntadas.
      const etapa = Math.min(this.etapas.length - 1, Math.floor(this.parejas / this.d.parejas * (this.etapas.length - 1)));
      if (etapa !== this.etapa) this.pintarArca(etapa, true);
      this.pintarTablero();
      this.time.delayedCall(260, () => this.caer());
    }

    alArca(t) {
      const m = this.medida();
      const destino = { x: this.W / 2 + Phaser.Math.Between(-30, 30), y: this.arribaH * 0.62 };
      t.s.setDepth(8);
      this.tweens.add({ targets: t.s, scale: 1.25, duration: 120, yoyo: true });
      this.tweens.add({
        targets: t.s, x: destino.x, y: destino.y, scale: 0.35, delay: 120, duration: 520, ease: 'Sine.In',
        onUpdate: (tw) => { t.s.y -= Math.sin(tw.progress * Math.PI) * m.celda * 0.25; },
        onComplete: () => { t.s.destroy(); },
      });
    }

    caer() {
      const { cols, filas } = this.d, T = this.tablero;
      // 1) Los de arriba bajan a los huecos (en los datos).
      for (let c = 0; c < cols; c++) {
        let hueco = filas - 1;
        for (let f = filas - 1; f >= 0; f--) if (T[f][c]) { if (f !== hueco) { T[hueco][c] = T[f][c]; T[f][c] = null; } hueco--; }
      }
      // 2) Entran parejas nuevas por arriba: especies que no están en la cuadrícula.
      const vacias = [];
      for (let c = 0; c < cols; c++) for (let f = 0; f < filas; f++) if (!T[f][c]) vacias.push([c, f]);
      Phaser.Utils.Array.Shuffle(vacias);
      const enTablero = new Set();
      for (const fila of T) for (const t of fila) if (t) enTablero.add(t.e);
      const nuevas = new Set();
      for (let i = 0; i + 1 < vacias.length; i += 2) {
        let k = this.pool.findIndex((x) => !enTablero.has(x));
        const e = k < 0 ? this.pool.shift() : this.pool.splice(k, 1)[0];
        enTablero.add(e);
        for (const [j, sexo] of [[i, 0], [i + 1, 1]]) {
          const [c, f] = vacias[j];
          const t = this.ficha(e, sexo);
          this.dibujarFicha(t);
          T[f][c] = t; nuevas.add(t);
        }
      }
      // 3) Que ninguna pareja nueva caiga ya junta: se cambia de lugar con otra
      //    ficha cualquiera hasta que no quede ninguna junta.
      //    (Si al caer se juntan dos que ya estaban, eso sí es combo.)
      for (let intento = 0; intento < 300; intento++) {
        const juntas = this.buscarParejas().filter(([[c, f], [c2, f2]]) => nuevas.has(T[f][c]) || nuevas.has(T[f2][c2]));
        if (!juntas.length) break;
        const [[c, f], [c2, f2]] = juntas[0];
        const [cn, fn] = nuevas.has(T[f][c]) ? [c, f] : [c2, f2];
        const cx = Phaser.Math.Between(0, cols - 1), fx = Phaser.Math.Between(0, filas - 1);
        if (nuevas.has(T[fx][cx])) continue;
        [T[fn][cn], T[fx][cx]] = [T[fx][cx], T[fn][cn]];
      }
      // 4) Todos van a su lugar; los nuevos entran desde arriba.
      let maxDur = 0;
      const celda = this.medida().celda;
      for (let f = 0; f < filas; f++) for (let c = 0; c < cols; c++) {
        const t = T[f][c]; if (!t) continue;
        const [x, y] = this.posicion(c, f);
        if (nuevas.has(t)) t.s.setPosition(x, y - celda * (filas + 1));
        if (t.s.x === x && t.s.y === y) continue;
        this.tweens.killTweensOf(t.s);
        const dur = 260 + Math.min(500, Math.abs(y - t.s.y) * 0.9);
        maxDur = Math.max(maxDur, dur);
        this.tweens.add({ targets: t.s, x, y, duration: dur, ease: 'Bounce.Out' });
      }
      this.time.delayedCall(maxDur + 60, () => {
        if (this.parejas < this.d.parejas) {
          const otras = this.buscarParejas();
          if (otras.length) return this.resolver(otras); // combo
        }
        this.ocupado = false;
        if (this.parejas >= this.d.parejas) return this.terminar(true);
        if (this.movs <= 0) return this.terminar(false);
        if (!this.hayJugada()) this.mezclar();
      });
    }

    hayJugada() {
      const { cols, filas } = this.d, T = this.tablero;
      const prueba = (c, f, c2, f2) => {
        [T[f][c], T[f2][c2]] = [T[f2][c2], T[f][c]];
        const ok = this.buscarParejas().length > 0;
        [T[f][c], T[f2][c2]] = [T[f2][c2], T[f][c]];
        return ok;
      };
      for (let f = 0; f < filas; f++) for (let c = 0; c < cols; c++) {
        if (c + 1 < cols && prueba(c, f, c + 1, f)) return true;
        if (f + 1 < filas && prueba(c, f, c, f + 1)) return true;
      }
      return false;
    }

    mezclar() {
      Ovi.aviso('¡Mezclando!', 1.2);
      const todas = this.tablero.flat();
      do { Phaser.Utils.Array.Shuffle(todas); this.tablero = this.d && [...Array(this.d.filas)].map((_, f) => todas.slice(f * this.d.cols, (f + 1) * this.d.cols)); }
      while (this.buscarParejas().length || !this.hayJugada());
      this.ubicarTodo(false);
    }

    chispas(x, y, n) {
      for (let i = 0; i < n; i++) {
        const e = this.add.image(x, y, 'estrellita').setDepth(9).setScale(0.5 + Math.random() * 0.6);
        const a = Math.random() * Math.PI * 2, d = 30 + Math.random() * 60;
        this.tweens.add({ targets: e, x: x + Math.cos(a) * d, y: y + Math.sin(a) * d, angle: 180, alpha: 0, scale: 0.2, duration: 600 + Math.random() * 300, onComplete: () => e.destroy() });
      }
    }

    lluvia() { // al terminar el arca: empieza la lluvia
      for (let i = 0; i < 70; i++) {
        const g = this.add.image(Math.random() * this.W, -20 - Math.random() * this.H, 'gota').setDepth(10);
        this.tweens.add({ targets: g, y: this.H + 30, duration: 700 + Math.random() * 500, delay: Math.random() * 900, onComplete: () => g.destroy() });
      }
    }

    pintarTablero() {
      Ovi.tablero(Ovi.dato('pareja', this.parejas + ' / ' + this.d.parejas) + Ovi.dato('toque', this.movs) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }

    terminar(gano) {
      if (!this.jugando) return;
      this.jugando = false;
      if (gano) {
        if (this.movs > 0) Ovi.sumar('movimiento', this.movs);
        this.pintarArca(this.etapas.length - 1, true);
        Ovi.sonar('ganar');
        Ovi.aviso('¡Todos al arca!', 2.4);
        this.lluvia();
      } else { Ovi.sonar('perder'); Ovi.aviso('¡Se acabaron los movimientos!', 2.4); }
      const d = this.d;
      const estrellas = gano ? (this.movs >= d.sobra3 ? 3 : this.movs >= d.sobra2 ? 2 : 1) : 0;
      this.time.delayedCall(1800, () => Ovi.fin({ gano, estrellas, espigas: 0, talentos: 0, titulo: gano ? '¡Todos al arca!' : '¡Se acabaron los movimientos!', datos: { parejas: this.parejas },
        desglose: [
          ['pareja', 'Parejas al arca: ' + this.parejas + ' de ' + d.parejas, gano],
          ['toque', 'Movimientos que te sobraron: ' + this.movs + ' (★★★ ' + d.sobra3 + ', ★★ ' + d.sobra2 + ')', gano && this.movs >= d.sobra3],
        ],
        consejo: gano ? 'Busca jugadas que junten varias parejas: te sobran más movimientos.' : 'Junta todas las parejas antes de quedarte sin movimientos.' }));
    }
  }

  Ovi.phaser({ backgroundColor: '#52B2E4', scene: [Arca] });
  window.oviPrueba = { escena: () => escena };
})();
