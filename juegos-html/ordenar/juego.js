'use strict';
// =====================================================================
// Ordena los hechos — los hechos de la zona aparecen mezclados; hay que
// ponerlos en el orden en que pasaron. Se toca un hecho y después otro: se
// cambian de lugar (el primero va arriba). Con «Comprobar» se revisa: las
// tarjetas verdes están bien, las rojas no.
// Estrellas: bien al primer intento ★★★, al segundo ★★, después ★. Si se
// acaba el tiempo: la mitad bien o más ★, menos sin estrellas.
// La parada trae: eventos (en el orden correcto) y segundos (75 por defecto).
// =====================================================================
(() => {
  const R = Ovi.R;
  const eventos = () => (Array.isArray(Ovi.parada.eventos) ? Ovi.parada.eventos.map(String) : []);
  const segundos = () => (Number(Ovi.parada.segundos) > 0 ? Number(Ovi.parada.segundos) : 75);

  function presentacion() {
    return {
      titulo: 'Ordena los hechos',
      referencia: '',
      historia: 'Pon los hechos en el orden en que pasaron.',
      consejos: [
        ['toque', 'Toca un hecho y después otro: se cambian de lugar. El primero va arriba.'],
        ['A', 'Cuando creas que está bien, toca «Comprobar».'],
        ['reloj', 'Tienes ' + segundos() + ' segundos.'],
        ['estrella', '★★★ al primer intento · ★★ al segundo · ★ después.'],
      ],
      dibujo: 'assets/iconos/carta.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Ordenar extends Phaser.Scene {
    constructor() { super('ordenar'); }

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
      this.scale.on('resize', () => { if (this.jugando) this.dibujar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    mismo(l) { const e = eventos(); return l.length === e.length && l.every((x, i) => x === e[i]); }

    empezar() {
      const lista = eventos().slice();
      let n = 0;
      do {
        for (let i = lista.length - 1; i > 0; i--) { const j = Math.floor(Ovi.azar() * (i + 1)); [lista[i], lista[j]] = [lista[j], lista[i]]; }
      } while (lista.length > 1 && this.mismo(lista) && ++n < 20);
      this.items = lista; this.elegido = null; this.ok = null; this.intentos = 0;
      this.pasado = 0; this.fin = false; this.inicio = Date.now();
      this.dibujar();
      this.jugando = true;
    }

    tocar(i) {
      if (!this.jugando || this.fin) return;
      this.ok = null;
      Ovi.sonar('toque');
      if (this.elegido === null) this.elegido = i;
      else {
        if (this.elegido !== i) { const t = this.items[this.elegido]; this.items[this.elegido] = this.items[i]; this.items[i] = t; }
        this.elegido = null;
      }
      this.dibujar();
    }

    comprobar() {
      if (!this.jugando || this.fin) return;
      this.intentos++;
      const bien = this.mismo(this.items);
      this.ok = bien;
      this.elegido = null;
      Ovi.sonar(bien ? 'acierto' : 'error');
      this.dibujar();
      if (bien) this.terminar(this.intentos === 1 ? 3 : (this.intentos === 2 ? 2 : 1));
      else Ovi.aviso('Todavía no: revisa las rojas', 1.2);
    }

    dibujar() {
      for (const c of this.cosas) c.destroy();
      this.cosas = [];
      const W = Ovi.ancho(), H = Ovi.alto(), n = this.items.length;
      this.W = W; this.H = H;
      this.fondo.clear();
      this.fondo.fillStyle(0xFFF6D8, 1); this.fondo.fillRect(0, 0, W, H);
      const top = 76, bot = 84, hueco = 10, alto = Math.min(110, (H - top - bot - hueco * (n - 1)) / Math.max(1, n));
      const orden = eventos();
      this.items.forEach((txt, i) => {
        const y = top + i * (alto + hueco), x = 14, w = W - 28;
        const sel = this.elegido === i;
        const color = sel ? 0xFFF1C2 : (this.ok === null ? 0xFFFFFF : (txt === orden[i] ? 0xDFF5D8 : 0xFDE0DE));
        const g = this.add.graphics().setDepth(2); this.cosas.push(g);
        g.fillStyle(color, 1); g.fillRoundedRect(x, y, w, alto, 16);
        g.lineStyle(sel ? 4 : 2.5, sel ? 0xC9A227 : 0x2E2A28, 1); g.strokeRoundedRect(x, y, w, alto, 16);
        const num = this.add.text(x + 14, y + alto / 2, String(i + 1), Ovi.letra({ fontSize: '22px', fontStyle: 'bold', color: '#B8860B' })).setOrigin(0, 0.5).setDepth(3);
        const t = this.add.text(x + 52, y + alto / 2, txt, Ovi.letra({ fontSize: '16px', fontStyle: 'bold', color: '#3E2723', wordWrap: { width: w - 70 }, lineSpacing: 2 })).setOrigin(0, 0.5).setDepth(3);
        if (t.height > alto - 10) t.setScale((alto - 10) / t.height);
        this.cosas.push(num, t);
        const zona = this.add.zone(x, y, w, alto).setOrigin(0, 0).setDepth(4).setInteractive();
        zona.on('pointerdown', () => this.tocar(i));
        this.cosas.push(zona);
      });
      // Botón «Comprobar»
      const bw = Math.min(W - 40, 320), bx = (W - bw) / 2, by = H - 68;
      const b = this.add.graphics().setDepth(2); this.cosas.push(b);
      b.fillStyle(0x43A047, 1); b.fillRoundedRect(bx, by, bw, 54, 27);
      b.lineStyle(3, 0x2E2A28, 1); b.strokeRoundedRect(bx, by, bw, 54, 27);
      const bt = this.add.text(W / 2, by + 27, 'Comprobar', Ovi.letra({ fontSize: '24px', fontStyle: 'bold', color: '#FFFFFF' })).setOrigin(0.5).setDepth(3);
      const bz = this.add.zone(bx, by, bw, 54).setOrigin(0, 0).setDepth(4).setInteractive();
      bz.on('pointerdown', () => this.comprobar());
      this.cosas.push(bt, bz);
      this.tablero();
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      this.pasado += Math.min(0.05, dms / 1000);
      const g = this.barra; g.clear();
      const W = this.W, k = Math.max(0, 1 - this.pasado / segundos());
      g.fillStyle(0xFFFFFF, 0.85); g.fillRoundedRect(16, 50, W - 32, 12, 6);
      g.fillStyle(k > 0.25 ? 0x43A047 : 0xE53935, 1); g.fillRoundedRect(16, 50, (W - 32) * k, 12, 6);
      g.lineStyle(2, 0x2E2A28, 1); g.strokeRoundedRect(16, 50, W - 32, 12, 6);
      if (Math.floor(this.pasado * 4) !== this.ult) { this.ult = Math.floor(this.pasado * 4); this.tablero(); }
      if (this.pasado >= segundos()) this.sinTiempo();
    }

    tablero() {
      Ovi.tablero('<span>Toca dos hechos para cambiarlos de lugar</span>' + Ovi.dato('reloj', Math.max(0, Math.ceil(segundos() - this.pasado)) + ' s'));
    }

    sinTiempo() {
      if (this.fin) return;
      const orden = eventos();
      const bien = this.items.filter((x, i) => x === orden[i]).length;
      this.ok = false; this.dibujar();
      this.terminar(bien * 2 >= this.items.length ? 1 : 0);
    }

    terminar(estrellas) {
      if (this.fin) return;
      this.fin = true;
      const texto = Ovi.textoFin(estrellas, ['Se acabó el tiempo', '¡Bien! Lo lograste', '¡Muy bien!', '¡Perfecto, al primer intento!']);
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.4);
      this.time.delayedCall(estrellas > 0 ? 800 : 900, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, espigas: 0, talentos: 0, titulo: texto, datos: { intentos: this.intentos },
          marca: { ms: Date.now() - this.inicio, puntos: 0, extra: this.intentos, completo: estrellas >= 1, datos: { intentos: this.intentos } },
          consejo: 'Piensa qué pasó primero y qué pasó después.' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#FFF6D8', scene: [Ordenar] });
  window.oviPrueba = { escena: () => escena };
})();
