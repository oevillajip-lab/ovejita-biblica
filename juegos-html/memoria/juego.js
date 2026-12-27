'use strict';
// =====================================================================
// Memoria — juego Phaser sobre la base Ovi. Igual que el de la app: se dan
// vuelta dos cartas; si son iguales quedan a la vista. Reloj: si se acaba,
// cuentan las parejas encontradas. Cartas y tiempo según la edad (3 a 6
// años: 3 parejas en 75 s; 7 a 11: 6 en 90 s; jóvenes: 10; adultos: 12) y,
// ahora con niveles, una pareja más cada dos niveles (hasta 15). Dibujos:
// animales, comida, objetos y el mar.
// =====================================================================
(() => {
  const R = Ovi.R;
  Ovi.pesos({ pareja: 20, completa: 100 });

  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  const nivel = () => Math.max(1, Ovi.datos.nivel | 0);
  const num = (v, si) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : si);
  // Desafío: las del servidor (las mismas para los dos). Parada: las de la
  // prueba. Libre: por edad y nivel.
  const parejasLibre = () => Math.min(15, [3, 6, 10, 12][edad()] + Math.floor((nivel() - 1) / 2));
  const parejas = () => {
    if (Ovi.modo() === 'desafio') return Math.min(15, edad() <= 1 ? num(Ovi.desafio.parejas_ninos, 6) : num(Ovi.desafio.parejas_mayores, 10));
    if (Ovi.modo() === 'parada') return Math.min(15, num(Ovi.parada.parejas, parejasLibre()));
    return parejasLibre();
  };
  const segundos = () => {
    if (Ovi.modo() === 'desafio') return num(Ovi.desafio.max_seg, 180);
    if (Ovi.modo() === 'parada') return num(Ovi.parada.segundos, 90);
    return [75, 90, 90, 90][edad()] + 5 * (parejas() - [3, 6, 10, 12][edad()]);
  };
  // Los dibujos del juego, sin los íconos (R.img también los trae).
  const PROPIOS = R.propios;
  // En la aventura, los dibujos de la parada (llegan con la carpeta).
  const dibujos = () => {
    const c = Ovi.modo() === 'parada' && Array.isArray(Ovi.parada.cartas) ? Ovi.parada.cartas.filter((k) => typeof k === 'string') : [];
    return c.length >= 2 ? c : PROPIOS;
  };
  // Intentos (dos cartas dadas vuelta) hasta los que se ganan 3 y 2 estrellas.
  const hasta3 = (n) => n + Math.floor(n / 2) + 1;
  const hasta2 = (n) => 2 * n;
  const MEZCLA_MS = 520;
  // Lo que dura una vuelta entera: achicarse (120) y volver (140).
  const VUELTA_MS = 260;
  // Al empezar se ven todas las cartas un momento (segundos; se cambia en el
  // servidor: games.config.web.vistazo_seg; 0 = sin vistazo).
  const ajuste = (clave, defecto, max) => {
    const v = Number((Ovi.datos.ajustes || {})[clave]);
    return Number.isFinite(v) ? Math.max(0, Math.min(max, v)) : defecto;
  };
  const vistazo = () => ajuste('vistazo_seg', 1.5, 5);
  // Después del vistazo las cartas se mezclan boca arriba (entre 1 y
  // mezclas_max veces) y se ve la posición final final_seg segundos.
  const mezclasMax = () => Math.round(ajuste('mezclas_max', 2, 4));
  const finalSeg = () => ajuste('final_seg', 1.3, 5);

  function presentacion() {
    return {
      titulo: 'Memoria',
      referencia: 'Nivel ' + nivel(),
      historia: 'Da vuelta las cartas y encuentra las parejas de dibujos iguales: ' + parejas() + ' parejas en ' + segundos() + ' segundos.',
      consejos: [
        ...(vistazo() > 0 ? [['luz', 'Al empezar se ven todas y se mezclan: ¡fíjate dónde quedan!']] : []),
        ['toque', 'Toca una carta para darla vuelta, y después otra.'],
        ['carta', 'Si son iguales quedan a la vista.'],
        ['reloj', 'Si se acaba el tiempo, cuentan las parejas que encontraste.'],
        ['estrella', '{e3} todas con hasta ' + hasta3(parejas()) + ' intentos · {e2} hasta ' + hasta2(parejas()) + ' · {e1} con más, o un tercio si se acaba el tiempo.'],
      ],
      dibujo: PROPIOS.find((k) => k.endsWith('/oveja.png')) || PROPIOS[0],
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Memoria extends Phaser.Scene {
    constructor() { super('memoria'); }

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
      this.barra = this.add.graphics().setDepth(5);
      this.cartas = [];
      this.pintarFondo();
      this.scale.on('resize', () => { this.pintarFondo(); if (this.cartas.length) this.ubicar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    pintarFondo() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.cielo.clear();
      Ovi.degrade(this.cielo, 0, 0, W, H, 0x8FD3F4, 0xE8F7FF);
    }

    // Los dibujos que falten (los de la parada) se cargan antes de repartir.
    empezar() {
      const faltan = dibujos().filter((k) => !this.textures.exists(k));
      if (!faltan.length) return this.repartir();
      for (const k of faltan) this.load.image(k, Ovi.ruta(k));
      this.load.once('complete', () => this.repartir());
      this.load.start();
    }

    repartir() {
      for (const c of this.cartas) c.cont.destroy();
      this.cartas = [];
      const lista = dibujos().filter((k) => this.textures.exists(k) && k !== '__MISSING');
      const n = Math.min(parejas(), lista.length);
      // Mezcla con Ovi.azar: en un desafío, las mismas cartas en el mismo lugar.
      const mezclar = (a) => {
        for (let i = a.length - 1; i > 0; i--) {
          const j = Math.floor(Ovi.azar() * (i + 1));
          [a[i], a[j]] = [a[j], a[i]];
        }
        return a;
      };
      const elegidos = mezclar(lista.slice()).slice(0, n);
      const mazo = mezclar([...elegidos, ...elegidos]);
      this.inicio = Date.now();
      mazo.forEach((k, i) => this.cartas.push(this.carta(k, i)));
      this.abiertas = []; this.encontradas = 0; this.intentos = 0;
      this.ocupado = false; this.fin = false;
      this.tiempo = segundos(); this.total = this.tiempo;
      this.ubicar();
      this.tablero();
      this.mostrarTodas();
    }

    // El vistazo: todas boca arriba un momento, un sacudón y boca abajo. El
    // reloj y los toques esperan a que termine.
    mostrarTodas() {
      const seg = vistazo();
      this.jugando = false;
      this.ocupado = true;
      const listo = () => { this.ocupado = false; this.jugando = true; };
      if (!seg) return listo();
      for (const c of this.cartas) this.voltear(c, true);
      const max = mezclasMax();
      const veces = max ? 1 + Math.floor(Ovi.azar() * max) : 0;
      const tapar = () => {
        for (const c of this.cartas) {
          this.voltear(c, false);
          this.tweens.add({ targets: c.cont, angle: { from: -7, to: 7 }, duration: 70, yoyo: true, repeat: 2,
            onComplete: () => c.cont.setAngle(0) });
        }
        Ovi.sonar('salto');
        this.time.delayedCall(450, listo);
      };
      const mezclar = (quedan) => {
        if (!quedan) return this.time.delayedCall(finalSeg() * 1000, tapar);
        this.mezclarCartas();
        this.time.delayedCall(MEZCLA_MS + 120, () => mezclar(quedan - 1));
      };
      this.time.delayedCall(260 + seg * 1000, () => mezclar(veces));
    }

    // Cambia las cartas de lugar a la vista: cada una viaja a su lugar nuevo.
    mezclarCartas() {
      const orden = this.cartas.slice();
      for (let i = orden.length - 1; i > 0; i--) {
        const j = Math.floor(Ovi.azar() * (i + 1));
        [orden[i], orden[j]] = [orden[j], orden[i]];
      }
      this.cartas = orden;
      this.ubicar(true);
      Ovi.sonar('salto');
    }

    carta(k, i) {
      const cont = this.add.container(0, 0).setDepth(2);
      const fondo = this.add.graphics();
      const dibujo = this.add.image(0, 0, k).setVisible(false);
      const brillo = this.add.image(0, 0, 'assets/iconos/destello.png').setDisplaySize(34, 34).setAlpha(0.85);
      cont.add([fondo, dibujo, brillo]);
      const c = { k, i, cont, fondo, dibujo, brillo, arriba: false, lista: false };
      cont.setSize(10, 10).setInteractive({ useHandCursor: true });
      cont.on('pointerdown', () => this.tocar(c));
      return c;
    }

    // Grilla como la de la app: 2, 3, 4 o 5 columnas según cuántas cartas.
    ubicar(animar = false) {
      const n = this.cartas.length, W = this.W, H = this.H;
      const cols = n <= 6 ? 2 : (n <= 12 ? 3 : (n <= 20 ? 4 : 5));
      const filas = Math.ceil(n / cols), gap = 10, arriba = 74, abajo = 20;
      const lado = Math.floor(Math.min((W - 24 - gap * (cols - 1)) / cols, (H - arriba - abajo - gap * (filas - 1)) / filas));
      const x0 = (W - (cols * lado + (cols - 1) * gap)) / 2, y0 = arriba + (H - arriba - abajo - (filas * lado + (filas - 1) * gap)) / 2;
      this.cartas.forEach((c, i) => {
        const col = i % cols, fila = Math.floor(i / cols);
        // La última fila, centrada.
        const enFila = Math.min(cols, n - fila * cols);
        const dx = (cols - enFila) * (lado + gap) / 2;
        c.lado = lado;
        const x = x0 + dx + col * (lado + gap) + lado / 2, y = y0 + fila * (lado + gap) + lado / 2;
        if (animar) {
          this.tweens.add({ targets: c.cont, x, y, duration: MEZCLA_MS, ease: 'Sine.InOut' });
        } else {
          c.cont.setPosition(x, y);
        }
        c.cont.setSize(lado, lado);
        c.cont.input.hitArea.setTo(0, 0, lado, lado);
        const t = this.textures.get(c.k).getSourceImage(), m = lado * 0.78, s = Math.min(m / t.width, m / t.height);
        c.dibujo.setDisplaySize(t.width * s, t.height * s);
        c.brillo.setDisplaySize(Math.round(lado * 0.4), Math.round(lado * 0.4));
        this.pintarCarta(c);
      });
    }

    pintarCarta(c) {
      const g = c.fondo, l = c.lado, r = Math.min(16, l * 0.16);
      g.clear();
      const cara = c.arriba || c.lista;
      g.fillStyle(cara ? (c.lista ? 0xDFF5D8 : 0xFFFFFF) : 0xA87BF0, 1);
      g.fillRoundedRect(-l / 2, -l / 2, l, l, r);
      g.lineStyle(3, c.lista ? 0x2E7D32 : 0x2E2A28, 1);
      g.strokeRoundedRect(-l / 2, -l / 2, l, l, r);
      c.dibujo.setVisible(cara);
      c.brillo.setVisible(!cara);
    }

    // Vuelta de la carta: se achica de costado, cambia de cara y vuelve.
    //
    // Cada carta se acuerda de SUS dos tweens y los corta antes de empezar
    // otro. Si no, dos vueltas encadenadas (se da vuelta y la tapan enseguida)
    // dejan dos tweens peleando por el mismo scaleX: la carta queda a medio
    // girar y, peor, la cara que se ve la decide el que termine último, así
    // que puede mostrar un dibujo que no es el que el juego cree que tiene.
    // De ahí salían las dos cartas iguales que no se aceptaban como pareja.
    voltear(c, arriba) {
      for (const t of [c.giroA, c.giroB]) if (t) t.remove();
      c.giroA = c.giroB = null;
      // Donde haya quedado, la cara se fija YA: el estado no espera al tween.
      c.arriba = arriba;
      c.giroA = this.tweens.add({
        targets: c.cont, scaleX: 0, duration: 120, ease: 'Sine.In',
        onComplete: () => {
          c.giroA = null;
          this.pintarCarta(c);
          c.giroB = this.tweens.add({
            targets: c.cont, scaleX: 1, duration: 140, ease: 'Sine.Out',
            onComplete: () => { c.giroB = null; c.cont.scaleX = 1; },
          });
        },
      });
    }

    tocar(c) {
      if (!this.jugando || this.fin || this.ocupado || c.lista || this.abiertas.includes(c)) return;
      this.abiertas.push(c);
      this.voltear(c, true);
      Ovi.sonar('salto');
      if (this.abiertas.length < 2) return;
      this.intentos++;
      this.tablero();
      const [a, b] = this.abiertas;
      if (a.k === b.k) {
        // También acá: hasta que no quedan marcadas como listas, un toque
        // sobre una de las dos la volvería a girar.
        this.ocupado = true;
        this.time.delayedCall(300, () => {
          this.ocupado = false;
          a.lista = b.lista = true;
          this.pintarCarta(a); this.pintarCarta(b);
          for (const x of [a, b]) this.tweens.add({ targets: x.cont, scale: 1.08, duration: 120, yoyo: true });
          this.encontradas++;
          Ovi.sumar('pareja'); Ovi.sonar('espiga'); Ovi.vibrar('suave');
          this.tablero();
          if (this.encontradas === this.cartas.length / 2) this.terminar(true);
        });
        this.abiertas = [];
      } else {
        this.ocupado = true;
        this.time.delayedCall(800, () => {
          this.voltear(a, false); this.voltear(b, false);
          this.abiertas = [];
          // Se suelta cuando la vuelta TERMINÓ, no cuando empieza. Soltarlo
          // antes dejaba entrar un toque sobre una carta que todavía estaba
          // girando.
          this.time.delayedCall(VUELTA_MS, () => { this.ocupado = false; });
        });
      }
    }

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

    tablero() {
      // Intentos con el máximo para ★★★: se ve cuánto margen queda.
      const n = this.cartas.length / 2;
      Ovi.tablero(Ovi.dato('carta', this.encontradas + ' / ' + n) + Ovi.dato('toque', this.intentos + ' / ' + hasta3(n)) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }

    terminar(todas) {
      if (this.fin) return;
      this.fin = true;
      const ms = Date.now() - this.inicio;
      const n = this.cartas.length / 2;
      let estrellas;
      if (todas) {
        estrellas = this.intentos <= hasta3(n) ? 3 : (this.intentos <= hasta2(n) ? 2 : 1);
        Ovi.sumar('completa');
      } else {
        const r = this.encontradas / n;
        estrellas = r >= 0.7 ? 2 : (r >= 0.3 ? 1 : 0);
      }
      const texto = todas ? Ovi.textoFin(estrellas, ['', '¡Las encontraste todas!', '¡Muy bien! Las encontraste todas', '¡Memoria perfecta!'])
        : Ovi.textoFin(estrellas, ['Se acabó el tiempo: ' + this.encontradas + ' de ' + n + ' parejas', '¡Casi! ' + this.encontradas + ' de ' + n + ' parejas', '¡Casi! ' + this.encontradas + ' de ' + n + ' parejas', '']);
      Ovi.sonar(todas ? 'ganar' : 'perder');
      Ovi.aviso(texto, 2.2);
      this.time.delayedCall(1300, () => {
        this.jugando = false;
        Ovi.fin({ gano: todas, estrellas, espigas: 0, talentos: 0, titulo: texto, datos: { parejas: this.encontradas, intentos: this.intentos },
          // Desafío: el tiempo desde que se repartió (gana el más rápido).
          marca: { ms, extra: this.intentos, completo: todas, datos: { parejas: this.encontradas } },
          consejo: todas ? '¡Hazlo en menos intentos!' : '¡Encuentra todas a tiempo!' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#8FD3F4', scene: [Memoria] });
  window.oviPrueba = { escena: () => escena };
})();
