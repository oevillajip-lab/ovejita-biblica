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
        ['estrella', '{e3} al primer intento · {e2} al segundo · {e1} después.'],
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
      if (document.fonts && document.fonts.load) {
        Promise.all([document.fonts.load('700 16px Fredoka'), document.fonts.load('600 16px Fredoka')])
          .then(() => { if (this.jugando) this.dibujar(); }, () => {});
      }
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
      const px = 16, pw = W - 32;
      // El texto de arriba, en su tarjeta blanca (puede ocupar dos renglones).
      const pt = this.add.text(px + 16, 0, 'Toca dos hechos para cambiarlos de lugar: el primero arriba',
        Ovi.letra({ fontSize: '19px', fontStyle: 'bold', color: '#3E2723', wordWrap: { width: pw - 32 } })).setDepth(3);
      const ph = Math.max(46, pt.height + 20), py = 8;
      pt.setY(py + (ph - pt.height) / 2);
      const pg = this.add.graphics().setDepth(2);
      pg.fillStyle(0xFFFFFF, 1); pg.fillRoundedRect(px, py, pw, ph, 20);
      pg.lineStyle(3, 0x2E2A28, 1); pg.strokeRoundedRect(px, py, pw, ph, 20);
      this.cosas.push(pg, pt);
      // El reloj: el dibujo, la barra y los segundos que quedan.
      const ry = py + ph + 8;
      this.barraX = px + 34; this.barraY = ry + 4; this.barraW = W - px - 74 - this.barraX;
      const kr = 'assets/iconos/reloj.png';
      if (this.textures.exists(kr)) {
        const ir = this.add.image(px + 14, ry + 10, kr).setDepth(3);
        ir.setScale(24 / Math.max(ir.width, ir.height));
        this.cosas.push(ir);
      }
      const tg = this.add.graphics().setDepth(2);
      tg.fillStyle(0xFFFFFF, 1); tg.fillRoundedRect(W - px - 58, ry, 58, 22, 10);
      this.cosas.push(tg);
      this.tiempoTxt = this.add.text(W - px - 29, ry + 11, '', Ovi.letra({ fontSize: '15px', fontStyle: 'bold', color: '#3E2723' })).setOrigin(0.5).setDepth(3);
      this.cosas.push(this.tiempoTxt);
      this.ult = -1;
      const top = ry + 22 + 12, bot = 84, hueco = 10, alto = Math.min(104, (H - top - bot - hueco * (n - 1)) / Math.max(1, n));
      const orden = eventos();
      this.items.forEach((txt, i) => {
        const y = top + i * (alto + hueco), x = px, w = pw;
        const sel = this.elegido === i;
        const color = sel ? 0xFFF1C2 : (this.ok === null ? 0xFFFFFF : (txt === orden[i] ? 0xDFF5D8 : 0xFDE0DE));
        const g = this.add.graphics().setDepth(2); this.cosas.push(g);
        g.fillStyle(color, 1); g.fillRoundedRect(x, y, w, alto, 16);
        g.lineStyle(sel ? 4 : 2.5, sel ? 0xC9A227 : 0x2E2A28, 1); g.strokeRoundedRect(x, y, w, alto, 16);
        const num = this.add.text(x + 16, y + alto / 2, String(i + 1), Ovi.letra({ fontSize: '20px', fontStyle: 'bold', color: '#B8860B' })).setOrigin(0, 0.5).setDepth(3);
        const t = this.add.text(x + 48, y + alto / 2, txt, Ovi.letra({ fontSize: '17px', fontStyle: '600', color: '#3E2723', wordWrap: { width: w - 100 }, lineSpacing: 2 })).setOrigin(0, 0.5).setDepth(3);
        if (t.height > alto - 10) t.setScale((alto - 10) / t.height);
        this.cosas.push(num, t);
        // A la derecha: las flechitas de cambiar de lugar, o la marca de «elegido».
        const ic = this.add.graphics().setDepth(3); this.cosas.push(ic);
        const cx = x + w - 28, cy = y + alto / 2;
        if (sel) {
          ic.fillStyle(0xC9A227, 1); ic.fillCircle(cx, cy, 12);
          ic.fillStyle(0xFFF1C2, 1); ic.fillCircle(cx, cy, 5);
        } else {
          const col = 0x6D4C41;
          ic.lineStyle(3, col, 1);
          ic.beginPath(); ic.moveTo(cx - 6, cy + 9); ic.lineTo(cx - 6, cy - 7); ic.strokePath();
          ic.beginPath(); ic.moveTo(cx + 6, cy - 9); ic.lineTo(cx + 6, cy + 7); ic.strokePath();
          ic.fillStyle(col, 1);
          ic.fillTriangle(cx - 12, cy - 4, cx, cy - 4, cx - 6, cy - 13);
          ic.fillTriangle(cx, cy + 4, cx + 12, cy + 4, cx + 6, cy + 13);
        }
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
      this.reloj();
    }

    // La barra y los segundos: se dibujan de nuevo con cada cuarto de segundo.
    reloj() {
      if (!this.barraW) return;
      const g = this.barra; g.clear();
      const resta = Math.max(0, segundos() - this.pasado), k = resta / segundos();
      const urgente = Math.ceil(resta) <= 5;
      g.fillStyle(0xFFFFFF, 0.9); g.fillRoundedRect(this.barraX, this.barraY, this.barraW, 12, 6);
      if (k > 0) { g.fillStyle(urgente ? 0xE53935 : 0x43A047, 1); g.fillRoundedRect(this.barraX, this.barraY, Math.max(12, this.barraW * k), 12, 6); }
      const s = Math.ceil(resta);
      if (this.tiempoTxt && this.tiempoTxt.active) {
        this.tiempoTxt.setText(Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0'));
        this.tiempoTxt.setColor(urgente ? '#C62828' : '#3E2723');
      }
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      this.pasado += Math.min(0.05, dms / 1000);
      const q = Math.floor(this.pasado * 4);
      if (q !== this.ult) { this.ult = q; this.reloj(); }
      if (this.pasado >= segundos()) this.sinTiempo();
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
