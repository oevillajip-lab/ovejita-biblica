'use strict';
// =====================================================================
// La pesca milagrosa (Lucas 5:1-11) — juego Phaser sobre la base Ovi.
// La ovejita mueve la barca; mantener el botón baja la red y soltarlo la
// sube: junta lo que toca. Las piedras del fondo la rompen. Donde brilla
// la luz («echen la red a la derecha») la red sale llena.
// =====================================================================
(() => {
  const R = Ovi.R;
  const A = (k) => 'assets/' + k;
  const PECES = ['pez-amarillo', 'pez-azul', 'pez-naranja', 'pez-plateado', 'pez-rosado', 'pez-verde'];
  Ovi.pesos({ pez: 10, pez_grande: 30, red_llena: 100, cangrejo: 20, espiga: 10, talento: 50 });

  const nivel = () => Math.max(1, Ovi.datos.nivel | 0);
  const meta = () => Math.min(40, 8 + 2 * (nivel() - 1));

  function presentacion() {
    return {
      titulo: 'La pesca milagrosa',
      referencia: 'Lucas 5:1-11',
      historia: 'Pedro pescó toda la noche y no sacó nada. Jesús le dijo: «Echen la red otra vez». ¡Se llenó tanto que casi se rompe! Ayuda a la ovejita a juntar ' + meta() + ' peces.',
      consejos: [
        ['↔', 'Mueve la barca con las flechas ← →.'],
        ['⤓', 'Mantén el botón verde para bajar la red; suéltalo para subirla.'],
        ['✨', 'Donde brilla la luz, ¡la red sale llena!'],
        ['🪨', 'Cuidado con las piedras del fondo: rompen la red.'],
      ],
      fondo: A('juegos/fondos/carrera-galilea.webp'),
      dibujo: A('juegos/mar/red-llena.png'),
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Pesca extends Phaser.Scene {
    constructor() { super('pesca'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      this.load.on('progress', (p) => Ovi.carga(p));
      this.load.on('loaderror', (f) => Ovi.enviar({ tipo: 'error', mensaje: 'no cargó ' + f.key }));
    }

    create() {
      escena = this;
      this.texturaEspiga();
      this.jugando = false;
      this.cameras.main.setBackgroundColor('#52B2E4');
      this.armar();
      this.scale.on('resize', () => this.armar());
      Ovi.controles({
        izq: (si) => { this.mover = si ? -1 : (this.mover === -1 ? 0 : this.mover); },
        der: (si) => { this.mover = si ? 1 : (this.mover === 1 ? 0 : this.mover); },
        accion: (si) => { this.bajando = si; if (si) this.tirarRed(); },
        accionIcono: '⤓',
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

    // El escenario (se rehace si cambia el tamaño de la pantalla).
    armar() {
      const W = this.scale.width, H = this.scale.height;
      this.W = W; this.H = H;
      this.aguaY = H * 0.36;
      this.fondoY = H - 28;
      if (this.capaFija) this.capaFija.destroy(true);
      const capa = this.add.container(0, 0).setDepth(0);
      this.capaFija = capa;
      // Cielo y la Galilea a lo lejos.
      const cielo = this.add.graphics();
      cielo.fillGradientStyle(0x52B2E4, 0x52B2E4, 0xCDEEFF, 0xCDEEFF, 1);
      cielo.fillRect(0, 0, W, this.aguaY);
      capa.add(cielo);
      const fk = A('juegos/fondos/carrera-galilea.webp');
      if (this.textures.exists(fk)) {
        const src = this.textures.get(fk).getSourceImage();
        const alto = this.aguaY * 1.55, ancho = alto * src.width / src.height;
        for (let x = 0; x < W; x += ancho) capa.add(this.add.image(x, this.aguaY * 1.12, fk).setOrigin(0, 1).setDisplaySize(ancho + 1, alto));
      }
      // Agua.
      const agua = this.add.graphics();
      agua.fillGradientStyle(0x4DB6EA, 0x4DB6EA, 0x0E4C80, 0x0E4C80, 1);
      agua.fillRect(0, this.aguaY, W, H - this.aguaY);
      capa.add(agua);
      // Fondo de arena con conchas y estrellas de mar.
      const arena = this.add.graphics();
      arena.fillStyle(0xE8C98F, 1);
      arena.beginPath(); arena.moveTo(0, H);
      for (let x = 0; x <= W; x += 20) arena.lineTo(x, this.fondoY + 6 * Math.sin(x * 0.03));
      arena.lineTo(W, H); arena.closePath(); arena.fillPath();
      capa.add(arena);
      for (let i = 0; i < Math.ceil(W / 160); i++) {
        const k = A(i % 2 ? 'juegos/mar/concha.png' : 'juegos/mar/estrella-de-mar.png');
        if (this.textures.exists(k)) capa.add(this.add.image(60 + i * 160 + (i % 3) * 23, this.fondoY + 10, k).setDisplaySize(26, 22).setAlpha(0.9));
      }
      this.olas = this.olas || this.add.graphics().setDepth(4);
      this.rayos = this.rayos || this.add.graphics().setDepth(1);
      if (!this.barca) {
        this.barca = this.add.image(W / 2, 0, A('mapa/iconos/barca_galilea.webp')).setDepth(6);
        this.cabeza = this.add.image(0, 0, A('juegos/lado/ovejita-cabeza.png')).setDepth(7);
        this.cuerda = this.add.graphics().setDepth(5);
        this.red = this.add.image(0, 0, A('juegos/mar/red-vacia.png')).setDepth(5).setAngle(90).setVisible(false);
        this.luzG = this.add.graphics().setDepth(2);
      }
      const bw = Math.min(W * 0.24, H * 0.5);
      this.barca.setDisplaySize(bw, bw * 162 / 320);
      this.cabeza.setDisplaySize(bw * 0.3, bw * 0.3);
      this.red.setDisplaySize(H * 0.27, H * 0.18);
      this.barcaX = this.barcaX == null ? W / 2 : Math.min(W - bw / 2, this.barcaX);
    }

    empezar() {
      const n = nivel();
      for (const g of this.cosas || []) g.s.destroy();
      this.cosas = [];
      this.mover = 0; this.bajando = false;
      this.redY = null; this.redLlena = false; this.redSube = false; this.carga = [];
      this.corazones = 3; this.juntados = 0; this.tiempo = 60; this.reloj = 0;
      this.espigas = 0; this.talentos = 0;
      this.luz = null; this.proxLuz = 6; this.vioLuz = false;
      this.velPez = 70 + 9 * n;
      this.cabeza.setTexture(A('juegos/lado/' + (Ovi.datos.personaje === 'ovejito' ? 'carnerito' : 'ovejita') + '-cabeza.png'));
      // Piedras en el fondo (más en cada nivel).
      const piedras = Math.min(7, 2 + Math.floor(n / 2));
      for (let i = 0; i < piedras; i++) {
        const x = this.W * (0.12 + 0.76 * (i + 0.5) / piedras) + Phaser.Math.Between(-30, 30);
        const s = this.add.image(x, this.fondoY + 4, A('juegos/obstaculos/piedra.png')).setOrigin(0.5, 1).setDepth(3);
        s.setDisplaySize(this.H * 0.12, this.H * 0.1);
        this.cosas.push({ tipo: 'piedra', s, r: this.H * 0.05 });
      }
      this.jugando = true;
      this.pintarTablero();
      Ovi.aviso('¡Junta ' + meta() + ' peces!', 2.2);
    }

    tirarRed() {
      if (!this.jugando || this.redY != null) return;
      this.redY = this.aguaY - 10; this.redSube = false; this.redLlena = false; this.carga = [];
      this.redX = this.barcaX + this.barca.displayWidth * 0.18;
      this.red.setTexture(A('juegos/mar/red-vacia.png')).setVisible(true);
      Ovi.sonar('salto');
    }

    nuevoPez() {
      const grande = Math.random() < 0.12;
      const izq = Math.random() < 0.5;
      const k = A(grande ? 'juegos/mar/gran-pez.png' : 'juegos/mar/' + Phaser.Utils.Array.GetRandom(PECES) + '.png');
      const alto = this.H * (grande ? 0.15 : 0.085);
      const y = Phaser.Math.Between(this.aguaY + alto, this.fondoY - alto - 20);
      const s = this.add.image(izq ? -60 : this.W + 60, y, k).setDepth(3);
      s.setDisplaySize(alto * 1.4, alto);
      s.setFlipX(izq ? false : true); // los dibujos miran a la derecha
      const v = (this.velPez + Math.random() * 40) * (grande ? 0.6 : 1) * (izq ? 1 : -1);
      this.cosas.push({ tipo: grande ? 'pez_grande' : 'pez', s, v, fase: Math.random() * 6, r: alto * 0.55, y0: y });
    }

    nuevaCosa() {
      const r = Math.random();
      if (r < 0.35) { // cangrejo que camina por el fondo
        const izq = Math.random() < 0.5;
        const s = this.add.image(izq ? -30 : this.W + 30, this.fondoY, A('juegos/mar/cangrejo.png')).setOrigin(0.5, 1).setDepth(3);
        s.setDisplaySize(this.H * 0.1, this.H * 0.08);
        this.cosas.push({ tipo: 'cangrejo', s, v: (izq ? 1 : -1) * 45, r: this.H * 0.05, fase: 0 });
      } else { // espiga (o un talento, muy de vez en cuando) que flota
        const talento = Math.random() < 0.12;
        const y = Phaser.Math.Between(this.aguaY + 40, this.fondoY - 60);
        const s = talento
          ? this.add.circle(-20, y, this.H * 0.03, 0xFFC93C).setStrokeStyle(3, 0x2E2A28).setDepth(3)
          : this.add.image(-20, y, 'espiga').setDisplaySize(this.H * 0.07, this.H * 0.07).setDepth(3);
        this.cosas.push({ tipo: talento ? 'talento' : 'espiga', s, v: 55, r: this.H * 0.04, fase: Math.random() * 6, y0: y });
      }
    }

    update(t, dms) {
      const dt = Math.min(0.05, dms / 1000);
      this.reloj = (this.reloj || 0) + dt;
      this.dibujarAgua();
      this.moverBarca(dt);
      if (!this.jugando) return;
      this.tiempo -= dt;
      if (this.tiempo <= 0) { this.tiempo = 0; return this.terminar(this.juntados >= meta()); }
      if (Math.random() < dt * (1.3 + nivel() * 0.06)) this.nuevoPez();
      if (Math.random() < dt * 0.3) this.nuevaCosa();
      this.luzMilagro(dt);
      this.moverCosas(dt);
      this.moverRed(dt);
      this.pintarTablero();
    }

    dibujarAgua() {
      const o = this.olas, W = this.W, y0 = this.aguaY, t = this.reloj || 0;
      o.clear();
      o.lineStyle(3, 0xffffff, 0.5);
      o.beginPath();
      for (let x = 0; x <= W; x += 10) { const y = y0 + 4 * Math.sin(x * 0.04 + t * 2.2); if (x) o.lineTo(x, y); else o.moveTo(x, y); }
      o.strokePath();
      o.lineStyle(2, 0xffffff, 0.18);
      for (let f = 1; f < 5; f++) {
        o.beginPath();
        const yy = y0 + f * (this.fondoY - y0) / 5;
        for (let x = 0; x <= W; x += 14) { const y = yy + 3 * Math.sin(x * 0.05 + t * 1.6 + f); if (x) o.lineTo(x, y); else o.moveTo(x, y); }
        o.strokePath();
      }
      // Rayos de sol que entran al agua.
      const r = this.rayos; r.clear();
      for (let i = 0; i < 4; i++) {
        const x = (W * (0.15 + i * 0.25) + Math.sin(t * 0.4 + i) * 30);
        r.fillStyle(0xffffff, 0.06);
        r.fillTriangle(x - 20, y0, x + 20, y0, x + 70, this.fondoY);
      }
    }

    moverBarca(dt) {
      const bw = this.barca.displayWidth;
      if (this.jugando && this.redY == null) this.barcaX = Phaser.Math.Clamp(this.barcaX + (this.mover || 0) * this.W * 0.42 * dt, bw / 2, this.W - bw / 2);
      const y = this.aguaY - this.barca.displayHeight * 0.32 + Math.sin((this.reloj || 0) * 2) * 3;
      this.barca.setPosition(this.barcaX, y).setRotation(Math.sin((this.reloj || 0) * 1.6) * 0.03);
      this.cabeza.setPosition(this.barcaX - bw * 0.05, y - this.barca.displayHeight * 0.42);
    }

    luzMilagro(dt) {
      const g = this.luzG; g.clear();
      if (!this.luz) {
        this.proxLuz -= dt;
        if (this.proxLuz <= 0) {
          this.luz = { x: Phaser.Math.Between(this.W * 0.15, this.W * 0.85), t: 6 };
          if (!this.vioLuz) { this.vioLuz = true; Ovi.aviso('¡Echen la red donde brilla!', 2.2); }
        }
        return;
      }
      this.luz.t -= dt;
      if (this.luz.t <= 0) { this.luz = null; this.proxLuz = Phaser.Math.Between(8, 13); return; }
      const a = 0.25 + 0.15 * Math.sin(this.reloj * 6);
      g.fillStyle(0xFFF3A0, a);
      g.fillRect(this.luz.x - 45, this.aguaY, 90, this.fondoY - this.aguaY);
      g.fillStyle(0xFFF3A0, a + 0.2);
      g.fillEllipse(this.luz.x, this.aguaY + 4, 120, 18);
    }

    moverCosas(dt) {
      for (const c of this.cosas) {
        if (c.fuera || c.tipo === 'piedra') continue;
        c.fase = (c.fase || 0) + dt;
        c.s.x += c.v * dt;
        if (c.tipo === 'pez' || c.tipo === 'pez_grande') {
          c.s.y = c.y0 + Math.sin(c.fase * 2.5) * 8;
          c.s.setRotation(Math.sin(c.fase * 2.5) * 0.08 * Math.sign(c.v));
        } else if (c.tipo === 'espiga' || c.tipo === 'talento') {
          c.s.y = c.y0 + Math.sin(c.fase * 2) * 6;
        } else if (c.tipo === 'cangrejo') {
          c.s.setScale(c.s.scaleX, c.s.scaleY).setRotation(Math.sin(c.fase * 10) * 0.06);
        }
        if (c.s.x < -90 || c.s.x > this.W + 90) { c.fuera = true; c.s.destroy(); }
      }
      this.cosas = this.cosas.filter((c) => !c.fuera);
    }

    moverRed(dt) {
      if (this.redY == null) { this.red.setVisible(false); this.cuerda.clear(); return; }
      const fondo = this.fondoY - this.red.displayHeight * 0.5;
      if (!this.redSube && this.bajando && this.redY < fondo) this.redY += this.H * 0.75 * dt;
      else this.redSube = true;
      if (this.redSube) this.redY -= this.H * 0.95 * dt;
      // La luz: la red sale llena.
      if (this.luz && !this.redLlena && Math.abs(this.redX - this.luz.x) < 55 && this.redY > this.aguaY + 30) {
        this.redLlena = true; this.luz = null; this.proxLuz = Phaser.Math.Between(9, 14);
        this.juntados += 8; Ovi.sumar('red_llena'); Ovi.sonar('perfecto'); Ovi.vibrar('fuerte');
        Ovi.aviso('¡La red se llenó!', 1.8);
        this.red.setTexture(A('juegos/mar/red-llena.png'));
        this.burbujas(this.redX, this.redY, 0xFFF3A0);
      }
      // Lo que toca la red.
      const rr = this.red.displayWidth * 0.32;
      for (const c of this.cosas) {
        if (c.fuera) continue;
        const d = Phaser.Math.Distance.Between(this.redX, this.redY, c.s.x, c.s.y - (c.tipo === 'cangrejo' || c.tipo === 'piedra' ? c.r : 0));
        if (d > rr + c.r) continue;
        if (c.tipo === 'piedra') {
          if (this.redSube) continue;
          this.corazones--; this.redSube = true; this.carga.forEach((k) => k.s.destroy()); this.carga = [];
          Ovi.sonar('herida'); Ovi.vibrar('golpe'); Ovi.aviso('¡Se rompió la red!', 1.4);
          this.cameras.main.shake(200, 0.006);
          if (this.corazones <= 0) return this.terminar(false);
          continue;
        }
        c.fuera = true;
        this.carga.push(c);
        if (c.tipo === 'pez' || c.tipo === 'pez_grande') {
          this.juntados += c.tipo === 'pez_grande' ? 3 : 1;
          Ovi.sumar(c.tipo); Ovi.sonar(c.tipo === 'pez_grande' ? 'moneda' : 'espiga');
          this.red.setTexture(A('juegos/mar/red-llena.png'));
        } else if (c.tipo === 'cangrejo') { this.juntados += 1; Ovi.sumar('cangrejo'); Ovi.sonar('moneda'); }
        else if (c.tipo === 'espiga') { this.espigas++; Ovi.sumar('espiga'); Ovi.sonar('espiga'); }
        else if (c.tipo === 'talento') { this.talentos++; Ovi.sumar('talento'); Ovi.sonar('moneda'); }
        this.puntito(c.s.x, c.s.y, c.tipo);
      }
      // Lo atrapado viaja con la red.
      for (const c of this.carga) c.s.setPosition(this.redX + (c.dx = c.dx ?? Phaser.Math.Between(-12, 12)), this.redY + 6).setRotation(0);
      this.red.setPosition(this.redX, this.redY).setVisible(true);
      const cg = this.cuerda; cg.clear(); cg.lineStyle(2, 0x5D4037, 1);
      cg.lineBetween(this.barcaX + this.barca.displayWidth * 0.18, this.aguaY - 8, this.redX, this.redY - this.red.displayHeight * 0.45);
      if (this.redSube && this.redY <= this.aguaY - 6) {
        for (const c of this.carga) c.s.destroy();
        this.carga = []; this.redY = null; this.red.setVisible(false); cg.clear();
        if (this.juntados >= meta()) this.terminar(true);
      }
    }

    puntito(x, y, tipo) {
      const p = (Ovi.datos.puntos || {})[tipo] ?? ({ pez: 10, pez_grande: 30, cangrejo: 20, espiga: 10, talento: 50 })[tipo];
      if (!p) return;
      const t = this.add.text(x, y, '+' + p, { fontFamily: 'Fredoka, system-ui', fontSize: '22px', fontStyle: '900', color: '#fff', stroke: '#2E2A28', strokeThickness: 5 }).setOrigin(0.5).setDepth(9);
      this.tweens.add({ targets: t, y: y - 50, alpha: 0, duration: 800, onComplete: () => t.destroy() });
      this.burbujas(x, y, 0xffffff);
    }

    burbujas(x, y, color) {
      for (let i = 0; i < 8; i++) {
        const b = this.add.circle(x, y, Phaser.Math.Between(3, 7), color, 0.8).setDepth(8);
        this.tweens.add({ targets: b, x: x + Phaser.Math.Between(-40, 40), y: y - Phaser.Math.Between(20, 70), alpha: 0, duration: 700, onComplete: () => b.destroy() });
      }
    }

    pintarTablero() {
      const s = Math.ceil(this.tiempo);
      Ovi.tablero(
        `<span class="cor">${'❤'.repeat(Math.max(0, this.corazones))}${'♡'.repeat(Math.max(0, 3 - this.corazones))}</span>` +
        `<span>🐟 ${this.juntados} / ${meta()}</span><span>🏆 ${Ovi.puntos.toLocaleString('es')}</span>` +
        `<span>⏱ ${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}</span>`);
    }

    terminar(gano) {
      if (!this.jugando) return;
      this.jugando = false; this.mover = 0; this.bajando = false;
      Ovi.sonar(gano ? 'ganar' : 'perder');
      Ovi.aviso(gano ? '¡La barca está llena!' : (this.corazones <= 0 ? '¡Se rompieron las redes!' : '¡Se acabó el tiempo!'), 2.5);
      const estrellas = gano ? Math.max(1, this.corazones) : (this.juntados >= meta() * 0.6 ? 1 : 0);
      this.time.delayedCall(1500, () => Ovi.fin({ gano, estrellas, espigas: this.espigas, talentos: this.talentos, titulo: gano ? '¡La barca está llena!' : '¡Casi!', datos: { peces: this.juntados } }));
    }
  }

  new Phaser.Game({
    type: Phaser.CANVAS,
    parent: 'juego',
    backgroundColor: '#52B2E4',
    scale: { mode: Phaser.Scale.RESIZE, width: window.innerWidth, height: window.innerHeight },
    render: { antialias: true },
    // Dibujos como <img>: dentro de la app vienen de archivos del teléfono.
    loader: { imageLoadType: 'HTMLImageElement' },
    scene: [Pesca],
  });
  // Para probar desde afuera.
  window.oviPrueba = { escena: () => escena };
})();
