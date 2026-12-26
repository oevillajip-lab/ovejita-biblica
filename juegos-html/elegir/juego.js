'use strict';
// =====================================================================
// Elegir — «¡Sube a los leones al arca!»: tocar los dibujos correctos entre
// varios. Los aciertos se marcan en verde; un error hace temblar el dibujo.
// Si el pedido es subir animales al arca, el arca se ve arriba y cada animal
// elegido camina hasta la puerta y entra. Tiene reloj (60 s los más chicos,
// 45 s el resto). Estrellas: sin errores ★★★, hasta 2 errores ★★, más ★;
// si se acaba el tiempo y ya estaban todos, ★★; la mitad, ★.
// Lo que pide cada parada (pedido, correctos, otros, destino) sale del mapa
// (mapa.json → paradas); los números, de games.config.web.elegir.
//
// Es UN SOLO juego, abierto desde los dos lados. La parada no lo copia: lo
// llama y le pasa su pedido, según el mundo donde esté. Suelto en minijuegos
// no hay parada, así que el pedido y los dibujos salen de una lista de rondas
// del servidor (juegos.json → elegir.rondas) y se elige una por partida.
//
// Siempre quedan al menos dos dibujos equivocados en la pantalla: si no, con
// cuatro correctos y cuatro lugares no habría nada que elegir.
// =====================================================================
(() => {
  const R = Ovi.R;
  const ajustes = () => (Ovi.datos.ajustes || {}).elegir || {};
  const num = (v, si) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : si);
  const facil = () => Ovi.parada.facil === true || (Ovi.datos.edad | 0) === 0;
  const segundos = () => num(Ovi.parada.segundos, num(facil() ? ajustes().segundos_facil : ajustes().segundos, facil() ? 60 : 45));
  // Cuántos dibujos hay en la pantalla. Sube de a uno cada tantos niveles,
  // despacio y con techo: son chicos.
  const total = () => Math.min(num(ajustes().cantidad_tope, facil() ? 6 : 9),
    num(facil() ? ajustes().cantidad_facil : ajustes().cantidad, facil() ? 4 : 6)
    + Math.floor((nivel() - 1) / num(facil()
        ? ajustes().niveles_por_paso_facil : ajustes().niveles_por_paso, facil() ? 5 : 3)));
  const columnas = () => num(facil() ? ajustes().columnas_facil : ajustes().columnas, facil() ? 2 : 3);
  // En un desafío el nivel lo pone el servidor, igual para los dos.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio'
    ? Number(Ovi.desafio.nivel) || 1
    : Ovi.datos.nivel) | 0);

  // La ronda: la de la parada si hay, y si no una del servidor. Se elige UNA
  // VEZ por partida; si se eligiera en cada consulta, el pedido de la portada
  // no sería el mismo que el del tablero.
  let elegida = null;
  const ronda = () => {
    if (elegida) return elegida;
    if (Array.isArray(Ovi.parada.correctos) && Ovi.parada.correctos.length) {
      elegida = { pedido: Ovi.parada.pedido, correctos: Ovi.parada.correctos,
                  otros: Ovi.parada.otros || [] };
      return elegida;
    }
    const lista = ((R.datos && R.datos.elegir && R.datos.elegir.rondas) || [])
      .filter((r) => r && Array.isArray(r.correctos) && r.correctos.length);
    elegida = lista.length ? lista[Math.floor(Ovi.azar() * lista.length)]
      : { pedido: '', correctos: [], otros: [] };
    return elegida;
  };
  const correctos = () => ronda().correctos || [];
  const otros = () => ronda().otros || [];
  const pedido = () => String(ronda().pedido || '¡Toca los correctos!');
  const alArca = () => {
    const p = pedido().toLowerCase();
    return Ovi.parada.destino === 'arca' || p.includes('arca') || p.includes('suban');
  };
  const ruta = (k) => (k.startsWith('assets/') ? k : 'assets/juegos/' + k + '.png');
  const estrellasDe = (errores) => (errores === 0 ? 3 : (errores <= 2 ? 2 : 1));

  function presentacion() {
    return {
      titulo: 'Elegir',
      historia: pedido(),
      consejos: [
        ['toque', 'Toca los dibujos que pide el mensaje de arriba.'],
        ['alerta', 'Si te equivocas, el dibujo tiembla.'],
        ['reloj', 'Tienes ' + segundos() + ' segundos.'],
        ['estrella', '{e3} sin errores · {e2} hasta 2 errores · {e1} con más.'],
      ],
      dibujo: R.img[ruta(correctos()[0] || '')] ? ruta(correctos()[0]) : 'assets/juegos/arca/completa.png',
      referencia: Ovi.parada.pedido ? '' : 'Génesis 7:9',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Elegir extends Phaser.Scene {
    constructor() { super('elegir'); }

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
      this.fichas = [];
      this.pintarFondo();
      this.scale.on('resize', () => { this.pintarFondo(); if (this.fichas.length) this.ubicar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    pintarFondo() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.fondo.clear();
      Ovi.degrade(this.fondo, 0, 0, W, H, 0xBFE8FF, 0xFFF6D8);
    }

    // Dibujos que falten (los de la parada) se cargan antes de repartir.
    empezar() {
      const claves = [...correctos(), ...otros()].map(ruta);
      const faltan = claves.filter((k) => !this.textures.exists(k));
      if (!faltan.length) return this.repartir();
      for (const k of faltan) this.load.image(k, Ovi.ruta(k));
      this.load.once('complete', () => this.repartir());
      this.load.start();
    }

    mezclar(a) {
      for (let i = a.length - 1; i > 0; i--) {
        const j = Math.floor(Ovi.azar() * (i + 1));
        [a[i], a[j]] = [a[j], a[i]];
      }
      return a;
    }

    repartir() {
      for (const f of this.fichas) f.cont.destroy();
      if (this.arca) { this.arca.destroy(); this.arca = null; }
      this.fichas = [];
      const hay = correctos().filter((k) => this.textures.exists(ruta(k)));
      const sobran = this.mezclar(otros().filter((k) => this.textures.exists(ruta(k))).slice());
      // Se dejan siempre al menos dos equivocados: con cuatro correctos en
      // cuatro lugares no habría nada que elegir.
      const cuantos = Math.max(1, Math.min(hay.length,
        total() - num(ajustes().equivocados_minimos, 2)));
      const buenos = this.mezclar(hay.slice()).slice(0, cuantos);
      const items = this.mezclar([...buenos, ...sobran.slice(0, Math.max(0, total() - buenos.length))]);
      this.buenos = new Set(buenos);
      this.encontrados = 0;
      this.errores = 0;
      this.fin = false;
      this.caminantes = [];
      this.pasado = 0;
      this.limite = segundos();
      this.inicio = Date.now();
      items.forEach((k, i) => this.fichas.push(this.ficha(k, i)));
      if (alArca() && this.textures.exists('assets/juegos/arca/completa.png')) {
        this.arca = this.add.image(0, 0, 'assets/juegos/arca/completa.png').setDepth(1);
      }
      this.ubicar();
      this.tablero();
      this.jugando = true;
    }

    ficha(k, i) {
      const cont = this.add.container(0, 0).setDepth(2);
      const fondo = this.add.graphics();
      const dibujo = this.add.image(0, 0, ruta(k));
      const marca = this.add.image(0, 0, 'assets/iconos/check.png').setDisplaySize(32, 32).setOrigin(1, 0).setVisible(false);
      cont.add([fondo, dibujo, marca]);
      cont.setInteractive(new Phaser.Geom.Rectangle(0, 0, 10, 10), Phaser.Geom.Rectangle.Contains);
      const f = { k, cont, fondo, dibujo, marca, hallado: false, mal: false, oculto: false };
      cont.on('pointerdown', () => this.tocar(f));
      return f;
    }

    ubicar() {
      const n = this.fichas.length, cols = columnas(), filas = Math.ceil(n / cols);
      const W = this.W, H = this.H, arriba = 70 + (this.arca ? Math.min(170, H * 0.22) : 0), margen = 16, gap = 14;
      const lado = Math.min((W - margen * 2 - gap * (cols - 1)) / cols, (H - arriba - margen - gap * (filas - 1)) / filas);
      const ancho = lado * cols + gap * (cols - 1), alto = lado * filas + gap * (filas - 1);
      const x0 = (W - ancho) / 2, y0 = arriba + (H - arriba - margen - alto) / 2;
      this.lado = lado;
      if (this.arca) {
        const t = this.textures.get('assets/juegos/arca/completa.png').getSourceImage();
        const h = Math.min(170, H * 0.22), s = Math.min((W - 48) / t.width, h / t.height);
        this.arca.setDisplaySize(t.width * s, t.height * s).setPosition(W / 2, 70 + h / 2);
        this.puerta = { x: W / 2, y: 70 + h - 34 };
      }
      this.fichas.forEach((f, i) => {
        const c = i % cols, r = Math.floor(i / cols);
        f.base = { x: x0 + c * (lado + gap), y: y0 + r * (lado + gap) };
        f.cont.setPosition(f.base.x, f.base.y);
        f.cont.setSize(lado, lado);
        f.cont.input.hitArea.setTo(0, 0, lado, lado);
        const t = this.textures.get(ruta(f.k)).getSourceImage(), m = lado * 0.72, s = Math.min(m / t.width, m / t.height);
        f.dibujo.setDisplaySize(t.width * s, t.height * s).setPosition(lado / 2, lado / 2);
        f.marca.setPosition(lado - 6, 4);
        this.pintarFicha(f);
      });
    }

    pintarFicha(f) {
      const g = f.fondo, l = this.lado;
      g.clear();
      g.fillStyle(f.hallado ? 0xDFF5D8 : (f.mal ? 0xFDE0DE : 0xFFFFFF), 1);
      g.fillRoundedRect(0, 0, l, l, 22);
      g.lineStyle(3, f.hallado ? 0x2E7D32 : (f.mal ? 0xC62828 : 0x2E2A28), 1);
      g.strokeRoundedRect(0, 0, l, l, 22);
      f.marca.setVisible(f.hallado);
      f.dibujo.setAlpha(f.oculto ? 0.15 : 1);
    }

    tocar(f) {
      if (!this.jugando || this.fin || f.hallado) return;
      if (this.buenos.has(f.k)) {
        f.hallado = true;
        this.encontrados++;
        Ovi.sonar('acierto'); Ovi.vibrar('suave');
        // Cada acierto se le informa al servidor, que pone cuánto vale.
        Ovi.sumar('acierto');
        this.pintarFicha(f);
        if (this.puerta) this.caminar(f);
        this.tablero();
        if (this.encontrados === this.buenos.size) this.terminar(true);
      } else {
        this.errores++;
        f.mal = true;
        Ovi.sonar('error'); Ovi.vibrar('golpe');
        this.pintarFicha(f);
        this.tweens.add({ targets: f.cont, x: { from: f.base.x - 10, to: f.base.x + 10 }, duration: 60, yoyo: true, repeat: 3,
          onComplete: () => { f.cont.setX(f.base.x); f.mal = false; this.pintarFicha(f); } });
        this.tablero();
      }
    }

    // El animal camina hasta la puerta del arca, achicándose, y entra.
    caminar(f) {
      const t = this.textures.get(ruta(f.k)).getSourceImage(), tam = Math.min(90, this.lado * 0.7);
      const s = Math.min(tam / t.width, tam / t.height);
      const im = this.add.image(f.base.x + this.lado / 2, f.base.y + this.lado / 2, ruta(f.k)).setDepth(6).setDisplaySize(t.width * s, t.height * s);
      f.oculto = true; this.pintarFicha(f);
      const des = { u: 0 };
      const x0 = im.x, y0 = im.y, w0 = im.displayWidth, h0 = im.displayHeight;
      im.setFlipX(this.puerta.x < x0);
      this.tweens.add({ targets: des, u: 1, duration: 1600, ease: 'Linear',
        onUpdate: () => {
          const u = des.u, esc = 1 - 0.55 * u;
          im.setPosition(x0 + (this.puerta.x - x0) * u, y0 + (this.puerta.y - y0) * u - Math.abs(Math.sin(u * Math.PI * 8)) * 10);
          im.setDisplaySize(w0 * esc, h0 * esc);
          im.setAlpha(u > 0.85 ? (1 - u) / 0.15 : 1);
        },
        onComplete: () => im.destroy() });
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      this.pasado += dms / 1000;
      const g = this.barra; g.clear();
      const W = this.W, k = Math.max(0, 1 - this.pasado / this.limite);
      g.fillStyle(0xFFFFFF, 0.85); g.fillRoundedRect(16, 50, W - 32, 12, 6);
      g.fillStyle(k > 0.25 ? 0x43A047 : 0xE53935, 1); g.fillRoundedRect(16, 50, (W - 32) * k, 12, 6);
      g.lineStyle(2, 0x2E2A28, 1); g.strokeRoundedRect(16, 50, W - 32, 12, 6);
      if (this.pasado >= this.limite) this.terminar(false);
    }

    tablero() {
      Ovi.tablero('<span>' + pedido() + '</span>' + Ovi.dato('estrella', this.encontrados + ' / ' + this.buenos.size));
    }

    terminar(todos) {
      if (this.fin) return;
      this.fin = true;
      let estrellas;
      if (todos) estrellas = estrellasDe(this.errores);
      else {
        const r = this.encontrados / Math.max(1, this.buenos.size);
        estrellas = r >= 0.99 ? 2 : (r >= 0.5 ? 1 : 0);
      }
      const texto = Ovi.textoFin(estrellas, ['Se acabó el tiempo', '¡Bien! Encontraste ' + this.encontrados, '¡Muy bien!', '¡Perfecto, sin errores!']);
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.6);
      // Si los animales van al arca, se espera a que entren.
      this.time.delayedCall(todos && this.puerta ? 1800 : 900, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, espigas: 0, talentos: 0, titulo: texto, datos: { errores: this.errores },
          marca: { ms: Date.now() - this.inicio, extra: this.errores, completo: todos, datos: { errores: this.errores } },
          consejo: '¡Elige solo lo que pide el mensaje!' });
      });
    }
  }

  // Solo vale abierto suelto: adentro de la app los pone el servidor.
  Ovi.pesos({ acierto: 5 });
  Ovi.phaser({ backgroundColor: '#BFE8FF', scene: [Elegir] });
  // Para probarlo desde afuera (navegador sin manos).
  window.oviPrueba = { escena: () => escena, ronda, total, segundos, nivel, correctos, otros };
})();
