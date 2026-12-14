'use strict';
// =====================================================================
// El laberinto: la salida de Egipto (Éxodo 13–14) — juego Phaser sobre la
// base Ovi. Igual que el de la app: un laberinto al azar (con algunos
// atajos), la ovejita camina mientras se mantiene una flecha (▲ ▼ ◀ ▶) o,
// tocando hacia un lado, corre en esa dirección hasta que el camino se
// termina. El camino se va cerrando desde la entrada: si te alcanza, pierdes
// un corazón. Junta jarras (2) y espigas (1) y llega a la salida.
// =====================================================================
(() => {
  const R = Ovi.R;
  const M = 'assets/juegos/mundo/';
  Ovi.pesos({ espiga: 10, salida: 200 });

  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  // Desafío: el nivel del servidor, el mismo laberinto para los dos.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio' ? Number(Ovi.desafio.nivel) || 4 : Ovi.datos.nivel) | 0);

  function presentacion() {
    return {
      titulo: 'La salida de Egipto',
      referencia: 'Éxodo 13:17-22; 14',
      historia: 'Dios sacó a su pueblo de Egipto y lo guiaba de día con una nube y de noche con fuego. ¡Guía a tu ovejita por el laberinto hasta la salida!',
      consejos: [
        ['cruz', 'Mantén una flecha para caminar; suéltala para parar.'],
        ['toque', 'O toca hacia un lado: corre hasta que el camino termina.'],
        [M + 'lab-salida.png', 'Llega a la salida antes de que el camino se cierre detrás de ti.'],
        [M + 'lab-jarra.png', 'Junta jarras y espigas en el camino.'],
        ['estrella', '{e3} salir sin perder corazones · {e2} salir perdiendo alguno.'],
      ],
      dibujo: M + 'lab-salida.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;
  const clave = (x, y) => x + ',' + y;

  class Laberinto extends Phaser.Scene {
    constructor() { super('laberinto'); }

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
      this.capa = this.add.container(0, 0).setDepth(1);
      this.cierre = this.add.graphics().setDepth(2);
      this.cosasC = this.add.container(0, 0).setDepth(3);
      this.medidas();
      this.scale.on('resize', () => { this.medidas(); if (this.muro) this.pintar(); });
      const tener = (d) => (si) => this.sostener(si ? d : null, d);
      Ovi.controles({ izq: tener([-1, 0]), der: tener([1, 0]), arriba: tener([0, -1]), abajo: tener([0, 1]) });
      // Tocar hacia un lado de la ovejita: corre en esa dirección.
      this.input.on('pointerdown', (p) => this.tocar(p.worldX, p.worldY));
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    medidas() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.cielo.clear();
      Ovi.degrade(this.cielo, 0, 0, W, H, 0xF6D9A8, 0xE8B97A);
      if (this.gw) {
        const arriba = 50, abajo = Math.min(230, H * 0.27);
        this.tile = Math.floor(Math.min((W - 8) / this.gw, (H - arriba - abajo) / this.gh));
        this.x0 = Math.round((W - this.tile * this.gw) / 2);
        this.y0 = arriba;
      }
    }

    // ---- Partida --------------------------------------------------------
    empezar() {
      const n = nivel();
      this.mw = Math.min(9, 4 + Math.floor(n / 2) + (edad() >= 2 ? 1 : 0));
      this.mh = Math.min(13, Math.round(this.mw * 1.45));
      this.gw = this.mw * 2 + 1; this.gh = this.mh * 2 + 1;
      this.tallar();
      this.salida = [this.gw - 2, this.gh - 2];
      this.dist = this.distancias();
      this.cerrado = -4;
      this.velCierre = (0.9 + n * 0.08) * (edad() === 0 ? 0.7 : 1);
      this.ovi = { x: 1, y: 1 }; this.dir = [0, 0]; this.sig = null; this.cara = 1;
      this.sostenida = null; this.auto = false; this.herida = 0;
      this.corazones = 3; this.espigas = 0; this.reloj = 0; this.fin = false;
      this.medidas();
      this.pintar();
      if (!this.oveja) this.oveja = Ovi.ovejaLado(this, 10, 4);
      this.oveja.c.destroy();
      this.oveja = Ovi.ovejaLado(this, this.tile * 1.5, 4);
      this.jugando = true;
      Ovi.aviso('¡Busca la salida! El camino se cierra detrás de ti.', 1.6);
      this.tablero();
    }

    tallar() {
      const { mw, mh, gw, gh } = this;
      this.muro = Array.from({ length: gh }, () => Array(gw).fill(true));
      this.piso = Array.from({ length: gh }, () => Array.from({ length: gw }, () => (Ovi.azar() < 0.15 ? 1 : 0)));
      const visto = new Set([clave(0, 0)]), pila = [[0, 0]];
      this.muro[1][1] = false;
      while (pila.length) {
        const [cx, cy] = pila[pila.length - 1];
        const op = [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dy]) => [cx + dx, cy + dy])
          .filter(([x, y]) => x >= 0 && x < mw && y >= 0 && y < mh && !visto.has(clave(x, y)));
        if (!op.length) { pila.pop(); continue; }
        const [nx, ny] = op[Math.floor(Ovi.azar() * op.length)];
        this.muro[cy * 2 + 1 + (ny - cy)][cx * 2 + 1 + (nx - cx)] = false;
        this.muro[ny * 2 + 1][nx * 2 + 1] = false;
        visto.add(clave(nx, ny)); pila.push([nx, ny]);
      }
      // Algunos atajos para que no sea un solo camino largo.
      for (let i = 0; i < mw; i++) {
        const x = 1 + Math.floor(Ovi.azar() * (gw - 2)), y = 1 + Math.floor(Ovi.azar() * (gh - 2));
        if ((x + y) % 2 === 1) this.muro[y][x] = false;
      }
      const libres = [];
      for (let y = 1; y < gh - 1; y++) for (let x = 1; x < gw - 1; x++) {
        if (!this.muro[y][x] && !(x === 1 && y === 1) && !(x === gw - 2 && y === gh - 2)) libres.push([x, y]);
      }
      libres.sort(() => Ovi.azar() - 0.5);
      this.cosas = new Map();
      for (let i = 0; i < Math.min(libres.length, 4 + Math.floor(mw / 2)); i++) {
        this.cosas.set(clave(...libres[i]), i % 3 === 0 ? 'lab-jarra' : 'lab-espiga');
      }
    }

    distancias() {
      const d = new Map([[clave(1, 1), 0]]), q = [[1, 1]];
      while (q.length) {
        const [x, y] = q.shift();
        for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const nx = x + dx, ny = y + dy, k = clave(nx, ny);
          if (nx < 0 || ny < 0 || nx >= this.gw || ny >= this.gh || this.muro[ny][nx] || d.has(k)) continue;
          d.set(k, d.get(clave(x, y)) + 1); q.push([nx, ny]);
        }
      }
      return d;
    }

    cerradaCelda(x, y) { return (this.dist.get(clave(x, y)) ?? 999) < this.cerrado; }
    libre(x, y) { return x >= 0 && y >= 0 && x < this.gw && y < this.gh && !this.muro[y][x] && !this.cerradaCelda(x, y); }
    celda() { return [Math.round(this.ovi.x), Math.round(this.ovi.y)]; }

    sostener(d, quien) {
      if (!this.jugando || this.fin) return;
      if (d == null && this.sostenida && (this.sostenida[0] !== quien[0] || this.sostenida[1] !== quien[1])) return;
      this.sostenida = d; this.auto = false;
      if (d) this.ponerDir(d, false);
    }

    tocar(px, py) {
      if (!this.jugando || this.fin || !this.tile) return;
      const dx = (px - this.x0) / this.tile - 0.5 - this.ovi.x, dy = (py - this.y0) / this.tile - 0.5 - this.ovi.y;
      if (Math.hypot(dx, dy) < 0.4 || py > this.y0 + this.gh * this.tile) return;
      this.ponerDir(Math.abs(dx) > Math.abs(dy) ? [Math.sign(dx), 0] : [0, Math.sign(dy)], true);
    }

    ponerDir(d, auto) {
      this.auto = auto; this.dir = d;
      if (d[0]) this.cara = d[0];
      if (!this.sig) {
        const [x, y] = this.celda();
        if (this.libre(x + d[0], y + d[1])) this.sig = [x + d[0], y + d[1]];
      }
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.033, dms / 1000);
      const antes = Math.floor(this.reloj);
      this.reloj += dt;
      if (Ovi.modo() === 'desafio' && Math.floor(this.reloj) !== antes) this.tablero();
      this.herida = Math.max(0, this.herida - dt);
      // Avanza celda por celda en la dirección elegida.
      let queda = 4.5 * dt;
      while (queda > 0 && this.sig) {
        const mx = this.sig[0] - this.ovi.x, my = this.sig[1] - this.ovi.y, d = Math.hypot(mx, my);
        if (d <= queda) {
          this.ovi.x = this.sig[0]; this.ovi.y = this.sig[1]; queda -= d;
          if (!this.auto) {
            if (!this.sostenida) { this.sig = null; break; }
            this.dir = this.sostenida; if (this.dir[0]) this.cara = this.dir[0];
          }
          const nx = this.sig[0] + this.dir[0], ny = this.sig[1] + this.dir[1];
          this.sig = this.libre(nx, ny) ? [nx, ny] : null;
          if (this.sig && Math.floor(this.reloj * 4) % 2 === 0) Ovi.sonar('pasos');
        } else { this.ovi.x += mx / d * queda; this.ovi.y += my / d * queda; queda = 0; }
      }
      if (!this.sig && this.sostenida) this.ponerDir(this.sostenida, false);
      const [cx, cy] = this.celda(), k = clave(cx, cy);
      const cosa = this.cosas.get(k);
      if (cosa) {
        this.cosas.delete(k);
        const n = cosa === 'lab-jarra' ? 2 : 1;
        this.espigas += n; Ovi.sumar('espiga', n); Ovi.sonar('espiga');
        this.pintarCosas(); this.tablero();
      }
      if (cx === this.salida[0] && cy === this.salida[1]) { this.terminar(true); return; }
      this.cerrado += this.velCierre * dt;
      if (this.cerradaCelda(cx, cy) && this.herida <= 0) {
        Ovi.vibrar('golpe'); Ovi.sonar('herida');
        this.corazones--; this.herida = 1.5;
        this.cerrado = (this.dist.get(k) ?? 0) - 5;
        Ovi.aviso('¡Apúrate! El camino se cierra.', 1.2);
        this.tablero();
        if (this.corazones <= 0) { this.terminar(false); return; }
      }
      this.dibujar();
    }

    // ---- Dibujo ------------------------------------------------------------
    pintar() {
      this.capa.removeAll(true);
      const t = this.tile;
      for (let y = 0; y < this.gh; y++) for (let x = 0; x < this.gw; x++) {
        const img = this.muro[y][x] ? (this.piso[y][x] ? 'lab-jeroglifico' : 'lab-pared')
          : (x === this.gw - 2 && y === this.gh - 2 ? 'lab-salida' : (this.piso[y][x] ? 'lab-piso2' : 'lab-piso'));
        this.capa.add(this.add.image(this.x0 + x * t, this.y0 + y * t, M + img + '.png').setOrigin(0, 0).setDisplaySize(t + 0.5, t + 0.5));
      }
      this.pintarCosas();
    }

    pintarCosas() {
      this.cosasC.removeAll(true);
      const t = this.tile;
      for (const [k, img] of this.cosas) {
        const [x, y] = k.split(',').map(Number);
        const im = this.add.image(this.x0 + (x + 0.5) * t, this.y0 + (y + 0.5) * t, M + img + '.png');
        const s = this.textures.get(M + img + '.png').getSourceImage(), m = t * 0.7;
        im.setDisplaySize(m * Math.min(1, s.width / s.height), m * Math.min(1, s.height / s.width));
        im.fase = x;
        this.cosasC.add(im);
      }
    }

    dibujar() {
      const t = this.tile;
      // Las celdas que ya se cerraron se oscurecen.
      const g = this.cierre; g.clear();
      g.fillStyle(0x2E2A28, 0.55);
      for (const [k, d] of this.dist) if (d < this.cerrado) { const [x, y] = k.split(',').map(Number); g.fillRect(this.x0 + x * t, this.y0 + y * t, t, t); }
      for (const im of this.cosasC.list) im.y = this.y0 + (Math.round((im.y - this.y0) / t - 0.5) + 0.5) * t + Math.sin(this.reloj * 4 + im.fase) * 2;
      const anda = !!this.sig;
      this.oveja.poner(this.reloj, anda ? 'corre' : 'quieta', this.cara >= 0);
      this.oveja.c.setPosition(this.x0 + (this.ovi.x + 0.5) * t, this.y0 + (this.ovi.y + 0.85) * t);
      this.oveja.c.setAlpha(this.herida > 0 && Math.floor(this.herida * 10) % 2 === 0 ? 0.35 : 1);
    }

    tablero() {
      // Desafío: se ve el reloj (gana el que sale más rápido).
      const s = Math.floor(this.reloj || 0);
      const reloj = Ovi.modo() === 'desafio' ? Ovi.dato('reloj', Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0')) : '';
      Ovi.tablero(reloj + Ovi.corazones(this.corazones) + Ovi.dato(M + 'lab-espiga.png', this.espigas) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }

    terminar(gano) {
      if (this.fin) return;
      this.fin = true;
      this.relojFin = this.reloj;
      if (gano) Ovi.sumar('salida');
      const estrellas = gano ? Math.max(1, this.corazones) : 0;
      const texto = gano ? '¡Saliste del laberinto!' : 'El camino se cerró. ¡Inténtalo otra vez!';
      Ovi.sonar(gano ? 'ganar' : 'perder');
      Ovi.aviso(texto, 2.4);
      this.time.delayedCall(1400, () => {
        this.jugando = false;
        Ovi.fin({ gano, estrellas, espigas: this.espigas, talentos: gano ? 1 : 0, titulo: texto, datos: { espigas: this.espigas },
          // Desafío: gana el que sale más rápido; desempatan corazones y espigas.
          marca: { ms: this.relojFin * 1000, extra: this.corazones, completo: gano, datos: { espigas: this.espigas } },
          consejo: '¡No pierdas corazones!' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#F6D9A8', scene: [Laberinto] });
  window.oviPrueba = { escena: () => escena };
})();
