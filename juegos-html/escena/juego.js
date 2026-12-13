'use strict';
// =====================================================================
// Arma la escena — cada personaje espera como una sombra en la escena;
// hay que arrastrarlo desde la bandeja de abajo hasta su sombra. Si se
// suelta en otro lugar, vuelve a la bandeja.
// Estrellas: todos puestos en menos de la mitad del tiempo ★★★, todos puestos
// ★★, algunos ★, ninguno sin estrellas. El tiempo (90 s los más chicos, 60 s
// el resto) y las escenas salen del servidor (juegos.json → escenas_para_armar
// y games.config.web.escena).
// La parada trae: titulo, fondo, lugares [[personaje, x, y]…] (x e y de 0 a 1
// sobre el cuadro) y nombres {personaje: nombre}.
// =====================================================================
(() => {
  const R = Ovi.R;
  const ajustes = () => (Ovi.datos.ajustes || {}).escena || {};
  const num = (v, si) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : si);
  const segundos = () => num(Ovi.parada.segundos, (Ovi.datos.edad | 0) === 0 ? num(ajustes().segundos_chicos, 90) : num(ajustes().segundos, 60));
  const lugares = () => (Array.isArray(Ovi.parada.lugares) ? Ovi.parada.lugares : []);
  const nombres = () => Ovi.parada.nombres || {};
  const foto = (id) => 'assets/personajes/' + id + '.png';

  function presentacion() {
    return {
      titulo: String(Ovi.parada.titulo || 'Arma la escena'),
      referencia: '',
      historia: 'Cada personaje espera como una sombra en la escena.',
      consejos: [
        ['toque', 'Arrastra cada personaje de abajo hasta su sombra.'],
        ['alerta', 'Si lo sueltas en otro lugar, vuelve abajo.'],
        ['reloj', 'Tienes ' + segundos() + ' segundos.'],
      ],
      dibujo: lugares().length ? foto(lugares()[0][0]) : null,
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Escena extends Phaser.Scene {
    constructor() { super('escena'); }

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
      this.cosas = [];
      this.fondo = this.add.graphics().setDepth(0);
      this.barra = this.add.graphics().setDepth(5);
      this.input.on('dragstart', (p, o) => { if (o.ficha) { o.setDepth(20); this.tweens.killTweensOf(o); } });
      this.input.on('drag', (p, o, x, y) => { if (o.ficha) o.setPosition(x, y); });
      this.input.on('dragend', (p, o) => { if (o.ficha) this.soltar(o); });
      this.scale.on('resize', () => { if (this.jugando) this.armar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    empezar() {
      this.colocados = new Set();
      this.orden = lugares().map((l) => l[0]);
      for (let i = this.orden.length - 1; i > 0; i--) {
        const j = Math.floor(Ovi.azar() * (i + 1));
        [this.orden[i], this.orden[j]] = [this.orden[j], this.orden[i]];
      }
      this.pasado = 0; this.fin = false; this.inicio = Date.now();
      this.armar();
      this.jugando = true;
      this.tablero();
    }

    limpiar() { for (const c of this.cosas) c.destroy(); this.cosas = []; }

    armar() {
      this.limpiar();
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.fondo.clear();
      this.fondo.fillStyle(0xFFF6D8, 1); this.fondo.fillRect(0, 0, W, H);
      const bandeja = Math.min(130, H * 0.2), arriba = 76;
      const lado = Math.min(W - 16, H - arriba - bandeja - 8);
      this.lado = lado;
      this.x0 = (W - lado) / 2; this.y0 = arriba;
      this.bandeja = { y: this.y0 + lado + 8, alto: bandeja };
      const marco = this.add.graphics().setDepth(1); this.cosas.push(marco);
      marco.fillStyle(0xDDE8C8, 1); marco.fillRoundedRect(this.x0, this.y0, lado, lado, 18);
      const fondoKey = String(Ovi.parada.fondo || '');
      if (this.textures.exists(fondoKey)) {
        const t = this.textures.get(fondoKey).getSourceImage(), s = Math.max(lado / t.width, lado / t.height);
        const im = this.add.image(this.x0 + lado / 2, this.y0 + lado / 2, fondoKey).setDisplaySize(t.width * s, t.height * s).setAlpha(0.5).setDepth(1);
        const m = this.make.graphics({ x: 0, y: 0, add: false }); m.fillStyle(0xffffff); m.fillRoundedRect(this.x0, this.y0, lado, lado, 18);
        im.setMask(m.createGeometryMask());
        this.cosas.push(im, m);
      }
      marco.lineStyle(3, 0x5D4037, 1); marco.strokeRoundedRect(this.x0, this.y0, lado, lado, 18);
      const slot = lado * 0.24;
      this.sombras = {};
      for (const [id, x, y] of lugares()) {
        const cx = this.x0 + x * lado, cy = this.y0 + y * lado;
        const im = this.add.image(cx, cy, foto(id)).setDepth(2);
        this.ajustar(im, slot);
        if (this.colocados.has(id)) { im.setAlpha(1); }
        else { im.setTint(0x000000); im.setTintMode(Phaser.TintModes.FILL); im.setAlpha(0.35); }
        this.sombras[id] = { im, cx, cy, slot };
        this.cosas.push(im);
      }
      this.ponerBandeja();
    }

    ajustar(img, caja) {
      const t = this.textures.get(img.texture.key).getSourceImage(), s = Math.min(caja / t.width, caja / t.height);
      img.setDisplaySize(t.width * s, t.height * s);
    }

    ponerBandeja() {
      const pend = this.orden.filter((id) => !this.colocados.has(id));
      const { y, alto } = this.bandeja;
      const ancho = Math.min(86, (this.W - 20) / Math.max(1, pend.length) - 8);
      const total = pend.length * (ancho + 8) - 8;
      const fondo = this.add.graphics().setDepth(1); this.cosas.push(fondo);
      fondo.fillStyle(0xFFFFFF, 0.5); fondo.fillRoundedRect(8, y, this.W - 16, alto, 14);
      pend.forEach((id, i) => {
        const cx = (this.W - total) / 2 + i * (ancho + 8) + ancho / 2, cy = y + alto / 2 - 6;
        const c = this.add.container(cx, cy).setDepth(10);
        const caja = this.add.graphics();
        caja.fillStyle(0xFFFFFF, 1); caja.fillRoundedRect(-ancho / 2, -alto / 2 + 4, ancho, alto - 8, 14);
        caja.lineStyle(2, 0x5D4037, 1); caja.strokeRoundedRect(-ancho / 2, -alto / 2 + 4, ancho, alto - 8, 14);
        const im = this.add.image(0, -8, foto(id));
        this.ajustar(im, Math.min(ancho - 10, alto - 36));
        const nom = this.add.text(0, alto / 2 - 18, String(nombres()[id] || id), Ovi.letra({ fontSize: '11px', fontStyle: 'bold', color: '#3E2723' })).setOrigin(0.5);
        if (nom.width > ancho - 6) nom.setScale((ancho - 6) / nom.width);
        c.add([caja, im, nom]);
        c.setSize(ancho, alto - 8);
        c.setInteractive({ draggable: true, useHandCursor: true });
        c.ficha = id; c.casa = { x: cx, y: cy };
        this.cosas.push(c);
      });
    }

    soltar(o) {
      const s = this.sombras[o.ficha];
      const cerca = s && Math.abs(o.x - s.cx) < s.slot * 0.65 && Math.abs(o.y - s.cy) < s.slot * 0.65;
      if (cerca && this.jugando && !this.fin) {
        this.colocados.add(o.ficha);
        Ovi.sonar('premio'); Ovi.vibrar('suave');
        this.armar();
        const im = this.sombras[o.ficha].im;
        im.clearTint(); im.setTintMode(Phaser.TintModes.MULTIPLY); im.setAlpha(1); im.setScale(im.scaleX * 0.5, im.scaleY * 0.5);
        this.tweens.add({ targets: im, scaleX: im.scaleX * 2, scaleY: im.scaleY * 2, duration: 400, ease: 'Back.easeOut' });
        this.tablero();
        if (this.colocados.size === lugares().length) this.terminar();
      } else {
        Ovi.sonar('tuf');
        o.setDepth(10);
        this.tweens.add({ targets: o, x: o.casa.x, y: o.casa.y, duration: 220, ease: 'Quad.easeOut' });
      }
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      this.pasado += Math.min(0.05, dms / 1000);
      const g = this.barra; g.clear();
      const W = this.W, k = Math.max(0, 1 - this.pasado / segundos());
      g.fillStyle(0xFFFFFF, 0.85); g.fillRoundedRect(16, 50, W - 32, 12, 6);
      g.fillStyle(k > 0.25 ? 0x43A047 : 0xE53935, 1); g.fillRoundedRect(16, 50, (W - 32) * k, 12, 6);
      g.lineStyle(2, 0x2E2A28, 1); g.strokeRoundedRect(16, 50, W - 32, 12, 6);
      this.tablero();
      if (this.pasado >= segundos()) this.terminar();
    }

    tablero() {
      const resta = Math.max(0, Math.ceil(segundos() - this.pasado));
      Ovi.tablero('<span>' + String(Ovi.parada.titulo || '') + '</span>' + Ovi.dato('estrella', this.colocados.size + ' / ' + lugares().length) + Ovi.dato('reloj', resta + ' s'));
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      const todos = this.colocados.size === lugares().length;
      const estrellas = !todos ? (this.colocados.size === 0 ? 0 : 1) : (this.pasado / segundos() < 0.5 ? 3 : 2);
      const texto = Ovi.textoFin(estrellas, ['Se acabó el tiempo', '¡Bien! Pusiste ' + this.colocados.size, '¡Muy bien, escena completa!', '¡Escena armada rapidísimo!']);
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.6);
      this.time.delayedCall(900, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, espigas: 0, talentos: 0, titulo: texto, datos: { puestos: this.colocados.size },
          marca: { ms: Date.now() - this.inicio, puntos: this.colocados.size, extra: 0, completo: todos, datos: { puestos: this.colocados.size } },
          consejo: 'Mira bien la forma de cada sombra.' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#FFF6D8', scene: [Escena] });
  window.oviPrueba = { escena: () => escena };
})();
