'use strict';
// =====================================================================
// La pesca milagrosa (Lucas 5:1-11) — juego Phaser sobre la base Ovi.
// Vertical: la barca arriba y el agua honda. La ovejita va en su barca (◀ ▶,
// el remo rema) y pesca con caña: A apretado baja el anzuelo y al soltarlo
// sube. Se pesca un pez por vez; arriba nadan los chicos y en lo hondo los
// grandes y el dorado. Hay 5 lombrices de carnada (se cambian en el
// servidor: games.config.web.carnadas): la misma sirve para muchos peces,
// pero se pierde si un pez malo se la come (o se come al enganchado), si un
// cangrejo corta el hilo, si se engancha en una piedra o si el pez globo la
// roba. Sin carnada hay que subir el hilo para poner otra; sin lombrices se
// termina. Medusas y anguilas pican: se pierde un corazón. Donde brilla la
// luz («echen la red a la derecha») nada el pez dorado. Estrellas: llenar la
// barca rápido (el tiempo que tardó).
// =====================================================================
(() => {
  const R = Ovi.R;
  const A = (k) => 'assets/' + k;
  const F = (k) => A('juegos/mar/fauna/' + k + '.png');
  const P = (k) => A('juegos/mar/pesca/' + k + '.png');
  // Hacia dónde mira cada dibujo (1 derecha, -1 izquierda).
  const MIRA = {
    payaso: 1, cirujano: 1, rosado: 1, volador: -1, ballesta: -1, escorpion: 1, angel: 1,
    bagre: 1, espada: -1, pirana: 1, barracuda: -1, tiburon: -1, colmillo: -1, rape: -1,
    anguila: -1, morena: 1, globo: 1, tortuga: 1, raya: -1, ballena: 1, caballito: 1,
  };
  const COMUNES = ['payaso', 'cirujano', 'rosado', 'volador', 'ballesta', 'escorpion'];
  const GRANDES = ['bagre', 'espada'];
  const MALOS = ['pirana', 'barracuda', 'tiburon', 'colmillo'];
  Ovi.pesos({ pez: 10, pez_grande: 30, pez_dorado: 60, espiga: 10, talento: 50 });

  const nivel = () => Math.max(1, Ovi.datos.nivel | 0);
  const meta = () => Math.min(20, 6 + nivel());
  const SEGUNDOS = 80;
  // Llenar la barca en hasta tantos segundos da ★★★ / ★★ (si no, ★).
  const RAPIDO3 = Math.round(SEGUNDOS * 0.55), RAPIDO2 = Math.round(SEGUNDOS * 0.8);
  const carnadasIniciales = () => {
    const v = Number((Ovi.datos.ajustes || {}).carnadas);
    return Number.isFinite(v) && v >= 1 ? Math.min(20, Math.floor(v)) : 5;
  };
  const LOMBRIZ = P('lombriz');

  function presentacion() {
    return {
      titulo: 'La pesca milagrosa',
      referencia: 'Lucas 5:1-11',
      historia: 'Pedro pescó toda la noche y no sacó nada. Jesús le dijo: «Echen la red otra vez», ¡y se llenó de peces! Ayuda a la ovejita a pescar ' + meta() + ' peces con su caña.',
      consejos: [
        ['flechas', 'Mueve la barca con los botones ◀ ▶.'],
        ['A', 'Mantén A para bajar el anzuelo; suéltalo para subirlo. Un pez por vez: ¡si aflojas, se escapa!'],
        [LOMBRIZ, 'Tienes ' + carnadasIniciales() + ' lombrices. Los peces malos, cangrejos, piedras y el pez globo te la quitan: sube el hilo para poner otra.'],
        ['luz', 'Abajo nadan los peces grandes, y donde brilla la luz el dorado: ¡valen más!'],
        ['estrella', '★★★ llenar la barca en ' + RAPIDO3 + ' s · ★★ en ' + RAPIDO2 + ' s · ★ más lento.'],
      ],
      fondo: A('juegos/fondos/carrera-galilea.webp'),
      dibujo: F('payaso'),
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;
  const azar = (a, b) => a + Math.random() * (b - a);
  const elegir = (l) => l[Math.floor(Math.random() * l.length)];

  class Pesca extends Phaser.Scene {
    constructor() { super('pesca'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      this.load.on('progress', (p) => Ovi.carga(p));
      this.load.on('loaderror', (f) => Ovi.enviar({ tipo: 'error', mensaje: 'no cargó ' + f.key }));
    }

    create() {
      Ovi.camara(this);
      escena = this;
      this.texturaEspiga();
      this.jugando = false;
      this.reloj = 0;
      this.mover = 0; this.bajando = false;
      this.armar();
      this.scale.on('resize', () => this.armar());
      Ovi.controles({
        izq: (si) => { this.mover = si ? -1 : (this.mover === -1 ? 0 : this.mover); },
        der: (si) => { this.mover = si ? 1 : (this.mover === 1 ? 0 : this.mover); },
        a: (si) => { this.bajando = si; },
        aTexto: 'anzuelo',
      });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    // La espiga oficial de Ovi, dibujada una vez como textura.
    texturaEspiga() {
      const s = 64, t = this.textures.createCanvas('espiga', s, s), c = t.getContext();
      c.strokeStyle = '#2E2A28'; c.lineWidth = s * 0.07; c.lineCap = 'round';
      c.beginPath(); c.moveTo(s * 0.5, s * 0.95); c.lineTo(s * 0.5, s * 0.3); c.stroke();
      const grano = (x, y, a) => {
        c.save(); c.translate(x, y); c.rotate(a); c.beginPath(); c.ellipse(0, 0, s * 0.1, s * 0.16, 0, 0, Math.PI * 2);
        c.fillStyle = '#F2B84B'; c.fill(); c.stroke(); c.restore();
      };
      for (let i = 0; i < 3; i++) { const y = s * (0.72 - i * 0.18); grano(s * 0.38, y, -0.6); grano(s * 0.62, y, 0.6); }
      grano(s * 0.5, s * 0.17, 0);
      t.refresh();
    }

    // ---- Escenario (se rehace si cambia el tamaño de la pantalla) ----------
    armar() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      // Unidad de tamaño (el lado chico de la pantalla): peces, anzuelo y
      // barca miden lo mismo parado o acostado.
      this.u = Math.min(W, H);
      this.vertical = H > W;
      this.aguaY = H * (this.vertical ? 0.2 : 0.4);
      this.fondoY = H - H * (this.vertical ? 0.04 : 0.07);
      this.hondo = this.fondoY - this.aguaY;
      if (this.capaFija) this.capaFija.destroy(true);
      const capa = this.add.container(0, 0).setDepth(0);
      this.capaFija = capa;
      const cielo = this.add.graphics();
      Ovi.degrade(cielo, 0, 0, W, this.aguaY, 0x52B2E4, 0xCDEEFF);
      capa.add(cielo);
      // La Galilea a lo lejos; los tramos se alternan en espejo para que no se note la unión.
      const fk = A('juegos/fondos/carrera-galilea.webp');
      if (this.textures.exists(fk)) {
        const src = this.textures.get(fk).getSourceImage();
        const alto = this.aguaY * 1.4, ancho = alto * src.width / src.height;
        for (let i = 0, x = 0; x < W; i++, x += ancho) {
          capa.add(this.add.image(x + ancho / 2, this.aguaY * 1.08, fk).setOrigin(0.5, 1).setDisplaySize(ancho + 2, alto).setFlipX(i % 2 === 1));
        }
      }
      const agua = this.add.graphics();
      Ovi.degrade(agua, 0, this.aguaY, W, H - this.aguaY, 0x4DB6EA, 0x0E4C80);
      capa.add(agua);
      const arena = this.add.graphics();
      arena.fillStyle(0xE8C98F, 1);
      arena.beginPath(); arena.moveTo(0, H);
      for (let x = 0; x < W; x += 20) arena.lineTo(x, this.fondoY + 6 * Math.sin(x * 0.03));
      arena.lineTo(W, this.fondoY + 6 * Math.sin(W * 0.03)); arena.lineTo(W, H); arena.closePath(); arena.fillPath();
      capa.add(arena);
      // Adornos del fondo (no se pescan).
      const adornos = ['estrella', 'caracol', 'nautilo', 'pulpo', 'caballito'];
      const paso = Math.max(150, W / 6);
      for (let i = 0, x = paso * 0.4; x < W; i++, x += paso) {
        const k = F(adornos[i % adornos.length]);
        const a = this.u * (i % adornos.length === 4 ? 0.13 : 0.08);
        if (this.textures.exists(k)) capa.add(this.add.image(x + (i % 3) * 17, this.fondoY + 8, k).setOrigin(0.5, 1).setDisplaySize(a * this.proporcion(k), a).setAlpha(0.95));
      }
      this.rayos = this.rayos || this.add.graphics().setDepth(1);
      this.luzG = this.luzG || this.add.graphics().setDepth(2);
      this.olas = this.olas || this.add.graphics().setDepth(4);
      this.frente = this.frente || this.add.graphics().setDepth(11); // agua delante de la barca
      this.linea = this.linea || this.add.graphics().setDepth(9);
      this.armarBarca();
    }

    proporcion(k) {
      const im = this.textures.get(k).getSourceImage();
      return im.width / im.height;
    }

    // La barca de costado con la ovejita adentro, el remo y la caña.
    armarBarca() {
      const W = this.W, H = this.H;
      const bw = this.vertical ? Math.min(W * 0.55, H * 0.3) : Math.min(W * 0.3, H * 0.8), bh = bw * 271 / 900;
      this.bw = bw; this.bh = bh;
      if (this.barca) this.barca.destroy(true);
      const c = this.add.container(0, 0).setDepth(10);
      this.barca = c;
      const borde = -bh * 0.3; // la borda, medida desde la línea del agua
      this.borde = borde;
      // Ovejita (cuerpo, cola y cabeza del dibujo de costado); la mitad de abajo la tapa la barca.
      const quien = Ovi.datos.personaje === 'ovejito' ? 'carnerito' : 'ovejita';
      const k = bw * 0.56 / 850, ox = -bw * 0.06, oy = borde;
      const parte = (img, x, y, w, h) => this.add.image(ox + (x - 520) * k, oy + (y - 450) * k, A('juegos/lado/' + img + '.png')).setOrigin(0, 0).setDisplaySize(w * k, h * k);
      this.oveja = this.add.container(0, 0);
      this.oveja.add([parte(quien + '-cola', 95, 270, 130, 130), parte(quien + '-cuerpo', 150, 160, 560, 420)]);
      this.cabeza = parte(quien + '-cabeza', 545, 40, 400, 410);
      this.cabezaQuien = quien;
      this.oveja.add(this.cabeza);
      c.add(this.oveja);
      // Caña: sale de las patas de adelante hacia la proa.
      this.canaLargo = bw * 0.62;
      this.cana = this.add.image(ox + (660 - 520) * k, oy - bh * 0.02, P('cana')).setOrigin(0.1, 0.5).setDisplaySize(this.canaLargo, this.canaLargo * 81 / 700);
      this.canaAng = -0.5;
      this.cana.setRotation(this.canaAng);
      c.add(this.cana);
      // Casco.
      c.add(this.add.image(0, 0, P('barca')).setOrigin(0.5, 0.62).setDisplaySize(bw, bh));
      // Remo del lado de acá, apoyado en la borda cerca de la popa.
      this.remo = this.add.image(-bw * 0.24, borde + bh * 0.08, P('remo')).setOrigin(0.3, 0.5).setDisplaySize(bw * 0.5, bw * 0.5 * 75 / 640);
      c.add(this.remo);
      this.dir = this.dir || 1;
      c.scaleX = this.dir;
      this.barcaX = this.barcaX == null ? W / 2 : Phaser.Math.Clamp(this.barcaX, bw / 2, W - bw / 2);
      this.remoFase = 0;
      this.colocarBarca(0);
      if (!this.anzuelo) {
        this.boya = this.add.image(0, 0, P('boya')).setDepth(12);
        this.anzuelo = this.add.image(0, 0, P('anzuelo')).setOrigin(0.5, 0.15).setDepth(9);
      }
      const u = this.u;
      this.boya.setDisplaySize(u * 0.045 * 126 / 160, u * 0.045);
      this.anzuelo.setDisplaySize(u * 0.04 * 87 / 160, u * 0.04);
      this.hookR = u * 0.03;
      // La lombriz de carnada, colgada del anzuelo (se mueve sola).
      if (!this.lombriz) this.lombriz = this.add.image(0, 0, LOMBRIZ).setOrigin(0.5, 0.2).setDepth(9);
      this.lombriz.setDisplaySize(u * 0.06, u * 0.06 * this.proporcion(LOMBRIZ) ** -1);
      // «¡Sin carnada!» arriba de la ovejita.
      if (!this.cartel) {
        this.cartel = this.add.text(0, 0, '¡Sin carnada! Sube el hilo', Ovi.letra({ fontFamily: 'Fredoka, system-ui', fontSize: '18px', fontStyle: '900', color: '#fff',
          stroke: '#C62828', strokeThickness: 6, align: 'center' })).setOrigin(0.5, 1).setDepth(14).setVisible(false);
      }
      if (this.hy == null) this.reposo(true);
    }

    // Punta de la caña en la pantalla.
    punta() {
      const c = this.barca, r = this.cana.rotation, L = this.canaLargo * 0.9;
      const lx = this.cana.x + Math.cos(r) * L, ly = this.cana.y + Math.sin(r) * L;
      const cr = c.rotation, sx = c.scaleX;
      return { x: c.x + sx * lx * Math.cos(cr) - ly * Math.sin(cr), y: c.y + sx * lx * Math.sin(cr) + ly * Math.cos(cr) };
    }

    reposo(ya) {
      const p = this.punta();
      this.altoReposo = () => this.punta().y + this.bh * 0.55;
      if (ya) { this.hx = p.x; this.hy = this.altoReposo(); }
    }

    // ---- Partida --------------------------------------------------------
    empezar() {
      const n = nivel();
      for (const g of this.cosas || []) g.s.destroy();
      this.cosas = [];
      this.mover = 0; this.bajando = false;
      this.corazones = 3; this.juntados = 0; this.tiempo = SEGUNDOS;
      this.espigas = 0; this.talentos = 0;
      this.pescado = null; this.carnada = true; this.cortada = 0;
      this.luz = null; this.proxLuz = 7; this.vioLuz = false;
      this.velPez = this.u * (0.16 + 0.012 * n);
      this.carnadas = carnadasIniciales();
      if (this.cabezaQuien !== (Ovi.datos.personaje === 'ovejito' ? 'carnerito' : 'ovejita')) this.armarBarca();
      this.reposo(true);
      // Piedras del fondo: enganchan el anzuelo y cortan la línea.
      const piedras = Math.min(5, 1 + Math.floor(n / 2));
      for (let i = 0; i < piedras; i++) {
        const x = this.W * (0.12 + 0.76 * (i + 0.5) / piedras) + azar(-30, 30);
        const s = this.add.image(x, this.fondoY + 6, A('juegos/obstaculos/piedra.png')).setOrigin(0.5, 1).setDepth(3);
        s.setDisplaySize(this.u * 0.13, this.u * 0.11);
        this.cosas.push({ tipo: 'piedra', s, r: this.u * 0.05, quieto: true });
      }
      for (let i = 0; i < 3; i++) this.nuevoPez(true);
      this.jugando = true;
      this.pintarTablero();
      Ovi.aviso('¡Pesca ' + meta() + ' peces!', 2.2);
    }

    // Un bicho que nada. tipo: pez, pez_grande, pez_dorado, malo, globo, anguila, medusa.
    nadador(tipo, nombre, alto, opc = {}) {
      const k = F(nombre);
      const izq = opc.x == null ? Math.random() < 0.5 : opc.x < this.W / 2;
      const dir = izq ? 1 : -1;
      const x = opc.x ?? (izq ? -alto * 1.5 : this.W + alto * 1.5);
      // Hondura: cada uno nada en su franja (de 0 = superficie a 1 = fondo).
      const [b0, b1] = opc.franja || [0.08, 0.88];
      const yMin = this.aguaY + this.hondo * b0, yMax = this.aguaY + this.hondo * b1;
      const y = opc.y ?? azar(yMin, yMax);
      const s = this.add.image(x, y, k).setDepth(opc.depth || 5);
      s.setDisplaySize(alto * this.proporcion(k), alto);
      const c = {
        tipo, nombre, s, dir, mira: MIRA[nombre] || 1, base: s.scaleX, y0: y, yObj: y,
        v: this.velPez * (opc.vel || 1), vBase: this.velPez * (opc.vel || 1), vObj: this.velPez * (opc.vel || 1),
        decide: azar(0.6, 2), fase: Math.random() * 6, r: alto * 0.45, alto, ancho: alto * this.proporcion(k), susto: 0, yMin, yMax,
      };
      this.orientar(c, false);
      this.cosas.push(c);
      return c;
    }

    orientar(c, animado) {
      const sx = c.base * (c.dir === c.mira ? 1 : -1);
      if (!animado) { c.s.scaleX = sx; return; }
      this.tweens.killTweensOf(c.s);
      this.tweens.add({ targets: c.s, scaleX: sx, duration: 220, ease: 'Sine.InOut' });
    }

    nuevoPez(adentro) {
      const r = Math.random();
      const grande = r < 0.14, nombre = grande ? elegir(GRANDES) : elegir(COMUNES);
      const alto = this.u * (grande ? 0.17 : 0.11);
      // Los chicos arriba; los grandes (valen más) en lo hondo.
      this.nadador(grande ? 'pez_grande' : 'pez', nombre, alto, {
        vel: grande ? 0.7 : azar(0.8, 1.2),
        franja: grande ? [0.55, 0.9] : [0.06, 0.55],
        x: adentro ? azar(this.W * 0.1, this.W * 0.9) : undefined,
      });
    }

    nuevoPeligro() {
      const n = nivel(), r = Math.random();
      if (r < 0.3) { // cangrejo por el fondo: corta el hilo
        const nombre = Math.random() < 0.5 ? 'cangrejo' : 'ermitano';
        const izq = Math.random() < 0.5, alto = this.u * 0.08;
        const s = this.add.image(izq ? -40 : this.W + 40, this.fondoY + 4, F(nombre)).setOrigin(0.5, 1).setDepth(4);
        s.setDisplaySize(alto * this.proporcion(F(nombre)), alto);
        this.cosas.push({ tipo: 'cangrejo', s, dir: izq ? 1 : -1, v: this.u * 0.07, r: alto * 0.5, fase: 0, fondo: true });
      } else if (r < 0.55 && n >= 2) { // pez malo
        this.nadador('malo', elegir(MALOS), this.u * 0.12, { vel: 1.15, franja: [0.25, 0.9] });
      } else if (r < 0.7 && n >= 2) {
        this.nadador('globo', 'globo', this.u * 0.08, { vel: 0.5, franja: [0.15, 0.7] });
      } else if (r < 0.85 && n >= 3) { // medusa que sube y baja
        const alto = this.u * 0.12;
        const s = this.add.image(azar(this.W * 0.1, this.W * 0.9), this.fondoY + alto, F('medusa')).setDepth(5);
        s.setDisplaySize(alto * this.proporcion(F('medusa')), alto);
        this.cosas.push({ tipo: 'medusa', s, r: alto * 0.4, fase: Math.random() * 6, vy: -this.hondo * 0.1 });
      } else if (n >= 4) {
        this.nadador('anguila', Math.random() < 0.5 ? 'anguila' : 'morena', this.u * 0.11, { vel: 0.55, franja: [0.7, 0.92] });
      } else {
        this.nuevoPremio();
      }
    }

    nuevoPremio() { // espiga (o un talento, muy de vez en cuando) que flota
      const talento = Math.random() < 0.12;
      const y = azar(this.aguaY + 40, this.fondoY - 60), izq = Math.random() < 0.5;
      // Los dibujos de la app: el talento y la espiga de los premios.
      const k = talento ? R.iconos.talento : R.iconos.espiga;
      const t = this.textures.get(k).getSourceImage(), lado = this.u * (talento ? 0.06 : 0.07), e = lado / Math.max(t.width, t.height);
      const s = this.add.image(izq ? -20 : this.W + 20, y, k).setDisplaySize(t.width * e, t.height * e).setDepth(5);
      this.cosas.push({ tipo: talento ? 'talento' : 'espiga', s, dir: izq ? 1 : -1, v: this.u * 0.1, r: this.u * 0.04, fase: Math.random() * 6, y0: y, premio: true });
    }

    nuevoAdorno() { // tortuga, raya o ballena a lo lejos: solo pasan
      const nombre = elegir(['tortuga', 'raya', 'ballena']);
      const c = this.nadador('adorno', nombre, this.u * (nombre === 'ballena' ? 0.2 : 0.11), { vel: 0.35, depth: 3, franja: [0.3, 0.85] });
      c.s.setAlpha(0.55);
    }

    // ---- Cada cuadro -------------------------------------------------------
    update(t, dms) {
      const dt = Math.min(0.05, dms / 1000);
      this.reloj += dt;
      this.dibujarAgua();
      this.moverBarca(dt);
      if (!this.jugando) { this.dibujarLinea(); return; }
      this.tiempo -= dt;
      if (this.tiempo <= 0) { this.tiempo = 0; this.terminar(this.juntados >= meta(), 'tiempo'); return; }
      const n = nivel();
      const peces = this.cosas.filter((c) => c.tipo === 'pez' || c.tipo === 'pez_grande').length;
      if (peces < 7 && Math.random() < dt * (0.9 + n * 0.05)) this.nuevoPez(false);
      if (Math.random() < dt * (0.16 + n * 0.02)) this.nuevoPeligro();
      if (Math.random() < dt * 0.12) this.nuevoPremio();
      if (Math.random() < dt * 0.05) this.nuevoAdorno();
      this.luzMilagro(dt);
      this.moverCosas(dt);
      this.moverAnzuelo(dt);
      this.tocar();
      this.dibujarLinea();
      this.pintarTablero();
    }

    dibujarAgua() {
      const o = this.olas, W = this.W, y0 = this.aguaY, t = this.reloj;
      o.clear();
      o.lineStyle(2, 0xffffff, 0.18);
      for (let f = 1; f < 5; f++) {
        o.beginPath();
        const yy = y0 + f * (this.fondoY - y0) / 5;
        for (let x = 0; x <= W; x += 14) { const y = yy + 3 * Math.sin(x * 0.05 + t * 1.6 + f); if (x) o.lineTo(x, y); else o.moveTo(x, y); }
        o.strokePath();
      }
      const r = this.rayos; r.clear();
      for (let i = 0; i < 4; i++) {
        const x = W * (0.15 + i * 0.25) + Math.sin(t * 0.4 + i) * 30;
        r.fillStyle(0xffffff, 0.06);
        r.fillTriangle(x - 20, y0, x + 20, y0, x + 70, this.fondoY);
      }
      // Agua delante de la barca: la parte de abajo del casco queda sumergida.
      const fr = this.frente, ola = (x) => y0 + 3.5 * Math.sin(x * 0.035 + t * 2.2);
      fr.clear();
      fr.fillStyle(0x4DB6EA, 0.55);
      fr.beginPath(); fr.moveTo(0, ola(0));
      for (let x = 10; x <= W; x += 10) fr.lineTo(x, ola(x));
      fr.lineTo(W, y0 + this.bh * 0.5); fr.lineTo(0, y0 + this.bh * 0.5); fr.closePath(); fr.fillPath();
      fr.lineStyle(3, 0xffffff, 0.7);
      fr.beginPath(); fr.moveTo(0, ola(0));
      for (let x = 10; x <= W; x += 10) fr.lineTo(x, ola(x));
      fr.strokePath();
    }

    moverBarca(dt) {
      const bw = this.bw;
      const arriba = this.pescado == null && this.hy <= this.altoReposo() + 2;
      const quiere = this.jugando ? (this.mover || 0) : 0;
      if (quiere) {
        // Gira la barca hacia donde va.
        if (quiere !== this.dir) {
          this.dir = quiere;
          this.tweens.killTweensOf(this.barca);
          this.tweens.add({ targets: this.barca, scaleX: this.dir, duration: 280, ease: 'Sine.InOut' });
        }
        const vel = this.W * (arriba ? 0.3 : 0.12);
        this.barcaX = Phaser.Math.Clamp(this.barcaX + quiere * vel * dt, bw / 2, this.W - bw / 2);
        this.remoFase += dt * (arriba ? 7 : 4);
      }
      this.colocarBarca(dt);
      // El remo rema mientras se mueve; quieto, descansa.
      const remando = quiere ? Math.sin(this.remoFase) : 0;
      this.remo.setRotation(Math.PI * 0.8 + remando * 0.38);
      this.oveja.setRotation(remando * 0.03);
    }

    colocarBarca() {
      const t = this.reloj || 0;
      this.barca.setPosition(this.barcaX, this.aguaY + Math.sin(t * 2) * 3);
      this.barca.setRotation(Math.sin(t * 1.6) * 0.025);
    }

    luzMilagro(dt) {
      const g = this.luzG; g.clear();
      if (!this.luz) {
        this.proxLuz -= dt;
        if (this.proxLuz <= 0) {
          const x = azar(this.W * 0.15, this.W * 0.85);
          this.luz = { x, t: 8 };
          const d = this.nadador('pez_dorado', 'angel', this.u * 0.1, { x, vel: 0.45, franja: [0.6, 0.88] });
          d.enLuz = true;
          this.luz.pez = d;
          if (!this.vioLuz) { this.vioLuz = true; Ovi.aviso('¡Donde brilla nada el pez dorado!', 2.2); }
        }
        return;
      }
      this.luz.t -= dt;
      if (this.luz.t <= 0) {
        if (this.luz.pez) this.luz.pez.enLuz = false;
        this.luz = null; this.proxLuz = azar(9, 14); return;
      }
      const a = 0.22 + 0.12 * Math.sin(this.reloj * 6);
      g.fillStyle(0xFFF3A0, a);
      g.fillRect(this.luz.x - 55, this.aguaY, 110, this.fondoY - this.aguaY);
      g.fillStyle(0xFFF3A0, a + 0.2);
      g.fillEllipse(this.luz.x, this.aguaY + 4, 140, 18);
      // Brillitos alrededor del pez dorado.
      const p = this.luz.pez;
      if (p && !p.fuera) {
        g.fillStyle(0xFFF9C4, 0.35 + 0.25 * Math.sin(this.reloj * 9));
        g.fillCircle(p.s.x, p.s.y, p.alto * 0.75);
      }
    }

    moverCosas(dt) {
      const hookAbajo = this.hy > this.aguaY + 10;
      for (const c of this.cosas) {
        if (c.fuera || c.quieto || c === this.pescado) continue;
        c.fase = (c.fase || 0) + dt;
        if (c.tipo === 'cangrejo') {
          c.s.x += c.dir * c.v * dt;
          c.s.setRotation(Math.sin(c.fase * 12) * 0.08);
        } else if (c.premio) {
          c.s.x += c.dir * c.v * dt;
          c.s.y = c.y0 + Math.sin(c.fase * 2) * 6;
        } else if (c.tipo === 'medusa') {
          c.s.y += c.vy * dt * (0.6 + 0.4 * Math.sin(c.fase * 3));
          c.s.x += Math.sin(c.fase * 0.8) * 12 * dt;
          c.s.scaleY = c.s.scaleX * (1 + 0.06 * Math.sin(c.fase * 5));
          if (c.s.y < this.aguaY + this.hondo * 0.3) c.vy = Math.abs(c.vy);
          if (c.s.y > this.fondoY - this.hondo * 0.05 && c.vy > 0) c.vy = -Math.abs(c.vy);
          c.vida = (c.vida || 0) + dt;
          if (c.vida > 16) { c.fuera = true; c.s.destroy(); }
          continue;
        } else {
          this.nadar(c, dt, hookAbajo);
        }
        if (c.s.x < -150 || c.s.x > this.W + 150) { c.fuera = true; c.s.destroy(); }
      }
      this.cosas = this.cosas.filter((c) => !c.fuera);
    }

    // Peces: se dan vuelta, frenan, aceleran, cambian de hondura; los malos los espantan.
    nadar(c, dt, hookAbajo) {
      c.decide -= dt; c.susto = Math.max(0, c.susto - dt);
      const adentro = c.s.x > 40 && c.s.x < this.W - 40;
      if (c.decide <= 0) {
        c.decide = azar(0.7, 2.4);
        const r = Math.random();
        const curioso = this.carnada && hookAbajo && !this.pescado && c.tipo !== 'adorno'
          && Math.abs(c.s.x - this.hx) < this.W * 0.3 && Math.random() < (c.tipo === 'malo' ? 0.45 : 0.2);
        if (curioso) { // va hacia la carnada
          const dir = this.hx > c.s.x ? 1 : -1;
          if (dir !== c.dir) { c.dir = dir; this.orientar(c, true); }
          c.yObj = this.hy + azar(-15, 15); c.vObj = c.vBase * 1.1;
        } else if (r < 0.3 && adentro && c.tipo !== 'adorno') { // se da vuelta
          c.dir = -c.dir; this.orientar(c, true);
        } else if (r < 0.55) { // frena o se apura
          c.vObj = c.vBase * azar(0.35, 1.6);
        } else if (r < 0.65 && c.tipo !== 'adorno') { // arranque corto
          c.vObj = c.vBase * 2.3; c.decide = 0.5;
        } else {
          c.yObj = Phaser.Math.Clamp(c.y0 + azar(-1, 1) * this.hondo * 0.15, c.yMin, c.yMax);
        }
      }
      if (c.enLuz && this.luz) { // el dorado se queda en la luz
        if ((c.s.x > this.luz.x + 45 && c.dir > 0) || (c.s.x < this.luz.x - 45 && c.dir < 0)) { c.dir = -c.dir; this.orientar(c, true); }
      }
      c.v += (c.vObj * (c.susto > 0 ? 2.2 : 1) - c.v) * Math.min(1, dt * 2.5);
      c.s.x += c.dir * c.v * dt;
      c.y0 += (c.yObj - c.y0) * Math.min(1, dt * 1.2);
      const onda = c.tipo === 'anguila' ? 14 : 7;
      c.s.y = c.y0 + Math.sin(c.fase * (c.tipo === 'anguila' ? 3 : 2.5)) * onda;
      c.s.setRotation(Math.sin(c.fase * 2.5) * 0.07);
      // Los malos espantan a los peces cercanos.
      if (c.tipo === 'malo') {
        for (const o of this.cosas) {
          if ((o.tipo !== 'pez' && o.tipo !== 'pez_grande' && o.tipo !== 'pez_dorado') || o === this.pescado || o.susto > 0) continue;
          if (Phaser.Math.Distance.Between(c.s.x, c.s.y, o.s.x, o.s.y) < this.u * 0.28) {
            const dir = o.s.x >= c.s.x ? 1 : -1;
            o.susto = 1.2; o.enLuz = false;
            if (dir !== o.dir) { o.dir = dir; this.orientar(o, true); }
          }
        }
      }
    }

    // ---- La caña ------------------------------------------------------------
    moverAnzuelo(dt) {
      if (this.cortada > 0) { // línea cortada: un ratito sin anzuelo
        this.cortada -= dt;
        this.hx = this.punta().x; this.hy = this.altoReposo();
        if (this.cortada <= 0) Ovi.sonar('salto');
        return;
      }
      const p = this.punta(), reposo = this.altoReposo();
      const grande = this.pescado && this.pescado.tipo === 'pez_grande';
      // Con un pez enganchado, aflojar la línea (bajar) lo deja escapar.
      this.flojo = this.pescado && this.bajando ? (this.flojo || 0) + dt : 0;
      if (this.flojo > 0.6) { this.soltar(); Ovi.aviso('¡Se escapó! No aflojes la línea', 1.5); }
      // Baja y sube a la misma velocidad parado o acostado (según lo hondo).
      if (this.bajando) this.hy = Math.min(this.fondoY - 6, this.hy + this.hondo * 0.9 * dt);
      else this.hy = Math.max(reposo, this.hy - this.hondo * (grande ? 0.36 : 0.8) * dt);
      // El anzuelo sigue a la punta con un poco de atraso; el pez grande tironea de costado.
      let objX = p.x;
      if (grande) objX += Math.sin(this.reloj * 3.2) * this.W * 0.06;
      this.hx += (objX - this.hx) * Math.min(1, dt * (this.hy > this.aguaY ? 2 : 8));
      // La caña se dobla un poco con un pez enganchado.
      const tira = this.pescado ? (grande ? 0.3 : 0.15) * (1 + 0.3 * Math.sin(this.reloj * 14)) : 0;
      this.cana.setRotation(this.canaAng + tira);
      // Pez enganchado: cuelga del anzuelo y se sacude.
      if (this.pescado) {
        const c = this.pescado;
        c.s.setPosition(this.hx, this.hy + c.ancho * 0.42);
        c.s.setRotation(-Math.PI / 2 * c.mira * Math.sign(c.s.scaleX) + Math.sin(this.reloj * 16) * 0.35);
        if (this.hy <= reposo + 1) this.sacar();
      }
      // Arriba y sin carnada: se pone otra lombriz (si quedan).
      if (!this.carnada && !this.pescado && this.carnadas > 0 && this.hy <= reposo + 1) this.ponerCarnada();
      this.inmune = Math.max(0, (this.inmune || 0) - dt);
    }

    ponerCarnada() {
      this.carnada = true;
      Ovi.sonar('salto');
      this.lombriz.setScale(this.lombriz.scaleX * 1.5, this.lombriz.scaleY * 1.5);
      this.tweens.add({ targets: this.lombriz, scaleX: this.lombriz.scaleX / 1.5, scaleY: this.lombriz.scaleY / 1.5, duration: 260, ease: 'Back.Out' });
    }

    // Se perdió la lombriz: una menos. Sin lombrices, se termina la pesca.
    perderCarnada(aviso) {
      if (!this.carnada) return;
      this.carnada = false;
      this.carnadas = Math.max(0, this.carnadas - 1);
      Ovi.sonar('herida'); Ovi.vibrar('suave');
      if (this.carnadas <= 0) {
        Ovi.aviso(aviso + ' ¡Se acabaron las lombrices!', 1.8);
        this.time.delayedCall(900, () => this.terminar(this.juntados >= meta(), 'carnadas'));
      } else {
        Ovi.aviso(aviso, 1.5);
      }
    }

    // Lo que toca el anzuelo (y la línea, cerca del fondo).
    tocar() {
      if (this.cortada > 0 || this.hy < this.aguaY) return;
      const hx = this.hx, hy = this.hy, rh = this.hookR;
      for (const c of this.cosas) {
        if (c.fuera || c === this.pescado || c.tipo === 'adorno') continue;
        const cy = c.fondo || c.tipo === 'piedra' ? c.s.y - c.r : c.s.y;
        const d = Phaser.Math.Distance.Between(hx, hy, c.s.x, cy);
        // El pez muerde con la boca, adelante.
        if (c.tipo === 'pez' || c.tipo === 'pez_grande' || c.tipo === 'pez_dorado') {
          if (!this.carnada || this.pescado) continue;
          const bx = c.s.x + c.dir * c.ancho * 0.4;
          if (Phaser.Math.Distance.Between(hx, hy, bx, c.s.y) < rh * 0.7 + c.alto * 0.22) this.enganchar(c);
          continue;
        }
        if (d > rh + c.r) continue;
        switch (c.tipo) {
          case 'piedra': return this.cortar('¡Se enganchó en la piedra y perdiste la lombriz!');
          case 'cangrejo': return this.cortar('¡El cangrejo cortó el hilo!');
          case 'anguila':
            if (this.inmune > 0) break;
            this.soltar();
            return this.herir('¡Una descarga de la anguila!');
          case 'medusa':
            if (this.inmune > 0) break;
            this.soltar();
            return this.herir('¡La medusa picó!');
          case 'globo':
            if (!this.carnada) break;
            this.soltar();
            this.tweens.add({ targets: c.s, scaleX: c.s.scaleX * 1.45, scaleY: c.s.scaleY * 1.45, duration: 200, yoyo: true, hold: 700 });
            this.perderCarnada('¡El pez globo se llevó la lombriz!');
            break;
          case 'malo':
            if (!this.carnada || this.pescado) break;
            this.perderCarnada('¡Un pez malo se comió la lombriz!');
            break;
          case 'espiga': c.fuera = true; c.s.destroy(); this.espigas++; Ovi.sumar('espiga'); Ovi.sonar('espiga'); this.puntito(c.s.x, c.s.y, 'espiga'); break;
          case 'talento': c.fuera = true; c.s.destroy(); this.talentos++; Ovi.sumar('talento'); Ovi.sonar('moneda'); this.puntito(c.s.x, c.s.y, 'talento'); break;
          default: break;
        }
      }
      // Un pez malo que alcanza al pez enganchado se lo come.
      if (this.pescado) {
        for (const c of this.cosas) {
          if (c.tipo !== 'malo' || c.fuera) continue;
          if (Phaser.Math.Distance.Between(c.s.x, c.s.y, this.pescado.s.x, this.pescado.s.y) < c.alto * 0.6) {
            const p = this.pescado; this.pescado = null; p.fuera = true;
            this.burbujas(p.s.x, p.s.y, 0xffffff); p.s.destroy();
            this.perderCarnada('¡Un pez malo se comió tu pez y la lombriz!');
            break;
          }
        }
      }
    }

    enganchar(c) {
      this.pescado = c; c.enLuz = false;
      this.tweens.killTweensOf(c.s);
      c.s.scaleX = c.base * (c.mira === 1 ? 1 : -1);
      Ovi.sonar('salto'); Ovi.vibrar('suave');
      this.burbujas(c.s.x, c.s.y, 0xffffff);
    }

    // Suelta el pez enganchado, que se escapa.
    soltar() {
      const c = this.pescado;
      if (!c) return;
      this.pescado = null;
      c.s.setRotation(0); c.dir = Math.random() < 0.5 ? 1 : -1; this.orientar(c, false);
      c.vObj = c.vBase * 2.5; c.y0 = c.s.y; c.yObj = c.s.y; c.decide = 1;
    }

    // Hilo cortado: un ratito sin anzuelo, y la lombriz se pierde.
    cortar(aviso) {
      this.soltar();
      this.cortada = 1.1;
      this.cameras.main.shake(180, 0.005);
      this.perderCarnada(aviso);
    }

    herir(aviso) {
      this.inmune = 1.2;
      this.corazones--;
      Ovi.sonar('herida'); Ovi.vibrar('golpe'); Ovi.aviso(aviso, 1.5);
      this.cameras.main.flash(160, 255, 236, 120);
      if (this.corazones <= 0) this.terminar(false);
    }

    // El pez llegó arriba: a la barca.
    sacar() {
      const c = this.pescado;
      this.pescado = null; c.fuera = true;
      const vale = c.tipo === 'pez_dorado' ? 2 : (c.tipo === 'pez_grande' ? 2 : 1);
      this.juntados += vale;
      Ovi.sumar(c.tipo);
      Ovi.sonar(c.tipo === 'pez' ? 'espiga' : 'perfecto');
      if (c.tipo !== 'pez') Ovi.vibrar('fuerte');
      this.puntito(c.s.x, c.s.y, c.tipo);
      this.tweens.add({
        targets: c.s, x: this.barcaX, y: this.aguaY - this.bh * 0.2, scaleX: c.s.scaleX * 0.5, scaleY: c.s.scaleY * 0.5,
        rotation: 0, duration: 450, ease: 'Sine.In', onComplete: () => c.s.destroy(),
      });
      this.feliz();
      if (this.juntados >= meta()) this.time.delayedCall(500, () => this.terminar(true));
    }

    feliz() {
      const q = this.cabezaQuien;
      const k = A('juegos/lado/' + q + '-cabeza-feliz.png');
      if (!this.textures.exists(k)) return;
      const w = this.cabeza.displayWidth, h = this.cabeza.displayHeight;
      this.cabeza.setTexture(k).setDisplaySize(w, h);
      if (this.felizT) this.felizT.remove();
      this.felizT = this.time.delayedCall(900, () => this.cabeza.setTexture(A('juegos/lado/' + q + '-cabeza.png')).setDisplaySize(w, h));
    }

    dibujarLinea() {
      const g = this.linea; g.clear();
      const p = this.punta();
      // «¡Sin carnada!» sobre la ovejita hasta que suba el hilo.
      this.cartel.setVisible(!!this.jugando && !this.carnada && this.carnadas > 0)
        .setPosition(this.barcaX, this.aguaY - this.bh * 1.25 + Math.sin(this.reloj * 5) * 3);
      if (this.cortada > 0) { // el hilo cortado cuelga
        g.lineStyle(2, 0xffffff, 0.8);
        g.lineBetween(p.x, p.y, p.x + 4, p.y + this.bh * 0.3);
        this.anzuelo.setVisible(false); this.boya.setVisible(false); this.lombriz.setVisible(false);
        return;
      }
      this.anzuelo.setVisible(true).setPosition(this.hx, this.hy);
      // La boya flota en la superficie cuando el anzuelo está en el agua.
      const enAgua = this.hy > this.aguaY + 4;
      const by = enAgua ? this.aguaY + Math.sin(this.reloj * 3) * 2 + (this.pescado ? Math.sin(this.reloj * 18) * 3 : 0) : this.hy - this.u * 0.06;
      const bx = enAgua ? this.hx : this.hx;
      this.boya.setVisible(true).setPosition(bx, by);
      g.lineStyle(2, 0xffffff, 0.85);
      g.lineBetween(p.x, p.y, bx, by - this.boya.displayHeight * 0.4);
      g.lineBetween(bx, by + this.boya.displayHeight * 0.4, this.hx, this.hy);
      // La carnada: la lombriz en el anzuelo, retorciéndose.
      const conLombriz = this.carnada && !this.pescado;
      this.lombriz.setVisible(conLombriz);
      if (conLombriz) {
        this.lombriz.setPosition(this.hx, this.hy + this.anzuelo.displayHeight * 0.55)
          .setRotation(Math.sin(this.reloj * 7) * 0.35);
      }
    }

    puntito(x, y, tipo) {
      const p = (Ovi.datos.puntos || {})[tipo] ?? ({ pez: 10, pez_grande: 30, pez_dorado: 60, espiga: 10, talento: 50 })[tipo];
      if (!p) return;
      const t = this.add.text(x, y, '+' + p, Ovi.letra({ fontFamily: 'Fredoka, system-ui', fontSize: '22px', fontStyle: '900', color: '#fff', stroke: '#2E2A28', strokeThickness: 5 })).setOrigin(0.5).setDepth(13);
      this.tweens.add({ targets: t, y: y - 50, alpha: 0, duration: 800, onComplete: () => t.destroy() });
      this.burbujas(x, y, 0xffffff);
    }

    burbujas(x, y, color) {
      for (let i = 0; i < 8; i++) {
        const b = this.add.circle(x, y, Phaser.Math.Between(3, 7), color, 0.8).setDepth(12);
        this.tweens.add({ targets: b, x: x + Phaser.Math.Between(-40, 40), y: y - Phaser.Math.Between(20, 70), alpha: 0, duration: 700, onComplete: () => b.destroy() });
      }
    }

    pintarTablero() {
      const s = Math.ceil(this.tiempo);
      Ovi.tablero(Ovi.corazones(this.corazones) + Ovi.dato(F('payaso'), this.juntados + ' / ' + meta()) + Ovi.dato(LOMBRIZ, 'x' + this.carnadas) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')) +
        Ovi.dato('reloj', Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0')));
    }

    // Fin: llenó la barca, o se acabaron el tiempo, los corazones o las
    // lombrices. Estrellas por lo rápido que llenó la barca.
    terminar(gano, motivo) {
      if (!this.jugando) return;
      this.jugando = false; this.mover = 0; this.bajando = false;
      this.soltar();
      this.cartel.setVisible(false);
      Ovi.sonar(gano ? 'ganar' : 'perder');
      const usado = Math.round(SEGUNDOS - this.tiempo);
      const estrellas = gano ? (usado <= RAPIDO3 ? 3 : (usado <= RAPIDO2 ? 2 : 1)) : (this.juntados >= meta() * 0.6 ? 1 : 0);
      const cuenta = Math.min(this.juntados, meta()) + ' de ' + meta() + ' peces';
      const porque = motivo === 'carnadas' ? 'Sin lombrices: ' : (this.corazones <= 0 ? 'Se acabó la pesca: ' : 'Se acabó el tiempo: ');
      const texto = gano ? '¡La barca está llena!' : (estrellas ? '¡Casi! ' + cuenta : porque + cuenta);
      Ovi.aviso(texto, 2.5);
      this.time.delayedCall(1500, () => Ovi.fin({ gano, estrellas, espigas: this.espigas, talentos: this.talentos, titulo: texto, datos: { peces: this.juntados },
        desglose: [
          [F('payaso'), 'Peces: ' + Math.min(this.juntados, meta()) + ' de ' + meta(), gano],
          ['reloj', gano ? 'Tiempo: ' + usado + ' s (★★★ hasta ' + RAPIDO3 + ' s, ★★ hasta ' + RAPIDO2 + ' s)' : 'Sin llenar la barca: ★ con ' + Math.ceil(meta() * 0.6) + ' peces', gano && usado <= RAPIDO3],
          [LOMBRIZ, 'Lombrices que te quedaron: ' + this.carnadas, this.carnadas > 0],
        ],
        consejo: gano ? '¡Mejora tu tiempo para ganar más estrellas! Pesca abajo: los grandes valen por dos.' : 'Cuida tus lombrices: esquiva peces malos, cangrejos y piedras.' }));
    }
  }

  Ovi.phaser({ backgroundColor: '#52B2E4', scene: [Pesca] });
  // Para probar desde afuera.
  window.oviPrueba = { escena: () => escena };
})();
