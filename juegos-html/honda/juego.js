'use strict';
// =====================================================================
// La honda de David (1 Samuel 17) — juego Phaser sobre la base Ovi.
// Tipo Arkanoid, igual que el de la app: la ovejita, de espaldas abajo, se
// mueve con ◀ ▶ y tira la piedra con A. La piedra sube y rompe la muralla;
// rota la muralla, hay que pegarle a Goliat, que camina arriba, salta, tira
// rocas (al tocar el piso se parten en dos) y pisa fuerte (suelta el bloque
// de arriba de la ovejita). Tres niveles por partida, 3 corazones. Los
// bloques esconden corazones, espigas y, si el servidor la sorteó, la
// lamparita. La piedra mejora con la tienda (Ovi.datos.mejoras.piedra).
// Números: juegos.json → honda (R.datos.honda).
// =====================================================================
(() => {
  const R = Ovi.R;
  const DIR = 'assets/juegos/honda/';
  const I = (n) => DIR + n + '.png';
  const LAMPARA = 'assets/juegos/objetos/lampara.png';
  const CONF = (R.datos && R.datos.honda) || {};
  const num = (ruta, d) => {
    let v = CONF;
    for (const k of ruta.split('.')) v = v && typeof v === 'object' ? v[k] : undefined;
    return typeof v === 'number' ? v : d;
  };
  Ovi.pesos({ golpe: 20, bloque: 10, espiga: 10, goliat: 200 });

  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  const nivelInicio = () => (Ovi.modo() === 'desafio' ? 1 : Math.max(1, Ovi.datos.nivel | 0));
  // Desafío: un tiempo para sumar puntos, con los números del servidor
  // (games/app_config desafios.minijuegos.honda): pedrada a Goliat, Goliat
  // vencido y roca que te pega (resta, no quita corazones).
  const enDesafio = () => Ovi.modo() === 'desafio';
  const dDesafio = (k, d) => (Number.isFinite(Number(Ovi.desafio[k])) ? Number(Ovi.desafio[k]) : d);
  const tierPiedra = () => Math.max(0, ((Ovi.datos.mejoras || {}).piedra) | 0);
  // Lo mismo que difficulty() de la app.
  const dificultad = (n) => [0.7, 0.85, 1.0, 1.12][edad()] * (1 + Math.min(n - 1, 24) * 0.045);

  function presentacion() {
    return {
      titulo: 'David y Goliat',
      referencia: '1 Samuel 17',
      historia: 'Goliat, un gigante filisteo, se burlaba del pueblo de Dios y nadie se animaba a enfrentarlo. David, un pastorcito, confió en Dios: con su honda y una piedra lo venció. ¡Ahora te toca a ti!',
      consejos: [
        ['flechas', 'Muévete con los botones {izq} {der}.'],
        ['A', 'Alinéate y toca A para tirar la piedra.'],
        [I('bloque-piedra-entero'), 'Rompe toda la muralla y después apúntale a Goliat.'],
        [I('goliat-roca'), 'Esquiva las rocas que tira Goliat.'],
        ['estrella', '{e3} vencer a los 3 Goliat · {e2} a dos · {e1} a uno. ¡Cuida tus corazones!'],
      ],
      fondo: I('fondo-valle-ela').replace('.png', '.jpg'),
      dibujo: I('goliat-ref'),
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;
  const azar = (a, b) => a + Math.random() * (b - a);
  // Rectángulo simple: x, y, w, h.
  const rect = (x, y, w, h) => ({ x, y, w, h });
  const dentro = (r, px, py, m = 0) => px >= r.x - m && px <= r.x + r.w + m && py >= r.y - m && py <= r.y + r.h + m;
  const cruzan = (a, b) => a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;

  // Muñeco armado por partes (rig.json), como RigPuppet de la app.
  class Muneco {
    constructor(sc, nombre, alto, profundidad) {
      this.rig = R.rig[nombre];
      this.sc = sc;
      this.c = sc.add.container(0, 0).setDepth(profundidad);
      this.partes = {};
      this.medir(alto);
      for (const p of this.rig.parts) {
        const im = sc.add.image(0, 0, I(p.img)).setOrigin(p.px ?? 0.5, p.py ?? 0.5);
        this.c.add(im);
        this.partes[p.id] = { p, im, img: p.img };
      }
      this.poner({});
    }
    medir(alto) { this.s = alto / this.rig.size[1]; this.ancho = this.rig.size[0] * this.s; this.alto = alto; }
    // poses: id → { rot, dx, dy, img, hide }
    poner(poses) {
      const s = this.s;
      for (const id in this.partes) {
        const { p, im } = this.partes[id];
        const q = poses[id] || {};
        im.setVisible(!q.hide);
        if (q.hide) continue;
        const img = q.img || p.img;
        if (this.partes[id].img !== img) { im.setTexture(I(img)); this.partes[id].img = img; }
        im.setDisplaySize(p.w * s, p.h * s);
        im.setPosition((p.x + (p.px ?? 0.5) * p.w + (q.dx || 0)) * s, (p.y + (p.py ?? 0.5) * p.h + (q.dy || 0)) * s);
        im.setRotation((p.rot || 0) * Math.PI / 180 + (q.rot || 0));
      }
    }
    // Arriba a la izquierda en (x, y); flip: espejado.
    ubicar(x, y, flip) {
      this.c.setScale(flip ? -1 : 1, 1);
      this.c.setPosition(flip ? x + this.ancho : x, y);
    }
  }

  class Honda extends Phaser.Scene {
    constructor() { super('honda'); }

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
      this.mover = 0;
      this.fondo = this.add.image(0, 0, DIR + 'fondo-valle-ela.jpg').setOrigin(0.5, 0.5).setDepth(0);
      this.plat = this.add.image(0, 0, I('plataforma')).setOrigin(0, 0).setDepth(1);
      this.pisoIm = this.add.image(0, 0, I('plataforma')).setOrigin(0, 0).setDepth(6);
      this.goliat = new Muneco(this, 'goliat', 100, 4);
      this.pose = this.add.image(0, 0, I('goliat-pose-tira')).setOrigin(0.5, 0).setDepth(4).setVisible(false);
      this.ovi = new Muneco(this, 'ovi', 100, 7);
      this.ovi.c.setVisible(false);
      this.globo = this.add.text(0, 0, '¡OH!', Ovi.letra({ fontFamily: 'Fredoka, system-ui', fontSize: '20px', fontStyle: '900', color: '#3E2723', backgroundColor: '#FFFBF0', padding: { x: 8, y: 4 } })).setDepth(9).setVisible(false);
      this.medidas();
      this.scale.on('resize', () => { this.medidas(); if (this.jugando) this.reacomodar(); });
      Ovi.controles({
        izq: (si) => { this.mover = si ? -1 : (this.mover === -1 ? 0 : this.mover); },
        der: (si) => { this.mover = si ? 1 : (this.mover === 1 ? 0 : this.mover); },
        a: (si) => { if (si) this.tirar(); },
        aTexto: 'piedra',
      });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    // Medidas como en la app: h = alto de la zona de juego (sin los botones).
    medidas() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.h = H - Math.min(150, H * 0.17);
      const h = this.h;
      this.platY = h * 0.3;
      this.gH = h * 0.2;
      this.oviH = h * 0.22;
      this.pisoH = h * 0.035;
      this.pisoY = h - this.pisoH;
      this.oviTop = h - this.pisoH - this.oviH + this.pisoH * 0.35;
      this.slingY = this.oviTop + this.oviH * 0.27;
      const src = this.textures.get(DIR + 'fondo-valle-ela.jpg').getSourceImage();
      // Un poco más grande que la pantalla: al temblar no se ven los bordes.
      const k = Math.max(W / src.width, H / src.height) * 1.06;
      this.fondo.setPosition(W / 2, H / 2).setDisplaySize(src.width * k, src.height * k);
      this.plat.setPosition(W * 0.06, this.platY - 4).setDisplaySize(W * 0.88, h * 0.035);
      this.pisoIm.setPosition(-W * 0.03, this.pisoY).setDisplaySize(W * 1.06, this.pisoH * 1.6);
      this.goliat.medir(this.gH);
      this.ovi.medir(this.oviH);
    }

    get stoneK() { return 1 + 0.22 * Math.min(tierPiedra(), 4); }
    get piedraNivel() { return tierPiedra() + 1; }
    get dano() { return 1 + num('fuerza_por_piedra', 0.15) * (this.piedraNivel - 1); }
    get dureza() { return 1 + num('dureza_por_nivel', 0.15) * (this.etapa - 1); }
    get jefe() { return this.etapa % 5 === 0; }
    get gSpeed() { return num('goliat.velocidad', 0.26) * dificultad(this.etapa); }
    get rocaVel() { return num('goliat.roca_velocidad', 0.5) * (1 + num('goliat.roca_por_nivel', 0.1) * (this.etapa - 1)); }

    oviRect() { return rect(this.oviX * this.W - this.oviH * 0.3, this.oviTop + this.oviH * 0.2, this.oviH * 0.6, this.oviH * 0.8); }
    goliatRect() {
      const gw = this.gH * 0.7;
      return rect(this.gx * this.W - gw / 2, this.platY - this.gH + this.gy, gw, this.gH);
    }

    // ---- Partida --------------------------------------------------------
    empezar() {
      this.limpiar();
      this.etapa = nivelInicio();
      this.ultima = this.etapa + 2;
      this.tandas = this.ultima - this.etapa + 1;
      this.corazones = 3; this.victorias = 0; this.espigas = 0;
      this.golpes = 0; this.pedradas = 0;
      // Desafío: reloj, puntos, tiros y un momento aturdida si te pegan.
      this.restante = dDesafio('segundos', 60); this.puntosD = 0; this.tiradas = 0; this.aturdida = 0;
      const sem = typeof Ovi.datos.semilla === 'number' ? Ovi.datos.semilla : null;
      this.rndNivel = sem == null ? Math.random : Ovi.azarDe(sem);
      this.rndGoliat = sem == null ? Math.random : Ovi.azarDe(sem + 1);
      this.lamparaPuesta = false; this.lamparaAtrapada = false;
      this.oviX = 0.5; this.oviObj = 0.5; this.oviVel = 0; this.paso = 0; this.flash = 0;
      this.reloj = 0; this.entrada = 0; this.fin = false;
      this.gDir = 1; this.gStep = 0;
      this.armarNivel();
      this.jugando = true;
      this.ovi.c.setVisible(true);
      let aviso = (this.jefe ? '¡Goliat furioso! Nivel ' : 'Nivel ') + this.etapa;
      if (this.piedraNivel < this.etapa) aviso += '. Tu piedra es nivel ' + this.piedraNivel + ': conviene nivel ' + this.etapa;
      Ovi.aviso(aviso, this.piedraNivel < this.etapa ? 2.6 : 1.4);
      this.tablero();
    }

    limpiar() {
      for (const b of this.bloques || []) { b.im.destroy(); if (b.premioIm) b.premioIm.destroy(); }
      for (const l of [this.bits, this.rocas, this.pedazos, this.piedras]) for (const b of l || []) b.im.destroy();
      this.bloques = []; this.bits = []; this.rocas = []; this.pedazos = []; this.piedras = [];
    }

    armarNivel() {
      this.limpiar();
      const l = this.etapa, W = this.W, h = this.h;
      const mats = [...(l >= 6 ? ['bronce'] : []), ...(l >= 3 ? ['madera'] : []), 'piedra', 'arenisca', 'barro'];
      const golpesDe = { bronce: 4, madera: 2, piedra: 2, arenisca: 1, barro: 1 };
      const filas = Math.min(7, 2 + Math.floor((l + 1) / 2));
      const cols = 6, bw = W / cols, bh = h * 0.042, top = this.platY + h * 0.035;
      const patron = l % 4; // 0 lleno, 1 pirámide, 2 zigzag, 3 con huecos
      const celdas = [];
      for (let r = 0; r < filas; r++) {
        for (let c = 0; c < cols; c++) {
          const queda = patron === 1 ? Math.abs(c - 2.5) <= filas - r - 0.5
            : patron === 2 ? ((r + c) % 2 === 0 || r === 0)
            : patron === 3 ? !(r % 2 === 1 && (c === 1 || c === 4)) : true;
          if (queda) celdas.push([r, c]);
        }
      }
      // Corazones al azar entre el mínimo y el máximo; la lamparita en otro bloque del primer nivel.
      const rango = Array.isArray(CONF.corazones) ? CONF.corazones : [1, 3];
      const minimo = rango[0] ?? 1, maximo = rango[1] ?? minimo;
      // Con semilla (desafío): la misma muralla para los dos.
      const rn = this.rndNivel;
      const cuantos = Math.min(celdas.length, minimo + Math.floor(rn() * Math.max(1, maximo - minimo + 1)));
      const orden = celdas.map((_, i) => i);
      for (let i = orden.length - 1; i > 0; i--) {
        const j = Math.floor(rn() * (i + 1));
        [orden[i], orden[j]] = [orden[j], orden[i]];
      }
      const corazones = new Set(orden.slice(0, cuantos));
      let lamparaEn = -1;
      if (Ovi.datos.lampara && !this.lamparaPuesta && orden.length > cuantos) { lamparaEn = orden[cuantos]; this.lamparaPuesta = true; }
      celdas.forEach(([r, c], i) => {
        const mat = mats[r % mats.length];
        const golpes = (edad() === 0 ? 1 : golpesDe[mat]) * this.dureza;
        const b = { r: rect(c * bw + 2, top + r * (bh + 3), bw - 4, bh), mat, golpes, max: golpes, corazon: corazones.has(i), lampara: i === lamparaEn, titila: 0, cae: null };
        b.im = this.add.image(0, 0, I(this.imgBloque(b))).setOrigin(0, 0).setDepth(2);
        if (b.corazon || b.lampara) {
          b.premioIm = this.add.image(0, 0, b.lampara ? LAMPARA : I('premio-corazon')).setDepth(3);
          const t = this.textures.get(b.lampara ? LAMPARA : I('premio-corazon')).getSourceImage();
          const alto = bh * 0.8;
          b.premioIm.setDisplaySize(alto * t.width / t.height, alto);
        }
        this.bloques.push(b);
        this.pintarBloque(b);
      });
      this.gHp = Math.min(9, 2 + Math.floor(l / 2) + (edad() >= 2 ? 1 : 0)) * this.dureza;
      if (this.jefe) this.gHp *= 1.6;
      this.gx = 0.5; this.gy = 0; this.gVy = 0; this.gRot = 0;
      this.g = 'camina'; this.gT = 0; this.gNext = 2.5;
      this.gCara = 'goliat-cara-enojado'; this.gBlink = 0; this.piso = false;
      this.avisoMuralla = false;
      this.enfriar = 0;
    }

    // Al girar la pantalla se rearma la muralla con las medidas nuevas.
    reacomodar() {
      const vivos = this.bloques.length;
      if (vivos) { this.armarNivel(); }
    }

    imgBloque(b) {
      if (b.mat === 'bronce') return 'bloque-bronce-agrietado';
      return b.golpes < b.max ? 'bloque-' + b.mat + '-agrietado' : 'bloque-' + b.mat + '-entero';
    }

    pintarBloque(b) {
      b.im.setTexture(I(this.imgBloque(b))).setPosition(b.r.x, b.r.y).setDisplaySize(b.r.w, b.r.h);
      b.im.setAlpha(b.titila > 0 && Math.floor(b.titila * 16) % 2 === 0 ? 0.35 : 1);
      if (b.premioIm) b.premioIm.setPosition(b.r.x + b.r.w / 2, b.r.y + b.r.h / 2).setAlpha(b.im.alpha);
    }

    tirar() {
      // Una piedra a la vez: hay que alinearse y apuntar.
      if (!this.jugando || this.fin || this.entrada < 1 || this.enfriar > 0 || this.piedras.length) return;
      if (this.g === 'cae' || this.aturdida > 0) return;
      this.tiradas++;
      this.enfriar = Math.min(0.42, Math.max(0.22, 0.42 - tierPiedra() * 0.04));
      const tam = this.W * 0.06 * this.stoneK;
      const im = this.add.image(this.oviX * this.W, this.slingY - 10, I('ovi-piedra-movimiento')).setDepth(8).setRotation(-Math.PI / 2).setDisplaySize(tam * 0.74, tam);
      this.piedras.push({ x: this.oviX * this.W, y: this.slingY - 10, im });
      Ovi.sonar('lanzar');
    }

    // ---- Cada cuadro -------------------------------------------------------
    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.033, dms / 1000);
      this.reloj += dt;
      this.flash = Math.max(0, this.flash - dt * 2);
      this.enfriar = Math.max(0, this.enfriar - dt);
      this.entrada += dt;
      if (enDesafio() && this.entrada >= 1) {
        this.restante -= dt;
        this.aturdida = Math.max(0, this.aturdida - dt);
        if (this.restante <= 0) { this.restante = 0; this.terminar(); return; }
      }
      if (this.aturdida <= 0) this.moverOvi(dt);
      if (this.entrada >= 1) {
        this.moverPiedras(dt);
        if (!this.fin) this.moverGoliat(dt);
        if (!this.fin) this.caidas(dt);
        this.moverBits(dt);
      }
      this.dibujar();
      this.tabT = (this.tabT || 0) - dt;
      if (this.tabT <= 0) { this.tabT = 0.25; this.tablero(); }
    }

    moverOvi(dt) {
      const antes = this.oviX;
      if (this.mover) this.oviObj = Math.min(0.92, Math.max(0.08, this.oviX + this.mover * 0.12));
      else this.oviObj = this.oviX;
      this.oviX += (this.oviObj - this.oviX) * Math.min(1, dt * 9);
      this.oviVel = (this.oviX - antes) / dt;
      if (Math.abs(this.oviVel) > 0.05) {
        const tranco = Math.floor(this.paso / (2 * Math.PI));
        this.paso += dt * 14;
        if (Math.floor(this.paso / (2 * Math.PI)) !== tranco) Ovi.sonar('pasos');
      }
    }

    moverPiedras(dt) {
      const r = this.W * 0.022 * this.stoneK, sp = this.h * 1.25, gr = this.goliatRect();
      for (const st of this.piedras) {
        st.y -= sp * dt;
        let usada = false;
        for (const b of this.bloques) {
          if (b.golpes <= 0) continue;
          if (dentro(b.r, st.x, st.y, r)) {
            b.golpes -= this.dano;
            if (b.golpes <= 0) this.romper(b); else this.pintarBloque(b);
            this.polvo(st.x, st.y, 0.4);
            usada = true;
            break;
          }
        }
        this.bloques = this.bloques.filter((b) => b.golpes > 0);
        if (!usada && this.g !== 'cae' && dentro(gr, st.x, st.y, r)) {
          usada = true;
          if (this.bloques.length || this.g === 'escudo') {
            this.polvo(st.x, st.y, 0.6);
            if (!this.avisoMuralla && this.bloques.length) { this.avisoMuralla = true; Ovi.aviso('¡Primero rompe toda la muralla!', 1.4); }
          } else this.pegarGoliat(st.x, st.y);
        }
        if (usada || st.y < -20) { st.fuera = true; st.im.destroy(); }
      }
      this.piedras = this.piedras.filter((s) => !s.fuera);
      if (!this.bloques.length && !this.avisoMuralla && this.g !== 'cae') {
        this.avisoMuralla = true;
        Ovi.aviso('¡Muralla rota! Ahora, ¡a Goliat!', 1.4);
      }
    }

    // Se rompe el bloque (con un disparo o al caer al piso: ahí suena «tuf»).
    romper(b, alPiso) {
      b.golpes = 0;
      Ovi.sonar(alPiso ? 'tuf' : 'romper');
      Ovi.sumar('bloque');
      const cx = b.r.x + b.r.w / 2, cy = b.r.y + b.r.h / 2;
      b.im.destroy(); if (b.premioIm) b.premioIm.destroy();
      this.bit(b.mat === 'bronce' ? 'bloque-bronce-agrietado' : 'bloque-' + b.mat + '-roto', cx, cy, 0, -40, b.r.w, { vida: 0.6, gravedad: 700, ancho: true });
      const chip = b.mat === 'madera' ? 'astilla' : 'piedrita';
      for (let k = 0; k < 3; k++) {
        this.bit(chip + '-' + (1 + Math.floor(Math.random() * 4)), cx, cy, (Math.random() - 0.5) * 320, -120 - Math.random() * 200, b.r.h * 0.6, { giro: (Math.random() - 0.5) * 12, vida: 1 });
      }
      this.polvo(cx, cy, 1);
      if (b.lampara) this.bit(LAMPARA, cx, cy, 0, 60, b.r.h * 1.3, { gravedad: 160, vida: 6, premio: 'lampara', clave: true });
      else if (b.corazon) this.bit('premio-corazon', cx, cy, 0, 60, b.r.h * 1.1, { gravedad: 160, vida: 6, premio: 'corazon' });
      else if (Math.random() < 0.18) this.bit('premio-espiga', cx, cy, 0, 60, b.r.h * 1.2, { gravedad: 160, vida: 6, premio: 'espiga' });
    }

    // Pedacito que vuela (escombro, polvo, premio que cae).
    bit(img, x, y, vx, vy, tam, o = {}) {
      const k = o.clave ? img : I(img);
      const t = this.textures.get(k).getSourceImage();
      const im = this.add.image(x, y, k).setDepth(o.profundidad || 5);
      const w = o.ancho ? tam : tam * Math.min(1, t.width / t.height), hh = o.ancho ? tam * t.height / t.width : tam * Math.min(1, t.height / t.width);
      im.setDisplaySize(w, hh);
      const b = { im, x, y, vx, vy, tam, w0: w, h0: hh, giro: o.giro || 0, ang: 0, vida: o.vida ?? 1.2, edad: 0, gravedad: o.gravedad ?? 900, crece: o.crece || 0, premio: o.premio || null, escala: 1 };
      (o.lista || this.bits).push(b);
      return b;
    }

    polvo(x, y, k) {
      this.bit('polvo-' + (1 + Math.floor(Math.random() * 3)), x, y, 0, -20, this.W * 0.12 * k, { vida: 0.5, gravedad: 0, crece: 1.6 });
    }

    pegarGoliat(x, y) {
      Ovi.sonar('golpe'); Ovi.sumar('golpe');
      this.pedradas++;
      if (enDesafio()) this.puntosD += dDesafio('golpe', 10);
      this.gHp -= this.dano;
      this.polvo(x, y, 0.8);
      if (this.gHp <= 0) {
        this.gT = 0; this.gBlink = 0; this.g = 'cae';
        this.gCara = 'goliat-cara-mareado';
        Ovi.aviso('¡Goliat quedó mareado!', 1.6);
        return;
      }
      // No se congela: parpadea, dice «¡OH!» y sigue con lo que hacía.
      Ovi.sonar('oh');
      this.gBlink = num('goliat.parpadeo', 0.6);
      if (this.g !== 'tira') this.gCara = 'goliat-cara-sorpresa';
    }

    perderCorazon() {
      this.flash = 1;
      this.golpes++;
      Ovi.vibrar('golpe');
      if (enDesafio()) {
        // En el desafío no se pierde: menos puntos y un momento aturdida.
        this.puntosD = Math.max(0, this.puntosD - dDesafio('te_pega', 5));
        this.aturdida = 1;
        this.tablero();
        return;
      }
      this.corazones--;
      this.tablero();
      if (this.corazones <= 0) this.terminar();
    }

    moverGoliat(dt) {
      this.gT += dt;
      if (this.gBlink > 0) {
        this.gBlink = Math.max(0, this.gBlink - dt);
        if (this.gBlink === 0 && this.gCara === 'goliat-cara-sorpresa') this.gCara = 'goliat-cara-enojado';
      }
      const vel = this.gSpeed, h = this.h, W = this.W;
      switch (this.g) {
        case 'camina': {
          this.gx += this.gDir * vel * dt;
          this.gStep += dt * 9;
          if (this.gx < 0.15 || this.gx > 0.85) { this.gDir = -this.gDir; this.gx = Math.min(0.85, Math.max(0.15, this.gx)); }
          this.gNext -= dt;
          if (this.gNext <= 0) {
            const tiro = this.rndGoliat();
            this.g = tiro < 0.45 ? 'tira' : (tiro < 0.7 ? 'escudo' : 'salta');
            this.gT = 0;
            if (this.g === 'salta') this.gVy = -h * 0.55;
            if (this.g === 'escudo') this.piso = false;
            if (this.g === 'tira') { this.gCara = 'goliat-cara-grita'; Ovi.sonar('grrwaah'); }
            // Cada nivel tira más seguido (hasta la pausa mínima).
            this.gNext = Math.min(4, Math.max(num('goliat.pausa_minima', 0.8), 3.2 - 0.4 * this.etapa - 0.3 * edad())) + this.rndGoliat() * 1.5;
          }
          break;
        }
        case 'tira':
          if (this.gT > 0.55 && this.gT - dt <= 0.55) {
            const fx = this.gx * W, fy = this.platY - this.gH * 0.8;
            const tx = this.oviX * W, ty = h;
            const d = Math.hypot(tx - fx, ty - fy), v = h * this.rocaVel * dificultad(this.etapa);
            this.bit('goliat-roca', fx, fy, (tx - fx) / d * v, (ty - fy) / d * v, W * 0.09, { giro: 4, vida: 6, gravedad: 0, lista: this.rocas });
          }
          if (this.gT > 0.9) this.aCaminar();
          break;
        case 'escudo':
          // El gigante da un saltito y pisa fuerte: tiembla todo.
          if (this.gT < 0.3) this.gy = -h * 0.05 * Math.sin(this.gT / 0.3 * Math.PI);
          else { this.gy = 0; if (!this.piso) { this.piso = true; this.pisotear(); } }
          if (this.gT > 1.4) this.aCaminar();
          break;
        case 'salta':
          this.gVy += h * 1.6 * dt;
          this.gy += this.gVy * dt;
          this.gx = Math.min(0.85, Math.max(0.15, this.gx + this.gDir * vel * 1.4 * dt));
          if (this.gy >= 0) { this.gy = 0; this.polvo(this.gx * W, this.platY, 0.7); this.aCaminar(); }
          break;
        case 'cae':
          // Mareado: se tambalea en su lugar.
          this.gRot = Math.sin(this.gT * 5) * 0.18;
          this.gy = 0;
          if (this.gT > 2) { this.gRot = 0; this.nivelListo(); }
          break;
        default: break;
      }
      const ov = this.oviRect();
      for (const rk of this.rocas) {
        rk.x += rk.vx * dt; rk.y += rk.vy * dt; rk.ang += rk.giro * dt;
        if (dentro(ov, rk.x, rk.y)) { rk.vida = 0; this.polvo(rk.x, rk.y, 0.8); this.perderCorazon(); if (this.fin) return; }
        else if (rk.y + rk.tam * 0.3 >= this.pisoY) { rk.vida = 0; this.rocaAlPiso(rk); }
      }
      this.rocas = this.rocas.filter((r) => { if (r.vida <= 0) { r.im.destroy(); return false; } return true; });
      for (const pz of this.pedazos) {
        pz.edad += dt; pz.vy += pz.gravedad * dt; pz.x += pz.vx * dt; pz.y += pz.vy * dt; pz.ang += pz.giro * dt;
        if (pz.y > this.pisoY) { pz.y = this.pisoY; pz.vx *= 0.5; pz.vy = -pz.vy * 0.25; }
        if (pz.hiere && dentro(ov, pz.x, pz.y, pz.tam * 0.3)) {
          // Solo una vez por roca, aunque toquen los dos pedazos.
          for (const otro of this.pedazos) if (otro.grupo === pz.grupo) otro.hiere = false;
          this.perderCorazon(); if (this.fin) return;
        }
      }
      this.pedazos = this.pedazos.filter((p) => { if (p.edad >= p.vida) { p.im.destroy(); return false; } return true; });
    }

    // Pisotón: retumba, tiembla todo y se suelta el bloque justo encima de la ovejita.
    pisotear() {
      Ovi.sonar('pisoton'); Ovi.vibrar('fuerte');
      this.cameras.main.shake(600, 0.02 * this.h / this.W);
      this.polvo(this.gx * this.W, this.platY, 1.3);
      const x = this.oviX * this.W;
      let elegido = null;
      for (const b of this.bloques) {
        if (b.titila > 0 || b.cae != null || Math.abs(b.r.x + b.r.w / 2 - x) > b.r.w * 0.6) continue;
        if (!elegido || b.r.y > elegido.r.y) elegido = b;
      }
      if (elegido) elegido.titila = 0.35;
    }

    // La roca toca el piso: «tuf», tiembla y se parte en dos pedazos que saltan a los costados.
    rocaAlPiso(rk) {
      Ovi.sonar('tuf'); Ovi.vibrar('suave');
      this.cameras.main.shake(250, 0.008 * this.h / this.W);
      const y = this.pisoY - rk.tam * 0.2;
      this.polvo(rk.x, y, 0.9);
      const g = this.grupos = (this.grupos || 0) + 1;
      for (const lado of [-1, 1]) {
        const p = this.bit('goliat-roca', rk.x, y, lado * this.W * 0.32, -this.h * 0.22, rk.tam * 0.55, { giro: lado * 7, vida: 0.6, gravedad: this.h * 2.4, lista: this.pedazos });
        p.hiere = true; p.grupo = g;
      }
    }

    aCaminar() {
      this.g = 'camina'; this.gT = 0;
      this.gCara = this.gBlink > 0 ? 'goliat-cara-sorpresa' : 'goliat-cara-enojado';
    }

    // Bloques sueltos por el pisotón: titilan, caen y se rompen al tocar el piso.
    caidas(dt) {
      const ov = this.oviRect();
      for (const b of this.bloques) {
        if (b.titila > 0) {
          b.titila = Math.max(0, b.titila - dt);
          if (b.titila === 0) b.cae = this.h * 0.5;
          this.pintarBloque(b);
          continue;
        }
        if (b.cae == null) continue;
        b.cae += this.h * 3.5 * dt;
        b.r.y += b.cae * dt;
        if (cruzan(b.r, ov)) { this.perderCorazon(); this.romper(b, true); if (this.fin) return; }
        else if (b.r.y + b.r.h >= this.pisoY) this.romper(b, true);
        else this.pintarBloque(b);
      }
      this.bloques = this.bloques.filter((b) => b.golpes > 0);
    }

    moverBits(dt) {
      const atrapa = rect(this.oviX * this.W - this.oviH * 0.4, this.oviTop + this.oviH * 0.05, this.oviH * 0.8, this.oviH * 0.7);
      for (const b of this.bits) {
        b.edad += dt; b.vy += b.gravedad * dt; b.x += b.vx * dt; b.y += b.vy * dt; b.ang += b.giro * dt;
        b.escala *= 1 + b.crece * dt;
        if (b.premio && dentro(atrapa, b.x, b.y)) {
          Ovi.sonar(b.premio === 'lampara' ? 'lampara' : (b.premio === 'espiga' ? 'espiga' : 'premio'));
          if (b.premio === 'corazon') this.corazones = Math.min(3, this.corazones + 1);
          else if (b.premio === 'lampara') { this.lamparaAtrapada = true; Ovi.aviso('¡Una lamparita!', 1.5); }
          else { this.espigas++; Ovi.sumar('espiga'); }
          b.vida = 0;
          this.tablero();
        }
      }
      this.bits = this.bits.filter((b) => { if (b.edad >= b.vida || b.y > this.H + 60) { b.im.destroy(); return false; } return true; });
    }

    nivelListo() {
      this.victorias++;
      Ovi.sumar('goliat');
      if (enDesafio()) this.puntosD += dDesafio('nivel', 50);
      else if (this.etapa >= this.ultima) { this.terminar(); return; }
      this.etapa++;
      this.armarNivel();
      Ovi.aviso((this.jefe ? '¡Goliat furioso! Nivel ' : '¡Goliat cayó! Nivel ') + this.etapa, 2);
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      const gano = this.corazones > 0;
      const estrellas = gano ? 3 : Math.min(2, this.victorias);
      Ovi.sonar(gano ? 'ganar' : 'perder');
      const texto = gano ? '¡Venciste a Goliat como David!' : Ovi.textoFin(estrellas, [
        'Goliat ganó esta vez. ¡Prueba de nuevo!',
        '¡Casi! Venciste a Goliat 1 vez',
        '¡Casi! Venciste a Goliat 2 veces',
        '',
      ]);
      Ovi.aviso(enDesafio() ? '¡Tiempo! ' + this.puntosD + ' puntos' : texto, 3);
      const llego = gano ? this.etapa + 1 : this.etapa;
      this.time.delayedCall(1600, () => {
        this.jugando = false;
        Ovi.fin({
          gano, estrellas, espigas: this.espigas, talentos: this.victorias, nivel: llego,
          lamparas: this.lamparaAtrapada, titulo: texto,
          // Para los logros de hazaña: «sin que te toque una roca», «sin perder un corazón».
          datos: { golpes: this.golpes, pedradas: this.pedradas, corazones: Math.max(0, this.corazones) },
          consejo: '¡No pierdas corazones!',
          // Desafío: gana el de más puntos; desempatan menos tiros y menos golpes.
          marca: { ms: dDesafio('segundos', 60) * 1000, puntos: this.puntosD, extra: this.tiradas, completo: true, datos: { golpes: this.golpes, pedradas: this.pedradas } },
        });
      });
    }

    // ---- Dibujo ------------------------------------------------------------
    dibujar() {
      const W = this.W;
      // Goliat: muñeco caminando o pose de tirar / escudo.
      const gr = this.goliatRect();
      const conPose = (this.g === 'tira' && this.gT > 0.2) || this.g === 'escudo';
      const titila = this.gBlink > 0 && Math.floor(this.gBlink * 12) % 2 === 0;
      if (conPose) {
        this.goliat.c.setVisible(false);
        const k = I(this.g === 'escudo' ? 'goliat-pose-escudo' : 'goliat-pose-tira');
        const t = this.textures.get(k).getSourceImage();
        this.pose.setTexture(k).setVisible(true).setDisplaySize(this.gH * t.width / t.height, this.gH)
          .setPosition(gr.x + gr.w / 2, gr.y).setFlipX(this.gDir < 0).setAlpha(titila ? 0.45 : 1);
      } else {
        this.pose.setVisible(false);
        const anda = this.g === 'camina' || this.g === 'salta';
        const sw = anda ? Math.sin(this.gStep) * 0.35 : 0, bob = anda ? -Math.abs(Math.cos(this.gStep * 2)) * 18 : 0;
        this.goliat.poner({
          'pierna-izq': { rot: sw, dy: bob }, 'pierna-der': { rot: -sw, dy: bob },
          falda: { dy: bob }, torso: { dy: bob }, 'mano-izq': { dy: bob }, 'mano-der': { dy: bob },
          cabeza: { img: this.gCara, dy: bob, rot: this.gBlink > 0 ? Math.sin(this.gBlink * 40) * 0.12 : 0 },
          escudo: { dy: bob, rot: -sw * 0.3 }, lanza: { dy: bob, rot: sw * 0.2 },
        });
        const cx = gr.x + gr.w / 2;
        this.goliat.ubicar(cx - this.goliat.ancho / 2, gr.y, this.gDir < 0);
        this.goliat.c.setVisible(true).setAlpha(titila ? 0.45 : 1).setRotation(this.gRot);
      }
      if (this.gBlink > 0) {
        this.globo.setVisible(true).setPosition(gr.x + gr.w - this.gH * 0.05, gr.y - this.gH * 0.12).setScale(1 + 0.15 * Math.sin(this.gBlink * 20));
      } else this.globo.setVisible(false);
      // Ovejita de espaldas: aparece de a poco al empezar, camina y titila si le pegan.
      const mueve = Math.abs(this.oviVel) > 0.05, paso = mueve ? Math.sin(this.paso) * 0.3 : 0;
      this.ovi.poner({
        'pierna-izq': { rot: paso }, 'pierna-der': { rot: -paso }, cola: { rot: Math.sin(this.reloj * 6) * 0.2 },
        honda: { hide: true }, 'brazo-izq': { hide: true }, 'brazo-der': { hide: true },
      });
      const aparece = Math.min(1, Math.max(0.02, this.entrada / 0.35));
      this.ovi.c.setScale(aparece, 1).setPosition(this.oviX * W - this.ovi.ancho / 2 * aparece, this.oviTop);
      this.ovi.c.setAlpha(this.flash > 0 && Math.floor(this.flash * 10) % 2 === 0 ? 0.4 : 1);
      for (const st of this.piedras) st.im.setPosition(st.x, st.y);
      for (const l of [this.bits, this.rocas, this.pedazos]) {
        for (const b of l) {
          b.im.setPosition(b.x, b.y).setRotation(b.ang).setDisplaySize(b.w0 * b.escala, b.h0 * b.escala);
          b.im.setAlpha(b.premio ? 1 : Math.max(0, Math.min(1, 1 - b.edad / b.vida)));
        }
      }
    }

    tablero() {
      if (enDesafio()) {
        const s = Math.ceil(this.restante || 0);
        Ovi.tablero(Ovi.dato('reloj', Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0')) + Ovi.dato('puntos', this.puntosD) + Ovi.dato('piedra', this.tiradas));
        return;
      }
      // Los corazones del juego de la app: el dibujo, apagado si se perdió.
      const cor = [0, 1, 2].map((i) => Ovi.ico(I('premio-corazon')).replace('<img ', i < this.corazones ? '<img ' : '<img style="opacity:.25" ')).join('');
      Ovi.tablero('<span class="ovi-cor">' + cor + '</span>' + Ovi.dato(I('premio-espiga'), this.espigas) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }
  }

  Ovi.phaser({ backgroundColor: '#9CC9E8', scene: [Honda] });
  window.oviPrueba = { escena: () => escena };
})();
