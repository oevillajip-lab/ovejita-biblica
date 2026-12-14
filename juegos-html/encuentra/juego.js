'use strict';
// =====================================================================
// ¿Dónde está la ovejita? (Lucas 2:41-52) — tres escenas llenas de cosas,
// animales y personajes; la ovejita asoma escondida detrás de algo. Hay que
// tocarla. Tocar en otro lado resta 2 segundos y deja una X roja. En los
// niveles altos también hay otras ovejas parecidas.
// Cada escena tiene su tiempo (baja con el nivel y la edad). Al final: se
// cuentan las encontradas (0 a 3) → estrellas; con las 3 sube de nivel.
// Premio: 2 espigas por encontrada y 1 talento si encuentra las 3.
// Las listas de dibujos salen del servidor (juegos.json → encuentra:
// escondites, animales, comida, personajes, fondos, ovejas).
// =====================================================================
(() => {
  const R = Ovi.R;
  const D = () => (R.datos && R.datos.encuentra) || {};
  const ajustes = () => (Ovi.datos.ajustes || {}).encuentra || {};
  const num = (v, si) => (Number.isFinite(Number(v)) ? Number(v) : si);
  const nivel = () => Math.max(1, Ovi.datos.nivel | 0 || 1);
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  const RONDAS = 3;
  const tiempo = () => Math.max(14, Math.min(34, num(ajustes().segundos, 32) - nivel() * 0.8 - edad() * 2));
  const cantidad = () => Math.min(48, 14 + nivel() * 3 + edad() * 3);
  const tamOvi = () => Math.max(0.08, Math.min(0.15, 0.15 - nivel() * 0.004 - edad() * 0.008));
  const castigo = () => num(ajustes().segundos_por_error, 2);
  const mundo = (k) => 'assets/juegos/mundo/' + k + '.png';

  function presentacion() {
    return {
      titulo: '¿Dónde está la ovejita?',
      referencia: 'Lucas 2:41-52',
      historia: 'Cuando Jesús tenía 12 años, se quedó en el templo de Jerusalén y María y José lo buscaron por todas partes. ¡Ahora tu ovejita se escondió! Búscala entre la gente, los animales y las cosas.',
      consejos: [
        ['luz', 'Busca a tu ovejita: siempre está asomando detrás de algo.'],
        ['toque', 'Tócala para encontrarla.'],
        ['reloj', 'Si tocas en otro lado, pierdes ' + castigo() + ' segundos.'],
        ['alerta', 'Cuidado: a veces hay otras ovejas parecidas.'],
      ],
      dibujo: 'assets/juegos/lado/ovejita-cabeza-feliz.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Encuentra extends Phaser.Scene {
    constructor() { super('encuentra'); }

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
      this.input.on('pointerdown', (p) => this.tocar(p));
      this.scale.on('resize', () => { if (this.jugando) this.dibujar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    pick(l) { return l[Math.floor(Ovi.azar() * l.length)]; }

    empezar() {
      this.ronda = 0; this.halladas = 0; this.fin = false; this.inicio = Date.now();
      this.nuevaEscena();
      this.jugando = true;
    }

    nuevaEscena() {
      const d = D(), n = cantidad(), tam = tamOvi();
      this.fondo = this.pick(d.fondos || []);
      this.resta = tiempo();
      this.hallada = false;
      this.fallos = [];
      const colsN = Math.ceil(Math.sqrt(n) * 0.8), rowsN = Math.ceil(n / colsN);
      const celdas = [];
      for (let r = 0; r < rowsN; r++) for (let c = 0; c < colsN; c++) celdas.push([r, c]);
      for (let i = celdas.length - 1; i > 0; i--) { const j = Math.floor(Ovi.azar() * (i + 1)); [celdas[i], celdas[j]] = [celdas[j], celdas[i]]; }
      const trampas = nivel() >= 3 ? Math.min(4, Math.floor(nivel() / 3)) : 0;
      this.items = [];
      for (let i = 0; i < n && i < celdas.length; i++) {
        const [r, c] = celdas[i];
        const x = (c + 0.5 + (Ovi.azar() - 0.5) * 0.7) / colsN;
        const y = 0.08 + (r + 0.5 + (Ovi.azar() - 0.5) * 0.6) / rowsN * 0.88;
        const k = Ovi.azar();
        let key, size;
        if (i < trampas) { key = mundo(this.pick(d.ovejas)); size = tam * 1.1; }
        else if (k < 0.35) { key = mundo(this.pick(d.escondites)); size = 0.17 + Ovi.azar() * 0.06; }
        else if (k < 0.6) { key = 'assets/juegos/animales/' + this.pick(d.animales) + '.png'; size = 0.13 + Ovi.azar() * 0.05; }
        else if (k < 0.8) { key = 'assets/personajes/' + this.pick(d.personajes) + '.png'; size = 0.15 + Ovi.azar() * 0.04; }
        else { key = 'assets/juegos/comida/' + this.pick(d.comida) + '.png'; size = 0.08 + Ovi.azar() * 0.04; }
        this.items.push({ key, x: Math.max(0.06, Math.min(0.94, x)), y: Math.max(0.08, Math.min(0.96, y)), size, flip: Ovi.azar() < 0.5 });
      }
      const esconde = this.items.filter((it) => d.escondites.some((e) => it.key === mundo(e)));
      this.tapa = esconde.length ? this.pick(esconde) : this.items[0];
      const lado = Math.floor(Ovi.azar() * 3), asoma = this.tapa.size * 0.42;
      this.ovi = {
        x: this.tapa.x + (lado === 0 ? -asoma : (lado === 2 ? asoma : (Ovi.azar() - 0.5) * 0.04)),
        y: this.tapa.y - (lado === 1 ? this.tapa.size * 0.42 : this.tapa.size * 0.12),
      };
      this.dibujar();
      Ovi.aviso('Escena ' + (this.ronda + 1) + ' de ' + RONDAS, 0.9);
    }

    dibujar() {
      for (const c of this.cosas) c.destroy();
      this.cosas = [];
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      const top = 56, h = H - top - 6;
      this.top = top; this.h = h;
      const add = (o) => { this.cosas.push(o); return o; };
      const marco = add(this.add.graphics().setDepth(0));
      marco.fillStyle(0xFFF6D8, 1); marco.fillRect(0, 0, W, H);
      if (this.textures.exists(this.fondo)) {
        const t = this.textures.get(this.fondo).getSourceImage(), s = Math.max(W / t.width, h / t.height) * 1.08;
        add(this.add.image(W / 2, top + h / 2, this.fondo).setDisplaySize(t.width * s, t.height * s).setAlpha(0.55).setDepth(1));
        const tapa = add(this.add.graphics().setDepth(1)); // franja sobre lo que sobresale
        tapa.fillStyle(0xFFF6D8, 1); tapa.fillRect(0, 0, W, top);
      }
      const orden = [...this.items].sort((a, b) => a.y - b.y);
      orden.forEach((it, i) => {
        const im = add(this.add.image(it.x * W, top + it.y * h, it.key).setOrigin(0.5, 0.85).setDepth(10 + i * 2));
        const t = this.textures.get(it.key).getSourceImage(), caja = it.size * W, s = Math.min(caja / t.width, caja / t.height);
        im.setDisplaySize(t.width * s, t.height * s);
        im.setFlipX(it.flip);
        if (it === this.tapa) {
          const o = add(this.add.image(this.ovi.x * W, top + this.ovi.y * h, this.hallada ? 'assets/juegos/lado/ovejita-cabeza-feliz.png' : 'assets/juegos/lado/ovejita-cabeza.png').setOrigin(0.5, 0.85).setDepth(9 + i * 2));
          const to = this.textures.get(o.texture.key).getSourceImage(), cb = tamOvi() * W, so = Math.min(cb / to.width, cb / to.height);
          o.setDisplaySize(to.width * so, to.height * so);
          this.imOvi = o;
        }
      });
      for (const f of this.fallos) add(this.add.text(f.x * W, top + f.y * h, '✖', Ovi.letra({ fontSize: '30px', color: '#E53935', fontStyle: 'bold' })).setOrigin(0.5).setDepth(200));
      if (this.hallada) {
        const g = add(this.add.graphics().setDepth(210));
        g.lineStyle(5, 0x43A047, 1);
        g.strokeCircle(this.ovi.x * W, top + this.ovi.y * h - tamOvi() * W * 0.35, tamOvi() * W * 0.95);
      }
      this.tablero();
    }

    tocar(p) {
      if (!this.jugando || this.fin || this.hallada) return;
      const W = this.W, h = this.h, top = this.top;
      const ox = this.ovi.x * W, oy = top + this.ovi.y * h - tamOvi() * W * 0.35;
      if (Math.hypot(p.worldX - ox, p.worldY - oy) < tamOvi() * W * 0.6 * 1.3) {
        this.hallada = true; this.halladas++;
        Ovi.sonar('premio'); Ovi.vibrar('suave'); Ovi.sumar('encontrada');
        this.dibujar();
        Ovi.aviso('¡La encontraste!', 1.1);
        this.time.delayedCall(1200, () => this.siguiente());
      } else {
        this.resta = Math.max(0, this.resta - castigo());
        Ovi.sonar('tuf'); Ovi.vibrar('suave');
        this.fallos.push({ x: p.worldX / W, y: (p.worldY - top) / h });
        this.dibujar();
      }
    }

    update(t, dms) {
      if (!this.jugando || this.fin || this.hallada) return;
      this.resta -= Math.min(0.05, dms / 1000);
      this.tablero();
      if (this.resta <= 0) this.siguiente();
    }

    tablero() {
      Ovi.tablero(Ovi.dato('puntos', this.halladas + ' / ' + RONDAS) + '<span>Nivel ' + nivel() + '</span>' + Ovi.dato('reloj', Math.max(0, Math.ceil(this.resta))));
    }

    siguiente() {
      if (this.fin) return;
      this.ronda++;
      if (this.ronda >= RONDAS) return this.terminar();
      this.nuevaEscena();
    }

    terminar() {
      this.fin = true;
      const h = this.halladas, todas = h === RONDAS;
      const texto = Ovi.textoFin(h, ['No la encontraste esta vez', 'Encontraste 1 de 3', 'Encontraste 2 de 3', '¡Encontraste las 3!']);
      Ovi.sonar(h >= 1 ? (todas ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.4);
      this.time.delayedCall(1400, () => {
        this.jugando = false;
        Ovi.fin({ gano: h >= 1, estrellas: h, nivel: todas ? nivel() + 1 : nivel(), espigas: h * 2, talentos: todas ? 1 : 0, titulo: texto, datos: { encontradas: h },
          marca: { ms: Date.now() - this.inicio, puntos: h, extra: 0, completo: todas, datos: { encontradas: h } },
          consejo: 'Mira bien detrás de cada cosa.' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#FFF6D8', scene: [Encuentra] });
  window.oviPrueba = { escena: () => escena };
})();
