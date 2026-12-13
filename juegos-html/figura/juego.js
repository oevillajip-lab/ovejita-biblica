'use strict';
// =====================================================================
// Arma la figura (Salmo 139:13-14) — una cinta pasa piezas de personajes
// (cabeza, cuerpo, piernas) o de animales (4 tiras). Hay que tocar cuando
// la pieza correcta está en el marco amarillo. La primera pieza que se
// elige decide a quién se arma. Una pieza equivocada quita un corazón;
// cada figura completa hace la cinta más rápida.
// Son 3 figuras por partida (la segunda es de animal desde el nivel 2).
// Estrellas: las 3 sin perder corazones ★★★, las 3 ★★, alguna ★.
// Premio: 1 espiga por pieza y 1 talento por figura.
// Listas de figuras: juegos.json → figura (animales, personas).
// =====================================================================
(() => {
  const R = Ovi.R;
  const D = () => (R.datos && R.datos.figura) || {};
  const ajustes = () => (Ovi.datos.ajustes || {}).figura || {};
  const num = (v, si) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : si);
  const nivel = () => Math.max(1, Ovi.datos.nivel | 0 || 1);
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  const RONDAS = 3;
  const dificultad = () => [0.7, 0.85, 1.0, 1.12][edad()] * (1 + Math.min(nivel() - 1, 24) * 0.045);
  const CORAZONES = () => num(ajustes().corazones, 3);
  const dir = 'assets/juegos/figura/';
  const ruta = (f) => dir + (f.animal ? 'a-' : 'p-') + f.id + '.webp';

  function presentacion() {
    return {
      titulo: 'Arma la figura',
      referencia: 'Salmo 139:13-14',
      historia: 'Dios nos formó a cada uno con amor, parte por parte: «Te alabo porque soy una creación admirable». ¡Arma a los personajes de la Biblia y a los animales!',
      consejos: [
        ['toque', 'Las piezas pasan por la cinta: toca cuando la correcta esté en el marco amarillo.'],
        ['pieza', 'La primera cabeza que elijas decide a quién vas a armar.'],
        ['corazon', 'Si pones una pieza equivocada pierdes un corazón.'],
        ['reloj', 'Cada figura completa hace la cinta más rápida.'],
      ],
      dibujo: dir + 'p-noe.webp',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Figura extends Phaser.Scene {
    constructor() { super('figura'); }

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
      this.marcos = this.add.graphics().setDepth(30);
      this.input.on('pointerdown', () => this.poner());
      this.scale.on('resize', () => { if (this.jugando) this.dibujar(); });
      Ovi.controles({ a: (s) => { if (s) this.poner(); }, aTexto: 'poner' });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    get partes() { return this.animal ? 4 : 3; }
    get velocidad() { return (0.32 + 0.08 * this.hechas) * dificultad(); }

    empezar() {
      this.corazones = CORAZONES(); this.espigas = 0; this.talentos = 0; this.hechas = 0;
      this.fin = false; this.inicio = Date.now();
      this.malo = 0; this.bueno = 0;
      this.nuevaFigura();
      this.jugando = true;
      Ovi.aviso('Nivel ' + nivel(), 1.2);
    }

    nuevaFigura() {
      this.animal = nivel() >= 2 && this.hechas === 1;
      this.objetivo = null;
      this.parte = 0;
      this.puestas = new Array(this.partes).fill(null);
      this.llenarCinta();
      this.dibujar();
    }

    llenarCinta() {
      const d = D();
      const pool = (this.animal ? d.animales : d.personas).map((id) => ({ id, animal: this.animal }));
      for (let i = pool.length - 1; i > 0; i--) { const j = Math.floor(Ovi.azar() * (i + 1)); [pool[i], pool[j]] = [pool[j], pool[i]]; }
      const n = 5 + Math.min(3, Math.floor(nivel() / 2));
      const elegidas = pool.slice(0, n);
      if (this.objetivo && !elegidas.some((f) => ruta(f) === ruta(this.objetivo))) elegidas[Math.floor(Ovi.azar() * elegidas.length)] = this.objetivo;
      this.cinta = elegidas;
      this.cintaX = Ovi.azar() * elegidas.length;
    }

    centro() { const n = this.cinta.length; return ((Math.round(-this.cintaX) % n) + n) % n; }

    // Un pedazo (la parte i) de una figura, con su propio marco de textura.
    pieza(f, i, fw, fh) {
      const key = ruta(f), tex = this.textures.get(key), src = tex.getSourceImage();
      const nombre = 'p' + this.partes + '_' + i;
      if (!tex.has(nombre)) {
        if (this.animal) tex.add(nombre, 0, Math.round(src.width * i / 4), 0, Math.round(src.width / 4), src.height);
        else tex.add(nombre, 0, 0, Math.round(src.height * i / 3), src.width, Math.round(src.height / 3));
      }
      const im = this.add.image(0, 0, key, nombre).setOrigin(0, 0);
      im.setDisplaySize(this.animal ? fw / 4 : fw, this.animal ? fh : fh / 3);
      return im;
    }

    dibujar() {
      for (const c of this.cosas) c.destroy();
      this.cosas = [];
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.fondo.clear();
      Ovi.degrade(this.fondo, 0, 0, W, H, 0xFFF4DC, 0xDCEFC8);
      const top = 70, bh = H - top - 90, aspecto = this.animal ? 1.45 : 0.62;
      let fw = W * (this.animal ? 0.86 : 0.5), fh = fw / aspecto;
      if (fh > bh * 0.8) { fh = bh * 0.8; fw = fh * aspecto; }
      const left = (W - fw) / 2, ytop = top + (bh - fh) / 2;
      const pw = this.animal ? fw / 4 : fw, ph = this.animal ? fh : fh / 3;
      this.g = { left, top: ytop, fw, fh, pw, ph };
      const add = (o) => { this.cosas.push(o); return o; };
      const slot = (i) => (this.animal ? [left + i * pw, ytop] : [left, ytop + i * ph]);
      this.slot = slot;
      const tab = add(this.add.graphics().setDepth(1));
      tab.fillStyle(0xFFFFFF, 0.4); tab.fillRoundedRect(left - 6, ytop - 6, fw + 12, fh + 12, 16);
      tab.lineStyle(3, 0x8D6E63, 1); tab.strokeRoundedRect(left - 6, ytop - 6, fw + 12, fh + 12, 16);
      if (this.objetivo) {
        const t = this.textures.get(ruta(this.objetivo)).getSourceImage(), s = Math.min(fw / t.width, fh / t.height);
        const im = add(this.add.image(left + fw / 2, ytop + fh / 2, ruta(this.objetivo)).setDepth(2));
        im.setDisplaySize(t.width * s, t.height * s); im.setTint(0x000000); im.setTintMode(Phaser.TintModes.FILL); im.setAlpha(0.33);
      }
      for (let i = 0; i < this.partes; i++) if (this.puestas[i]) {
        const [x, y] = slot(i);
        const im = add(this.pieza(this.puestas[i], i, fw, fh).setPosition(x, y).setDepth(3));
        void im;
      }
      this.pintarCinta();
      this.tablero();
    }

    pintarCinta() {
      for (const c of this.cintaObjs || []) c.destroy();
      this.cintaObjs = [];
      if (this.parte >= this.partes) return;
      const { fw, fh, pw, ph } = this.g, [sx, sy] = this.slot(this.parte);
      const franja = this.add.graphics().setDepth(4); this.cintaObjs.push(franja);
      franja.fillStyle(0xFFF3D6, 0.33); franja.fillRect(0, sy - 8, this.W, ph + 16);
      const gap = pw * 1.25, n = this.cinta.length, span = n * gap, centro = this.centro();
      this.cinta.forEach((f, k) => {
        let x = sx + (k + this.cintaX) * gap;
        x = ((((x - sx + span / 2) % span) + span) % span) - span / 2 + sx;
        if (x < -pw || x > this.W + pw) return;
        const im = this.pieza(f, this.parte, fw, fh).setPosition(x, sy).setDepth(5);
        im.setAlpha(k === centro ? 1 : 0.85);
        this.cintaObjs.push(im);
      });
    }

    poner() {
      if (!this.jugando || this.fin || this.parte >= this.partes || this.destello > 0.3) return;
      const f = this.cinta[this.centro()];
      if (!this.objetivo) { this.objetivo = f; return this.bien(f); }
      if (ruta(f) === ruta(this.objetivo)) return this.bien(f);
      this.malo = 0.6;
      Ovi.sonar('tuf'); Ovi.vibrar('suave');
      this.corazones--;
      Ovi.aviso('¡Esa no es!', 0.8);
      this.tablero();
      if (this.corazones <= 0) this.terminar();
    }

    bien(f) {
      this.puestas[this.parte] = f;
      this.parte++; this.espigas++;
      this.destello = 0.5;
      Ovi.sonar('premio'); Ovi.vibrar('suave'); Ovi.sumar('pieza');
      if (this.parte >= this.partes) {
        this.hechas++; this.talentos++;
        Ovi.sumar('figura');
        Ovi.aviso('¡Figura completa!', 1.2);
        this.dibujar();
        this.time.delayedCall(1300, () => {
          if (this.fin) return;
          if (this.hechas >= RONDAS) return this.terminar();
          this.nuevaFigura();
        });
      } else {
        this.llenarCinta();
        this.dibujar();
      }
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.033, dms / 1000);
      this.malo = Math.max(0, this.malo - dt);
      this.destello = Math.max(0, (this.destello || 0) - dt);
      if (this.parte < this.partes) { this.cintaX = (this.cintaX + this.velocidad * dt) % this.cinta.length; this.pintarCinta(); }
      const g = this.marcos; g.clear();
      if (this.parte < this.partes) {
        const [sx, sy] = this.slot(this.parte), { pw, ph } = this.g;
        g.lineStyle(4, this.malo > 0 ? 0xE53935 : 0xFFD54F, 1);
        g.strokeRoundedRect(sx - 4, sy - 4, pw + 8, ph + 8, 10);
        g.lineStyle(4, this.malo > 0 ? 0xE53935 : 0x8D6E63, this.malo > 0 ? 1 : 0.6);
        g.lineBetween(0, sy - 8, this.W, sy - 8); g.lineBetween(0, sy + ph + 8, this.W, sy + ph + 8);
      }
      if (this.destello > 0) {
        const { left, top, fw, fh } = this.g;
        g.lineStyle(6, 0x66BB6A, this.destello / 0.5); g.strokeRoundedRect(left - 10, top - 10, fw + 20, fh + 20, 18);
      }
    }

    tablero() {
      Ovi.tablero(Ovi.corazones(this.corazones, CORAZONES()) + Ovi.dato('pieza', this.hechas + ' / ' + RONDAS) + '<span>Nivel ' + nivel() + '</span>');
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      const gano = this.hechas >= RONDAS;
      const estrellas = gano ? (this.corazones === CORAZONES() ? 3 : 2) : (this.hechas > 0 ? 1 : 0);
      const texto = Ovi.textoFin(estrellas, ['¡Casi!', '¡Casi! Armaste ' + this.hechas, '¡Armaste todas!', '¡Armaste todas sin errores!']);
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.4);
      this.time.delayedCall(1400, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, nivel: gano ? nivel() + 1 : nivel(), espigas: this.espigas, talentos: this.talentos, titulo: texto, datos: { figuras: this.hechas },
          marca: { ms: Date.now() - this.inicio, puntos: this.hechas, extra: this.corazones, completo: gano, datos: { figuras: this.hechas } },
          consejo: 'Espera a que la pieza esté justo en el marco amarillo.' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#FFF4DC', scene: [Figura] });
  window.oviPrueba = { escena: () => escena };
})();
