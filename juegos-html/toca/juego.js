'use strict';
// =====================================================================
// Toca — «los zorritos que echan a perder las viñas» (Cantares 2:15).
// Asoman zorritos por los pozos: tocarlos los espanta (+1). Si asoma una
// oveja no hay que tocarla (−1). Cada vez asoman más rápido. Termina al
// llegar a la meta o al acabarse el tiempo. Estrellas: meta cumplida ★★★,
// 60 % ★★, 30 % ★. Todo se cambia desde el servidor (games.config.web.toca):
// metas, segundos, cuánto quedan afuera, cada cuánto asoman y qué parte
// son ovejas, por edad (3 a 6, 7 a 11, jóvenes, adultos).
// =====================================================================
(() => {
  const R = Ovi.R;
  Ovi.pesos({ zorro: 10, completa: 100 });

  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  const ajustes = () => (Ovi.datos.ajustes || {}).toca || {};
  // Un valor por edad: el del servidor si lo hay, si no el de siempre.
  const porEdad = (clave, defecto) => {
    const v = ajustes()[clave];
    const x = Array.isArray(v) ? Number(v[edad()]) : NaN;
    return Number.isFinite(x) && x > 0 ? x : defecto[edad()];
  };
  const meta = () => porEdad('metas', [12, 15, 18, 22]);
  const segundos = () => porEdad('segundos', [35, 35, 40, 40]);
  const quedaAfuera = () => porEdad('quedan', [1.6, 1.3, 1.05, 0.9]);
  const cadaCuanto = () => porEdad('cada', [0.9, 0.75, 0.6, 0.5]);
  const ovejas = () => porEdad('ovejas', [0.15, 0.25, 0.25, 0.25]);
  const pozos = () => (edad() === 0 ? 6 : 9);
  const estrellasDe = (puntaje) => {
    const r = puntaje / meta();
    return r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.3 ? 1 : 0));
  };

  function presentacion() {
    return {
      titulo: 'Toca',
      referencia: 'Cantares 2:15',
      historia: 'Los zorritos echan a perder las viñas. ¡Espántalos antes de que se acabe el tiempo!',
      consejos: [
        ['toque', 'Toca cada zorrito que asome por un pozo.'],
        ['alerta', 'Si asoma una ovejita, ¡no la toques! Resta un punto.'],
        ['reloj', 'Tienes ' + segundos() + ' segundos y hay que espantar ' + meta() + ' zorritos.'],
        ['estrella', '{e3} la meta completa · {e2} el 60 % · {e1} el 30 %.'],
      ],
      dibujo: 'assets/juegos/animales/zorro.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Toca extends Phaser.Scene {
    constructor() { super('toca'); }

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
      this.fondo = this.add.graphics().setDepth(0);
      this.barra = this.add.graphics().setDepth(5);
      this.huecos = [];
      this.pintarFondo();
      this.scale.on('resize', () => { this.pintarFondo(); if (this.huecos.length) this.ubicar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    pintarFondo() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.fondo.clear();
      Ovi.degrade(this.fondo, 0, 0, W, H, 0xC5E1A5, 0x8BC34A);
    }

    empezar() {
      for (const h of this.huecos) h.cont.destroy();
      this.huecos = [];
      const n = pozos();
      for (let i = 0; i < n; i++) this.huecos.push(this.hueco(i));
      this.puntaje = 0;
      this.pasado = 0;
      this.proximo = 0.6;
      this.fin = false;
      this.total = segundos();
      this.inicio = Date.now();
      this.ubicar();
      this.tablero();
      this.jugando = true;
    }

    hueco(i) {
      const cont = this.add.container(0, 0).setDepth(2);
      const tierra = this.add.graphics();
      const uvas = this.add.image(0, 0, 'assets/juegos/comida/uvas.png');
      const bicho = this.add.image(0, 0, 'assets/juegos/animales/zorro.png').setVisible(false);
      cont.add([tierra, bicho, uvas]);
      cont.setInteractive(new Phaser.Geom.Rectangle(0, 0, 10, 10), Phaser.Geom.Rectangle.Contains);
      const h = { cont, tierra, uvas, bicho, zorro: true, resta: 0, golpe: false, i };
      cont.on('pointerdown', () => this.tocar(h));
      return h;
    }

    ubicar() {
      const n = this.huecos.length, cols = 3, filas = Math.ceil(n / cols);
      const W = this.W, H = this.H, arriba = 74, margen = 14, gap = 12;
      const lado = Math.min((W - margen * 2 - gap * (cols - 1)) / cols, (H - arriba - margen - gap * (filas - 1)) / filas);
      const ancho = lado * cols + gap * (cols - 1), alto = lado * filas + gap * (filas - 1);
      const x0 = (W - ancho) / 2, y0 = arriba + (H - arriba - margen - alto) / 2;
      this.lado = lado;
      this.huecos.forEach((h, i) => {
        const c = i % cols, f = Math.floor(i / cols);
        h.cont.setPosition(x0 + c * (lado + gap), y0 + f * (lado + gap));
        h.cont.setSize(lado, lado);
        h.cont.input.hitArea.setTo(0, 0, lado, lado);
        h.tierra.clear();
        h.tierra.fillStyle(0x5D4037, 1);
        h.tierra.fillEllipse(lado / 2, lado * 0.82, lado * 0.84, lado * 0.26);
        h.tierra.lineStyle(3, 0x3E2723, 1);
        h.tierra.strokeEllipse(lado / 2, lado * 0.82, lado * 0.84, lado * 0.26);
        h.uvas.setDisplaySize(lado * 0.26, lado * 0.26).setPosition(lado * 0.14, lado * 0.14);
        this.ponerBicho(h);
      });
    }

    ponerBicho(h) {
      const l = this.lado, t = this.textures.get(h.bicho.texture.key).getSourceImage();
      const m = l * 0.7, s = Math.min(m / t.width, m / t.height);
      h.bicho.setDisplaySize(t.width * s, t.height * s).setPosition(l / 2, l * 0.78 - (t.height * s) / 2 + (h.sube || 0));
    }

    asomar() {
      const libres = this.huecos.filter((h) => !h.afuera);
      if (!libres.length) return;
      const h = libres[Math.floor(Ovi.azar() * libres.length)];
      h.afuera = true;
      h.golpe = false;
      h.zorro = Ovi.azar() > ovejas();
      h.resta = quedaAfuera() * (1 - 0.45 * this.ritmo());
      h.bicho.setTexture(h.zorro ? 'assets/juegos/animales/zorro.png' : 'assets/juegos/animales/oveja.png').setVisible(true).setAngle(0).setAlpha(0);
      h.sube = this.lado * 0.5;
      this.ponerBicho(h);
      this.tweens.add({ targets: h, sube: 0, duration: 150, ease: 'Sine.Out', onUpdate: () => this.ponerBicho(h) });
      this.tweens.add({ targets: h.bicho, alpha: 1, duration: 150 });
    }

    ocultar(h) {
      h.afuera = false;
      this.tweens.add({ targets: h.bicho, alpha: 0, duration: 120, onComplete: () => { if (!h.afuera) h.bicho.setVisible(false); } });
    }

    ritmo() { return Math.max(0, Math.min(1, this.pasado / this.total)); }

    tocar(h) {
      if (!this.jugando || this.fin || !h.afuera || h.golpe) return;
      h.golpe = true;
      h.resta = 0.3;
      h.bicho.setAngle(28);
      if (h.zorro) { this.puntaje++; Ovi.sumar('zorro'); Ovi.sonar('acierto'); Ovi.vibrar('suave'); }
      else { this.puntaje = Math.max(0, this.puntaje - 1); Ovi.sonar('error'); Ovi.vibrar('golpe'); }
      this.tablero();
      if (this.puntaje >= meta()) this.terminar();
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = dms / 1000;
      this.pasado += dt;
      for (const h of this.huecos) {
        if (!h.afuera) continue;
        h.resta -= dt;
        if (h.resta <= 0) this.ocultar(h);
      }
      this.proximo -= dt;
      if (this.proximo <= 0) {
        this.asomar();
        this.proximo = cadaCuanto() * (1 - 0.5 * this.ritmo());
      }
      const g = this.barra; g.clear();
      const W = this.W, k = Math.max(0, 1 - this.pasado / this.total);
      g.fillStyle(0xFFFFFF, 0.85); g.fillRoundedRect(16, 50, W - 32, 12, 6);
      g.fillStyle(k > 0.25 ? 0x43A047 : 0xE53935, 1); g.fillRoundedRect(16, 50, (W - 32) * k, 12, 6);
      g.lineStyle(2, 0x2E2A28, 1); g.strokeRoundedRect(16, 50, W - 32, 12, 6);
      this.tablero();
      if (this.pasado >= this.total) this.terminar();
    }

    tablero() {
      const resta = Math.max(0, Math.ceil(this.total - this.pasado));
      Ovi.tablero(Ovi.dato('estrella', this.puntaje + ' / ' + meta()) + Ovi.dato('reloj', resta + ' s') + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      const estrellas = estrellasDe(this.puntaje);
      const ms = Date.now() - this.inicio;
      if (estrellas === 3) Ovi.sumar('completa');
      const texto = Ovi.textoFin(estrellas, ['Se acabó el tiempo', '¡Bien! Espantaste ' + this.puntaje, '¡Muy bien! Espantaste ' + this.puntaje, '¡Las viñas quedaron a salvo!']);
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.6);
      this.time.delayedCall(900, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, espigas: 0, talentos: 0, titulo: texto, datos: { zorros: this.puntaje },
          marca: { ms, extra: this.puntaje, completo: estrellas === 3, datos: { zorros: this.puntaje } },
          consejo: estrellas === 3 ? '¡Sin una sola ovejita tocada de más!' : '¡Toca solo a los zorritos!' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#8BC34A', scene: [Toca] });
  window.oviPrueba = { escena: () => escena };
})();
