'use strict';
// =====================================================================
// Rompecabezas — juego Phaser sobre la base Ovi. Igual que el de la app:
// una ilustración del mapa (o una escena) cortada en piezas mezcladas; se
// toca una pieza y después otra para cambiarlas de lugar. Las que quedan en
// su lugar se marcan en verde. Reloj. Mantener B muestra la imagen entera.
// Piezas por lado según la edad (2, 3, 4, 5) y, con los niveles, una más
// cada tres niveles (hasta 6); más tiempo con más piezas.
// =====================================================================
(() => {
  const R = Ovi.R;
  const TITULOS = R.titulos || {};
  // Las escenas del juego, sin los íconos: R.img los trae para poder
  // dibujarlos, y un candado no es un rompecabezas.
  const IMAGENES = R.propios;
  Ovi.pesos({ pieza: 10, completo: 100 });

  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  // En un desafío el nivel lo pone el servidor, el mismo para los dos: si
  // cada uno usara el suyo armarían rompecabezas de distinto tamaño y
  // comparar las marcas no valdría nada.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio'
    ? Number(Ovi.desafio.nivel) || 1
    : Ovi.datos.nivel) | 0);

  // Barajar con el azar de la base: en un desafío va con semilla y los dos
  // reciben EL MISMO rompecabezas. Un sort con azar no sirve para esto:
  // cada navegador ordena a su manera y gastaría distinta cantidad de
  // números, así que a los dos jugadores les saldría distinto.
  const barajar = (l) => {
    for (let i = l.length - 1; i > 0; i--) {
      const j = Math.floor(Ovi.azar() * (i + 1));
      [l[i], l[j]] = [l[j], l[i]];
    }
    return l;
  };
  const enParada = () => Ovi.modo() === 'parada';
  const num = (v, si) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : si);
  const ladoLibre = () => Math.min(6, [2, 3, 4, 5][edad()] + Math.floor((nivel() - 1) / 3));
  // En la aventura: la ilustración, las piezas y el tiempo de la parada.
  const lado = () => (enParada() ? Math.min(6, Math.max(2, num(Ovi.parada.lado, ladoLibre()))) : ladoLibre());
  const segundos = () => (enParada() ? num(Ovi.parada.segundos, 120) : [90, 120, 150, 210][edad()] + 45 * (lado() - [2, 3, 4, 5][edad()]));
  const imagenParada = () => (enParada() && typeof Ovi.parada.imagen === 'string' ? Ovi.parada.imagen : null);

  function presentacion() {
    return {
      titulo: 'Rompecabezas',
      referencia: 'Nivel ' + nivel() + ' · ' + lado() + ' × ' + lado() + ' piezas',
      historia: 'Toca una pieza y después otra para cambiarlas de lugar. Arma la imagen antes de que se acabe el tiempo.',
      consejos: [
        ['toque', 'Toca una pieza y después otra para cambiarlas.'],
        ['pieza', 'Las que quedan en su lugar se marcan en verde.'],
        ['B', 'Mantén B para ver la imagen entera.'],
        ['reloj', 'Tienes ' + segundos() + ' segundos.'],
        ['estrella', '{e3} armado con pocos cambios (el contador muestra el máximo) · {e2} armado · {e1} casi la mitad en su lugar.'],
      ],
      dibujo: 'assets/juegos/rompecabezas/escena-arca_noe.jpg',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Rompecabezas extends Phaser.Scene {
    constructor() { super('rompecabezas'); }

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
      this.cielo = this.add.graphics().setDepth(0);
      this.marco = this.add.graphics().setDepth(1);
      this.capa = this.add.container(0, 0).setDepth(2);
      this.barra = this.add.graphics().setDepth(5);
      this.titulo = this.add.text(0, 0, '', Ovi.letra({ fontFamily: 'Fredoka, system-ui', fontSize: '20px', fontStyle: '900', color: '#3E2723', align: 'center' })).setOrigin(0.5).setDepth(5);
      this.entera = this.add.image(0, 0, IMAGENES[0]).setDepth(4).setVisible(false);
      this.medidas();
      this.scale.on('resize', () => { this.medidas(); if (this.orden) this.pintar(); });
      Ovi.controles({ b: (si) => this.espiar(si), bTexto: 'ver' });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    medidas() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.cielo.clear();
      Ovi.degrade(this.cielo, 0, 0, W, H, 0x8FD3F4, 0xE8F7FF);
      const arriba = 110, abajo = Math.min(150, H * 0.17);
      this.tam = Math.floor(Math.min(W - 32, H - arriba - abajo));
      this.x0 = Math.round((W - this.tam) / 2);
      this.y0 = Math.round(arriba + (H - arriba - abajo - this.tam) / 2);
      const g = this.marco; g.clear();
      g.fillStyle(0xFFFFFF, 1); g.fillRoundedRect(this.x0 - 4, this.y0 - 4, this.tam + 8, this.tam + 8, 16);
      g.lineStyle(3, 0x2E2A28, 1); g.strokeRoundedRect(this.x0 - 4, this.y0 - 4, this.tam + 8, this.tam + 8, 16);
      this.titulo.setPosition(W / 2, 82).setWordWrapWidth(W - 40);
    }

    // La imagen de la parada se carga antes de cortar.
    empezar() {
      const k = imagenParada();
      if (!k || this.textures.exists(k)) return this.armar(k);
      this.load.image(k, Ovi.ruta(k));
      this.load.once('complete', () => this.armar(this.textures.exists(k) ? k : null));
      this.load.start();
    }

    armar(propia) {
      this.medidas();
      this.k = propia || IMAGENES[Math.floor(Ovi.azar() * IMAGENES.length)];
      this.n = lado();
      const total = this.n * this.n;
      // Las piezas: cuadros de la imagen (cuadrada). En la parada, del
      // recorte pedido (fracciones de la imagen: x, y, w, h).
      const tex = this.textures.get(this.k), src = tex.getSourceImage();
      const r = propia && Ovi.parada.recorte;
      let rx = 0, ry = 0, rw = src.width, rh = src.height;
      if (r && typeof r === 'object') {
        rx = Math.max(0, Number(r.x) || 0) * src.width; ry = Math.max(0, Number(r.y) || 0) * src.height;
        rw = Math.min(src.width - rx, (Number(r.w) || 1) * src.width); rh = Math.min(src.height - ry, (Number(r.h) || 1) * src.height);
      }
      const l = Math.min(rw, rh), ox = rx + (rw - l) / 2, oy = ry + (rh - l) / 2, p = l / this.n;
      const corte = 'c' + Math.round(ox) + '-' + Math.round(oy) + '-' + Math.round(l) + '-';
      for (let i = 0; i < total; i++) {
        const f = corte + 'p' + this.n + '-' + i;
        if (!tex.has(f)) tex.add(f, 0, ox + (i % this.n) * p, oy + Math.floor(i / this.n) * p, p, p);
      }
      if (!tex.has(corte + 'entera')) tex.add(corte + 'entera', 0, ox, oy, l, l);
      this.corte = corte;
      this.orden = Array.from({ length: total }, (_, i) => i);
      do { barajar(this.orden); } while (this.bien() > Math.floor(total / 3));
      this.contadas = new Set(this.orden.map((pz, i) => (pz === i ? i : -1)).filter((i) => i >= 0));
      this.elegida = null; this.cambios = 0; this.fin = false; this.inicio = Date.now();
      this.tiempo = segundos(); this.total = this.tiempo;
      this.titulo.setText(TITULOS[this.k] || '');
      this.entera.setTexture(this.k, this.corte + 'entera').setPosition(this.x0 + this.tam / 2, this.y0 + this.tam / 2).setDisplaySize(this.tam, this.tam);
      this.jugando = true;
      this.pintar();
      this.tablero();
    }

    bien() { let c = 0; this.orden.forEach((pz, i) => { if (pz === i) c++; }); return c; }

    pintar() {
      this.capa.removeAll(true);
      const c = this.tam / this.n;
      this.orden.forEach((pz, lugar) => {
        const x = this.x0 + (lugar % this.n) * c, y = this.y0 + Math.floor(lugar / this.n) * c;
        const sel = this.elegida === lugar, ok = pz === lugar, m = sel ? 4 : 1;
        const im = this.add.image(x + m, y + m, this.k, this.corte + 'p' + this.n + '-' + pz).setOrigin(0, 0).setDisplaySize(c - 2 * m, c - 2 * m);
        im.setInteractive({ useHandCursor: true }).on('pointerdown', () => this.tocar(lugar));
        const g = this.add.graphics();
        g.lineStyle(sel ? 4 : 2, sel ? 0xFFB300 : (ok ? 0x43A047 : 0xFFFFFF), 1);
        g.strokeRoundedRect(x + m, y + m, c - 2 * m, c - 2 * m, 6);
        this.capa.add([im, g]);
      });
    }

    tocar(lugar) {
      if (!this.jugando || this.fin) return;
      if (this.orden[lugar] === lugar) return; // ya está en su lugar
      if (this.elegida == null) { this.elegida = lugar; Ovi.sonar('salto'); this.pintar(); return; }
      if (this.elegida === lugar) { this.elegida = null; this.pintar(); return; }
      const s = this.elegida;
      [this.orden[s], this.orden[lugar]] = [this.orden[lugar], this.orden[s]];
      this.elegida = null; this.cambios++;
      // Cada pieza suma la primera vez que llega a su lugar.
      for (const i of [s, lugar]) {
        if (this.orden[i] === i && !this.contadas.has(i)) { this.contadas.add(i); Ovi.sumar('pieza'); Ovi.sonar('espiga'); }
      }
      Ovi.sonar('tuf');
      this.pintar();
      this.tablero();
      if (this.bien() === this.orden.length) this.terminar(true);
    }

    espiar(si) { if (this.jugando && !this.fin) this.entera.setVisible(si); else this.entera.setVisible(false); }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      this.tiempo -= dms / 1000;
      const g = this.barra; g.clear();
      const W = this.W, k = Math.max(0, this.tiempo / this.total);
      g.fillStyle(0xFFFFFF, 0.85); g.fillRoundedRect(16, 50, W - 32, 12, 6);
      g.fillStyle(k > 0.25 ? 0x43A047 : 0xE53935, 1); g.fillRoundedRect(16, 50, (W - 32) * k, 12, 6);
      g.lineStyle(2, 0x2E2A28, 1); g.strokeRoundedRect(16, 50, W - 32, 12, 6);
      if (this.tiempo <= 0) this.terminar(false);
    }

    // Cambios hasta los que armarla da ★★★ (lo justo es una pieza menos
    // que el total, con un margen).
    hasta3() { const t = this.orden.length; return t - 1 + Math.floor(t / 3); }

    tablero() {
      Ovi.tablero(Ovi.dato('pieza', this.bien() + ' / ' + this.orden.length) + Ovi.dato('toque', this.cambios + ' / ' + this.hasta3()) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }

    terminar(armado) {
      if (this.fin) return;
      this.fin = true;
      this.entera.setVisible(armado);
      const total = this.orden.length;
      let estrellas;
      if (armado) {
        estrellas = this.cambios <= this.hasta3() ? 3 : 2;
        Ovi.sumar('completo');
      } else {
        const r = this.bien() / total;
        estrellas = r >= 0.75 ? 2 : (r >= 0.4 ? 1 : 0);
      }
      const texto = armado ? Ovi.textoFin(estrellas, ['', '', '¡Armaste la imagen!', '¡Rompecabezas perfecto!'])
        : Ovi.textoFin(estrellas, ['Se acabó el tiempo: ' + this.bien() + ' de ' + total + ' piezas', '¡Casi! ' + this.bien() + ' de ' + total + ' piezas', '¡Casi! ' + this.bien() + ' de ' + total + ' piezas', '']);
      Ovi.sonar(armado ? 'ganar' : 'perder');
      Ovi.aviso(texto, 2.2);
      this.time.delayedCall(1400, () => {
        this.jugando = false;
        Ovi.fin({ gano: armado, estrellas, espigas: 0, talentos: 0, titulo: texto, datos: { cambios: this.cambios },
          // Para los desafíos: gana el que dejó más piezas en su lugar y, si
          // empatan, el que usó menos cambios.
          marca: { ms: Date.now() - this.inicio, puntos: this.bien(), extra: Math.min(999, this.cambios), completo: armado, datos: { cambios: this.cambios } },
          consejo: armado ? '¡Hazlo en menos cambios!' : '¡Ármalo a tiempo!' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#8FD3F4', scene: [Rompecabezas] });
  window.oviPrueba = { escena: () => escena };
})();
