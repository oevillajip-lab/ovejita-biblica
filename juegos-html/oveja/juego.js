'use strict';
// =====================================================================
// La oveja perdida (Lucas 15) — como la viborita: la ovejita del jugador
// va juntando a las ovejitas perdidas y cada una se suma a la fila, que
// crece y va cada vez más rápido. También aparecen espigas (y, muy de vez
// en cuando, un talento) que se cobran al terminar. Hay que guiarla con las
// 4 flechas (o deslizando el dedo); chocar con el borde o con la propia
// fila termina el juego (los más chicos no pierden: giran).
// Estrellas: meta ★★★, 60 % ★★, 30 % ★. Todo se cambia desde el servidor
// (games.config.web.oveja): metas, segundos y velocidad por edad.
//
// Se abre desde los dos lados: suelto en minijuegos y desde una parada de la
// Aventura. Es el mismo juego; este no necesita que la parada le pase nada,
// porque las ovejitas perdidas las pone él.
//
// La meta sube con el nivel, pero despacio y con techo: son chicos.
// =====================================================================
(() => {
  const R = Ovi.R;
  const COLS = 8, FILAS = 11;
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  const ajustes = () => (Ovi.datos.ajustes || {}).oveja || {};
  const porEdad = (clave, defecto) => {
    const v = ajustes()[clave];
    const x = Array.isArray(v) ? Number(v[edad()]) : NaN;
    return Number.isFinite(x) && x > 0 ? x : defecto[edad()];
  };
  // En un desafío el nivel lo pone el servidor, igual para los dos.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio'
    ? Number(Ovi.desafio.nivel) || 1
    : Ovi.datos.nivel) | 0);
  const numero = (v, si) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : si);
  // Cuántas ovejitas hay que juntar: la base de su edad más lo que suma el
  // nivel, de a una cada tantos niveles y nunca por encima del techo.
  const meta = () => Math.min(numero(ajustes().meta_tope, edad() === 0 ? 12 : 30),
    porEdad('metas', [6, 10, 14, 18])
    + Math.floor((nivel() - 1) / numero(edad() === 0
        ? ajustes().niveles_por_paso_facil : ajustes().niveles_por_paso,
        edad() === 0 ? 5 : 3)));
  const segundos = () => porEdad('segundos', [60, 70, 80, 80]);
  const pasoBase = () => porEdad('paso', [0.42, 0.34, 0.27, 0.22]);
  const pasoMin = () => porEdad('paso_min', [0.11, 0.11, 0.11, 0.11]);
  const quien = () => (Ovi.datos.personaje === 'ovejito' ? 'carnerito' : 'ovejita');
  const cabeza = (estilo) => 'assets/juegos/lado/' + quien() + '-cabeza' + (estilo ? '-' + estilo : '') + '.png';
  const PESOS = (R.datos && R.datos.recolectar) || { espiga: 12, talento: 1 };
  const ICONO = { espiga: 'assets/juegos/honda/premio-espiga.png', talento: 'assets/juegos/mundo/talento.png' };
  const DIR = { izq: [-1, 0], der: [1, 0], arriba: [0, -1], abajo: [0, 1] };

  function presentacion() {
    return {
      titulo: 'La oveja perdida',
      referencia: 'Lucas 15',
      historia: 'Una ovejita se perdió. ¡Guía a tu ovejita para encontrar a las ' + meta() + ' perdidas!',
      consejos: [
        ['flechas', 'Usa las flechas de abajo, o desliza el dedo, para girar.'],
        ['alerta', 'No choques con el borde ni con tu propia fila' + (edad() === 0 ? ' (tranquilo: si chocas, solo giras).' : '.')],
        ['reloj', 'Tienes ' + segundos() + ' segundos.'],
        ['estrella', '{e3} todas · {e2} el 60 % · {e1} el 30 %. Las espigas y talentos se suman a tu premio.'],
      ],
      dibujo: 'assets/juegos/animales/oveja.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Oveja extends Phaser.Scene {
    constructor() { super('oveja'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      for (const k of Object.values(ICONO)) if (!R.img[k]) this.load.image(k, Ovi.ruta(k));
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
      this.cuerpo = [];
      this.pintarFondo();
      this.scale.on('resize', () => { this.pintarFondo(); if (this.cabeza) this.dibujar(); });
      // Deslizar el dedo también gira.
      let ini = null;
      this.input.on('pointerdown', (p) => { ini = { x: p.worldX, y: p.worldY }; });
      this.input.on('pointerup', (p) => {
        if (!ini) return;
        const dx = p.worldX - ini.x, dy = p.worldY - ini.y;
        ini = null;
        if (Math.max(Math.abs(dx), Math.abs(dy)) < 24) return;
        this.girar(Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'der' : 'izq') : (dy > 0 ? 'abajo' : 'arriba'));
      });
      Ovi.controles({
        izq: (s) => s && this.girar('izq'), der: (s) => s && this.girar('der'),
        arriba: (s) => s && this.girar('arriba'), abajo: (s) => s && this.girar('abajo'),
      });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    pintarFondo() {
      const W = Ovi.ancho(), H = Ovi.alto();
      this.W = W; this.H = H;
      this.fondo.clear();
      Ovi.degrade(this.fondo, 0, 0, W, H, 0xBFE8FF, 0xE8F7FF);
      // El campo: debajo de la tablero y arriba de los botones (el rombo
      // ocupa unas 3 alturas de botón, abajo al centro).
      const b = Math.min(78, Math.min(W, H) * 0.18);
      const libreAbajo = b * 3.1 + 18, arriba = 74;
      const alto = H - arriba - libreAbajo, ancho = W - 24;
      this.cel = Math.max(10, Math.floor(Math.min(ancho / COLS, alto / FILAS)));
      this.x0 = Math.round((W - this.cel * COLS) / 2);
      this.y0 = Math.round(arriba + (alto - this.cel * FILAS) / 2);
      const g = this.fondo, c = this.cel;
      for (let y = 0; y < FILAS; y++) for (let x = 0; x < COLS; x++) {
        g.fillStyle((x + y) % 2 ? 0x8BC34A : 0x9CCC65, 1);
        g.fillRect(this.x0 + x * c, this.y0 + y * c, c, c);
      }
      g.lineStyle(3, 0x5D4037, 1);
      g.strokeRoundedRect(this.x0 - 1, this.y0 - 1, c * COLS + 2, c * FILAS + 2, 8);
    }

    empezar() {
      for (const s of this.cuerpo) s.destroy();
      for (const s of [this.cabeza, this.oveja, this.premioImg]) if (s) s.destroy();
      this.cuerpo = [];
      this.serpiente = [[4, 6], [4, 7], [4, 8]];
      this.dir = 'arriba'; this.sig = 'arriba';
      this.cabeza = this.add.image(0, 0, cabeza('guino')).setDepth(4);
      this.oveja = this.add.image(0, 0, 'assets/juegos/animales/oveja.png').setDepth(2);
      this.premioImg = null;
      this.premio = null;
      this.encontradas = 0; this.espigas = 0; this.talentos = 0;
      this.pasado = 0; this.acum = 0;
      this.proximoPremio = 4;
      this.gestoHasta = 0;
      this.fin = false;
      this.inicio = Date.now();
      this.ponerOveja();
      this.dibujar();
      this.tablero();
      this.jugando = true;
      Ovi.aviso('Usa las flechas o desliza el dedo', 2.4);
    }

    libre() {
      let p;
      do {
        p = [Math.floor(Ovi.azar() * COLS), Math.floor(Ovi.azar() * FILAS)];
      } while (this.serpiente.some((s) => s[0] === p[0] && s[1] === p[1])
        || (this.ovejaPos && this.ovejaPos[0] === p[0] && this.ovejaPos[1] === p[1])
        || (this.premio && this.premio.p[0] === p[0] && this.premio.p[1] === p[1]));
      return p;
    }

    ponerOveja() { this.ovejaPos = null; this.ovejaPos = this.libre(); }

    girar(d) {
      if (!this.jugando || this.fin) return;
      const a = DIR[d], b = DIR[this.dir];
      if (a[0] === -b[0] && a[1] === -b[1]) return;
      this.sig = d;
    }

    paso() { return Math.max(pasoMin(), pasoBase() - this.encontradas * 0.012); }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.05, dms / 1000);
      this.pasado += dt;
      this.acum += dt;
      if (this.pasado >= segundos()) return this.terminar();
      // Premios (espiga o talento) que aparecen un rato.
      if (!this.premio && this.pasado >= this.proximoPremio) {
        const total = Object.values(PESOS).reduce((a, b) => a + b, 0);
        let r = Ovi.azar() * total, que = 'espiga';
        for (const [k, v] of Object.entries(PESOS)) { if (r < v) { que = k; break; } r -= v; }
        this.premio = { que, p: this.libre(), hasta: this.pasado + 7 };
        if (this.premioImg) this.premioImg.destroy();
        this.premioImg = this.add.image(0, 0, ICONO[que] || ICONO.espiga).setDepth(2);
      } else if (this.premio && this.pasado > this.premio.hasta) {
        this.quitarPremio();
        this.proximoPremio = this.pasado + 2 + Ovi.azar() * 3;
      }
      const g = this.barra; g.clear();
      const W = this.W, k = Math.max(0, 1 - this.pasado / segundos());
      g.fillStyle(0xFFFFFF, 0.85); g.fillRoundedRect(16, 50, W - 32, 12, 6);
      g.fillStyle(k > 0.25 ? 0x43A047 : 0xE53935, 1); g.fillRoundedRect(16, 50, (W - 32) * k, 12, 6);
      g.lineStyle(2, 0x2E2A28, 1); g.strokeRoundedRect(16, 50, W - 32, 12, 6);
      if (this.acum < this.paso()) { this.tablero(); return; }
      this.acum = 0;
      this.dir = this.sig;
      const d = DIR[this.dir], c = this.serpiente[0];
      const cab = [c[0] + d[0], c[1] + d[1]];
      const pared = cab[0] < 0 || cab[0] >= COLS || cab[1] < 0 || cab[1] >= FILAS;
      const propio = this.serpiente.slice(0, -1).some((s) => s[0] === cab[0] && s[1] === cab[1]);
      if (pared || propio) {
        Ovi.sonar('tuf'); Ovi.vibrar('golpe');
        if (edad() === 0) {
          // Los más chicos no pierden: giran hacia un lado.
          const giros = { arriba: 'der', der: 'abajo', abajo: 'izq', izq: 'arriba' };
          this.sig = giros[this.dir];
          this.gesto('guino', 0.6);
          this.dibujar();
          return;
        }
        return this.terminar();
      }
      this.serpiente.unshift(cab);
      if (this.premio && cab[0] === this.premio.p[0] && cab[1] === this.premio.p[1]) {
        if (this.premio.que === 'talento') { this.talentos++; Ovi.sonar('moneda'); } else { this.espigas++; Ovi.sonar('espiga'); }
        Ovi.vibrar('suave');
        this.quitarPremio();
        this.proximoPremio = this.pasado + 3 + Ovi.azar() * 3;
        this.gesto('feliz', 0.7);
      }
      if (cab[0] === this.ovejaPos[0] && cab[1] === this.ovejaPos[1]) {
        this.encontradas++;
        // Cada ovejita juntada se le informa al servidor, que pone cuánto
        // vale y cuántas acepta por minuto.
        Ovi.sumar('oveja');
        Ovi.sonar('premio'); Ovi.vibrar('suave');
        this.gesto('feliz', 0.8);
        if (this.encontradas >= meta()) { this.dibujar(); return this.terminar(); }
        this.ponerOveja();
      } else {
        this.serpiente.pop();
      }
      this.dibujar();
      this.tablero();
    }

    quitarPremio() { this.premio = null; if (this.premioImg) { this.premioImg.destroy(); this.premioImg = null; } }

    gesto(estilo, seg) { this.estilo = estilo; this.gestoHasta = this.pasado + seg; }

    centro(p) { return [this.x0 + (p[0] + 0.5) * this.cel, this.y0 + (p[1] + 0.5) * this.cel]; }

    ajustar(img, lado) {
      const t = this.textures.get(img.texture.key).getSourceImage(), s = Math.min(lado / t.width, lado / t.height);
      img.setDisplaySize(t.width * s, t.height * s);
    }

    dibujar() {
      const c = this.cel;
      // La fila: una cabecita feliz por cada ovejita que se sumó.
      while (this.cuerpo.length < this.serpiente.length - 1) this.cuerpo.push(this.add.image(0, 0, cabeza('feliz')).setDepth(3));
      while (this.cuerpo.length > this.serpiente.length - 1) this.cuerpo.pop().destroy();
      this.cuerpo.forEach((im, i) => {
        const [x, y] = this.centro(this.serpiente[i + 1]);
        this.ajustar(im, c * 0.95);
        im.setPosition(x, y);
        // Mira hacia donde va la de adelante.
        const ant = this.serpiente[i], yo = this.serpiente[i + 1];
        im.setFlipX(ant[0] < yo[0]);
      });
      const h = this.serpiente[0], [hx, hy] = this.centro(h);
      const estilo = this.estilo && this.pasado <= this.gestoHasta ? this.estilo : 'guino';
      this.cabeza.setTexture(cabeza(estilo === 'feliz' ? 'feliz' : 'guino'));
      this.ajustar(this.cabeza, c * 1.2);
      this.cabeza.setPosition(hx, hy);
      this.cabeza.setFlipX(this.dir === 'izq');
      this.cabeza.setAngle(this.dir === 'arriba' ? -90 : (this.dir === 'abajo' ? 90 : 0));
      if (this.dir === 'arriba' || this.dir === 'abajo') this.cabeza.setFlipX(false);
      const [ox, oy] = this.centro(this.ovejaPos);
      this.ajustar(this.oveja, c * 0.95);
      this.oveja.setPosition(ox, oy);
      if (this.premio && this.premioImg) {
        const [px, py] = this.centro(this.premio.p);
        this.ajustar(this.premioImg, c * 0.9);
        this.premioImg.setPosition(px, py);
      }
    }

    tablero() {
      const resta = Math.max(0, Math.ceil(segundos() - this.pasado));
      Ovi.tablero(Ovi.dato('puntos', this.encontradas + ' / ' + meta()) + Ovi.dato('reloj', resta + ' s')
        + (this.espigas ? Ovi.dato('espiga', this.espigas) : '') + (this.talentos ? Ovi.dato('talento', this.talentos) : ''));
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      const r = this.encontradas / meta();
      const estrellas = r >= 1 ? 3 : (r >= 0.6 ? 2 : (r >= 0.3 ? 1 : 0));
      const texto = Ovi.textoFin(estrellas, ['Se acabó el juego', '¡Bien! Juntaste ' + this.encontradas, '¡Muy bien! Juntaste ' + this.encontradas, '¡Encontraste a todas las ovejitas!']);
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.6);
      this.time.delayedCall(900, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, espigas: this.espigas, talentos: this.talentos, titulo: texto, datos: { ovejas: this.encontradas },
          marca: { ms: Date.now() - this.inicio, puntos: this.encontradas,
            extra: this.encontradas, completo: estrellas === 3,
            datos: { ovejas: this.encontradas } },
          consejo: 'Planea tu camino: ¡no te encierres con tu propia fila!' });
      });
    }
  }

  // Solo vale abierto suelto: adentro de la app los pone el servidor.
  Ovi.pesos({ oveja: 6 });
  Ovi.phaser({ backgroundColor: '#BFE8FF', scene: [Oveja] });
  // Para probarlo desde afuera (navegador sin manos).
  window.oviPrueba = { escena: () => escena, meta, segundos, nivel, paso: pasoBase };
})();
