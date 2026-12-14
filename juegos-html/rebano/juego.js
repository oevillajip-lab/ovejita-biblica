'use strict';
// =====================================================================
// Junta tu rebaño (Lucas 15:4-6) — la ovejita sale a buscar a las ovejas
// perdidas. Se maneja con el círculo de la izquierda (palanca); cerca de una
// oveja se mantiene apretado el botón A hasta llenar el anillo y la oveja se
// suma a la fila que te sigue. Con todas, se abre el corral: hay que
// llevarlas adentro. Son 3 niveles (4/6/8 ovejas; 4/5/6 los más chicos).
// Las ovejas sueltas se asustan si te acercas demasiado: acércate despacio.
// Salen espigas (y, a veces, una lámpara) que se cobran al pasar por encima.
// Estrellas: cada nivel completo vale una; los 3 niveles ★★★.
// Desafío: tiempo fijo, ovejas sin fin y gana quien junta más.
// Todo (corral, colores de oveja, velocidades, ovejas por nivel) se cambia
// desde el servidor: juegos.json → rebano y games.config.web.rebano.
// =====================================================================
(() => {
  const R = Ovi.R;
  const D = () => (R.datos && R.datos.rebano) || {};
  const ajustes = () => (Ovi.datos.ajustes || {}).rebano || {};
  const num = (v, si) => (Number.isFinite(Number(v)) ? Number(v) : si);
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  const nivelBase = () => Math.max(1, Ovi.datos.nivel | 0 || 1);
  const porEdad = (clave, defecto) => {
    const v = ajustes()[clave];
    return Array.isArray(v) && Number.isFinite(Number(v[edad()])) ? Number(v[edad()]) : defecto[edad()];
  };
  const NIVELES = 3;
  const desafio = () => Ovi.modo() === 'desafio';
  const segundosDesafio = () => num((Ovi.desafio || {}).segundos, 60);
  const corral = (k, si) => num((D().corral || {})[k], si);
  const velocidad = () => porEdad('velocidad', [0.34, 0.38, 0.42, 0.44]);
  const radioJuntar = () => porEdad('radio_juntar', [0.27, 0.25, 0.23, 0.22]);
  const tiempoCarga = () => porEdad('tiempo_carga', [0.8, 1.0, 1.15, 1.25]);
  const RADIO_ESCAPE = 0.34;
  const MIN_X = 0.05, MAX_X = 0.95, MIN_Y = 0.47, MAX_Y = 0.84;
  const PROP_CORRAL = 253 / 420;
  const mundo = (k) => 'assets/juegos/mundo/' + k + '.png';

  function presentacion() {
    return {
      titulo: 'Junta tu rebaño',
      referencia: 'Lucas 15:4-6',
      historia: 'Jesús contó que un buen pastor deja todo para buscar a cada oveja perdida, y cuando la encuentra se alegra mucho. ¡Ayuda a tu ovejita a juntar todo el rebaño y llevarlo al corral!',
      consejos: [
        ['joystick', 'Mueve a tu ovejita con el círculo de la izquierda.'],
        ['A', 'Cerca de una oveja, mantén el botón A hasta llenar el anillo.'],
        ['alerta', 'Si te acercas muy rápido, las ovejas se asustan y huyen.'],
        ['puerta', 'Con todas, entra al corral. ¡Son 3 niveles!'],
      ],
      dibujo: mundo('oveja-1'),
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Rebano extends Phaser.Scene {
    constructor() { super('rebano'); }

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
      this.guias = this.add.graphics().setDepth(5000);
      this.joy = { x: 0, y: 0 }; this.dedo = null; this.apretando = false;
      this.input.on('pointerdown', (p) => this.dedoAbajo(p));
      this.input.on('pointermove', (p) => { if (p.id === this.dedo) this.moverJoy(p); });
      const suelta = (p) => { if (p.id === this.dedo) { this.dedo = null; this.joy = { x: 0, y: 0 }; } };
      this.input.on('pointerup', suelta); this.input.on('pointerupoutside', suelta);
      this.scale.on('resize', () => this.medir());
      Ovi.controles({ a: (s) => { this.apretando = !!s; }, aTexto: 'juntar' });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      this.medir();
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    medir() {
      this.W = Ovi.ancho(); this.H = Ovi.alto();
      this.rJoy = Math.min(this.W, this.H) * 0.13;
      this.cJoy = { x: this.rJoy * 1.5, y: this.H - this.rJoy * 1.6 };
      this.pintarFondo();
    }

    pintarFondo() {
      const g = this.fondo, W = this.W, H = this.H;
      g.clear();
      Ovi.degrade(g, 0, 0, W, H * 0.5, 0x9AD7F5, 0xDDF3FF);
      Ovi.degrade(g, 0, H * 0.4, W, H * 0.6, 0x9CD86B, 0x6FBF4A);
      g.fillStyle(0xDDF3FF, 1); g.fillEllipse(W / 2, H * 0.4, W * 1.1, 60);
      g.fillStyle(0x9CD86B, 1); g.fillEllipse(W / 2, H * 0.4 + 6, W * 1.1, 60);
    }

    // ---- geometría (todo en 0..1 del ancho y del alto; las distancias se miden en anchos) ----
    dist(a, b) { const dy = (a.y - b.y) * this.H / this.W; return Math.hypot(a.x - b.x, dy); }
    hacia(a, b) { return { x: b.x - a.x, y: (b.y - a.y) * this.H / this.W }; }
    avanzar(p, dir, paso) {
      const l = Math.hypot(dir.x, dir.y);
      if (l < 1e-6) return { x: p.x, y: p.y };
      return { x: p.x + dir.x / l * paso, y: p.y + dir.y / l * paso * this.W / this.H };
    }
    enPasto(p) { return { x: Math.max(MIN_X, Math.min(MAX_X, p.x)), y: Math.max(MIN_Y, Math.min(MAX_Y, p.y)) }; }
    get corralAncho() { return Math.max(0.3, Math.min(0.9, corral('ancho', 0.62))); }
    get corralArriba() { return Math.max(0.4, Math.min(0.75, corral('arriba', 0.5))); }
    enCorral(ix, iy) {
      const ancho = this.corralAncho, alto = ancho * PROP_CORRAL * this.W / this.H;
      return { x: 0.5 - ancho / 2 + ix * ancho, y: this.corralArriba + iy * alto };
    }
    get puerta() { return this.enCorral(corral('puerta_x', 0.65), corral('puerta_y', 0.95)); }
    get lugarOvi() { return this.enCorral(corral('ovi_x', 0.6), corral('ovi_y', 0.66)); }
    get corralAbajo() { return this.enCorral(0, 1).y; }
    lugarAdentro(i) { const col = i % 4, fila = Math.floor(i / 4) % 3; return this.enCorral(0.38 + col * 0.11 + (fila % 2 ? 0.05 : 0), 0.5 + fila * 0.09); }

    // ---- palanca ----
    dedoAbajo(p) {
      if (!this.jugando || this.fin) return;
      // El dedo en puntos de pantalla (worldX/Y): p.x/p.y vienen en píxeles del teléfono.
      if (p.worldX < this.W * 0.55 && p.worldY > this.H * 0.45 && this.dedo === null) { this.dedo = p.id; this.moverJoy(p); }
    }
    moverJoy(p) {
      const dx = (p.worldX - this.cJoy.x) / this.rJoy, dy = (p.worldY - this.cJoy.y) / this.rJoy, l = Math.hypot(dx, dy);
      this.joy = l > 1 ? { x: dx / l, y: dy / l } : { x: dx, y: dy };
    }

    // ---- partida ----
    empezar() {
      for (const o of this.ovejas || []) o.im.destroy();
      for (const p of this.premios || []) p.im.destroy();
      if (this.ovi) this.ovi.c.destroy();
      for (const c of this.corralIm || []) c.destroy();
      this.corralIm = [];
      this.ovejas = []; this.premios = []; this.rastro = [];
      this.ovi = Ovi.ovejaLado(this, this.W * 0.15, 10);
      this.pos = { x: 0.5, y: 0.7 }; this.cara = 1; this.moviendo = false;
      this.reloj = 0; this.espigas = 0; this.lamps = 0; this.lamparaSalio = false;
      this.fin = false; this.inicio = Date.now(); this.ultimaMs = 0;
      this.premioEn = 3; this.carga = 0; this.cerca = null;
      this.pasoOvi = 0; this.quietaT = 0; this.terminaT = -1;
      this.corralAbierto = false; this.cerrado = false; this.adentro = false;
      this.juntadas = 0; this.nivel = 0;
      if (desafio()) {
        this.resta = segundosDesafio();
        this.porEntrar = 4; this.entraEn = 0.3;
        Ovi.aviso('¡Junta todas las que puedas!', 1.6);
      } else this.empezarNivel(0);
      this.jugando = true;
    }

    empezarNivel(n) {
      this.nivel = n;
      const extra = Math.min(3, Math.floor(Math.max(0, nivelBase() - 1) / 3));
      const base = edad() === 0 ? [4, 5, 6] : [4, 6, 8];
      this.meta = base[n] + (n === 0 ? 0 : extra);
      this.resta = (25 + this.meta * 4) * [1.4, 1.2, 1.0, 1.0][edad()];
      this.juntadas = 0;
      for (const o of this.ovejas) o.im.destroy();
      for (const p of this.premios) p.im.destroy();
      for (const c of this.corralIm) c.destroy();
      this.ovejas = []; this.premios = []; this.rastro = []; this.corralIm = [];
      this.corralAbierto = this.cerrado = this.adentro = false;
      this.pasoOvi = 0; this.terminaT = -1; this.carga = 0;
      this.porEntrar = this.meta; this.entraEn = 0.6;
      Ovi.aviso('Nivel ' + (n + 1) + ': junta ' + this.meta + ' ovejas', 1.8);
    }

    entraOveja() {
      const izq = Ovi.azar() < 0.5;
      const y = MIN_Y + 0.04 + Ovi.azar() * (MAX_Y - MIN_Y - 0.08);
      const colores = D().colores_de_oveja || [''];
      const color = colores[Math.floor(Ovi.azar() * colores.length)] || '';
      const destino = { x: 0.15 + Ovi.azar() * 0.7, y: MIN_Y + 0.03 + Ovi.azar() * (MAX_Y - MIN_Y - 0.06) };
      const im = this.add.image(0, 0, mundo('oveja-1')).setOrigin(0.5, 1);
      this.ovejas.push({ pos: { x: izq ? -0.08 : 1.08, y }, color, destino, estado: 'entrando', cara: izq ? 1 : -1, lugar: 0, pausa: 0, paseo: 0, rumbo: { x: 0, y: 0 }, enPuerta: false, im });
    }

    entrarOvejas(dt) {
      if (this.corralAbierto) return;
      if (desafio()) {
        const sueltas = this.ovejas.filter((o) => o.estado === 'entrando' || o.estado === 'libre').length;
        if (sueltas < 4 && this.porEntrar === 0) this.porEntrar = 1;
      }
      if (this.porEntrar <= 0) return;
      this.entraEn -= dt;
      if (this.entraEn <= 0) { this.entraOveja(); this.porEntrar--; this.entraEn = 0.7; }
    }

    moverOvi(dt) {
      if (this.corralAbierto && (this.adentro || this.pasoOvi > 0)) {
        const meta = this.pasoOvi === 0 ? this.puerta : this.lugarOvi;
        if (this.pasoOvi < 2) {
          const dir = this.hacia(this.pos, meta), paso = velocidad() * dt;
          if (Math.hypot(dir.x, dir.y) <= paso) { this.pos = { ...meta }; this.pasoOvi++; if (this.pasoOvi === 2) this.quietaT = this.reloj; }
          else { this.pos = this.avanzar(this.pos, dir, paso); if (Math.abs(dir.x) > 0.001) this.cara = dir.x > 0 ? 1 : -1; }
        }
        this.moviendo = this.pasoOvi < 2;
        this.anotarRastro();
        return;
      }
      this.moviendo = Math.hypot(this.joy.x, this.joy.y) > 0.15;
      if (this.moviendo) {
        const antes = this.pos, f = Math.hypot(this.joy.x, this.joy.y);
        this.pos = this.enPasto(this.avanzar(this.pos, this.joy, velocidad() * f * dt));
        if (Math.abs(this.joy.x) > 0.1) this.cara = this.joy.x > 0 ? 1 : -1;
        if (this.dist(this.pos, antes) > 0) this.anotarRastro();
      }
      if (this.corralAbierto && this.pasoOvi === 0) {
        const cerca = this.dist(this.pos, this.puerta) < 0.1;
        const adentro = Math.abs(this.pos.x - this.lugarOvi.x) < this.corralAncho * 0.2 && this.pos.y < this.corralAbajo && this.pos.y > this.enCorral(0, 0.4).y;
        if (cerca || adentro) {
          this.adentro = true; this.pasoOvi = adentro ? 1 : 0; this.apretando = false;
          Ovi.aviso('¡Adentro, ovejitas!', 1.2);
          for (const o of this.ovejas) o.estado = 'corral';
        }
      }
    }

    anotarRastro() {
      if (!this.rastro.length || this.dist(this.rastro[0], this.pos) > 0.006) {
        this.rastro.unshift({ ...this.pos });
        if (this.rastro.length > 900) this.rastro.pop();
      }
    }

    moverOvejas(dt) {
      const paso = velocidad() * dt;
      for (const o of this.ovejas) {
        if (o.estado === 'entrando') {
          const dir = this.hacia(o.pos, o.destino);
          if (Math.hypot(dir.x, dir.y) <= paso) { o.pos = { ...o.destino }; o.estado = 'libre'; o.pausa = 0.4 + Math.random() * 0.6; }
          else { o.pos = this.avanzar(o.pos, dir, paso); o.cara = dir.x >= 0 ? 1 : -1; }
        } else if (o.estado === 'libre') this.escapar(o, dt, paso);
        else if (o.estado === 'juntada') {
          const idx = Math.min(this.rastro.length - 1, 9 + o.lugar * 9);
          if (idx >= 0) {
            const meta = this.rastro[idx], dir = this.hacia(o.pos, meta), l = Math.hypot(dir.x, dir.y);
            if (l > 0.004) { o.pos = this.avanzar(o.pos, dir, Math.min(l, paso * 1.15)); if (Math.abs(dir.x) > 0.002) o.cara = dir.x > 0 ? 1 : -1; }
          }
        } else if (o.estado === 'corral') {
          const meta = o.enPuerta ? this.lugarAdentro(o.lugar) : this.puerta, dir = this.hacia(o.pos, meta);
          if (Math.hypot(dir.x, dir.y) <= paso) { o.pos = { ...meta }; o.enPuerta = true; }
          else { o.pos = this.avanzar(o.pos, dir, paso); if (Math.abs(dir.x) > 0.002) o.cara = dir.x > 0 ? 1 : -1; }
        }
      }
    }

    escapar(o, dt, paso) {
      if (this.dist(o.pos, this.pos) < RADIO_ESCAPE) {
        let dir = this.hacia(this.pos, o.pos);
        let l = Math.hypot(dir.x, dir.y);
        if (l < 1e-4) { dir = { x: 1, y: 0 }; l = 1; }
        dir = { x: dir.x / l, y: dir.y / l };
        if ((o.pos.x <= MIN_X + 0.01 && dir.x < 0) || (o.pos.x >= MAX_X - 0.01 && dir.x > 0)) dir = { x: 0, y: Math.abs(dir.y) < 0.2 ? (o.pos.y < 0.68 ? 1 : -1) : dir.y };
        if ((o.pos.y <= MIN_Y + 0.01 && dir.y < 0) || (o.pos.y >= MAX_Y - 0.01 && dir.y > 0)) dir = { x: Math.abs(dir.x) < 0.2 ? (o.pos.x < 0.5 ? 1 : -1) : dir.x, y: 0 };
        o.pos = this.enPasto(this.avanzar(o.pos, dir, paso));
        if (Math.abs(dir.x) > 0.05) o.cara = dir.x > 0 ? 1 : -1;
        o.pausa = 0;
        return;
      }
      if (o.pausa > 0) { o.pausa -= dt; return; }
      o.paseo -= dt;
      if (o.paseo <= 0) {
        const a = Math.random() * Math.PI * 2;
        o.rumbo = { x: Math.cos(a), y: Math.sin(a) * 0.6 };
        o.paseo = 0.8 + Math.random() * 1.2;
        if (Math.random() < 0.4) o.pausa = 0.6 + Math.random();
      }
      o.pos = this.enPasto(this.avanzar(o.pos, o.rumbo, paso * 0.35));
      if (Math.abs(o.rumbo.x) > 0.1) o.cara = o.rumbo.x > 0 ? 1 : -1;
    }

    juntar(dt) {
      this.cerca = null;
      if (this.corralAbierto) { this.carga = 0; return; }
      let mejor = radioJuntar();
      for (const o of this.ovejas) {
        if (o.estado !== 'libre' && o.estado !== 'entrando') continue;
        if (o.pos.x < 0 || o.pos.x > 1) continue;
        const d = this.dist(o.pos, this.pos);
        if (d < mejor) { mejor = d; this.cerca = o; }
      }
      const o = this.cerca;
      if (this.apretando && o) {
        this.carga += dt / tiempoCarga();
        if (this.carga >= 1) {
          this.carga = 0;
          if (desafio()) {
            for (const x of this.ovejas) if (x.estado === 'juntada') x.lugar++;
            o.lugar = 0;
            this.ovejas = this.ovejas.filter((x) => { if (x.estado === 'juntada' && x.lugar >= 24) { x.im.destroy(); return false; } return true; });
          } else o.lugar = this.ovejas.filter((x) => x.estado === 'juntada').length;
          o.estado = 'juntada';
          this.juntadas++;
          Ovi.sumar('oveja');
          if (desafio()) this.ultimaMs = Math.round((segundosDesafio() - this.resta) * 1000);
          Ovi.sonar('acierto');
          if (desafio()) Ovi.aviso('¡' + this.juntadas + '!', 0.6);
          else if (this.juntadas >= this.meta) this.abrirCorral();
          else Ovi.aviso('¡' + this.juntadas + ' de ' + this.meta + '!', 0.7);
        }
      } else this.carga = Math.max(0, this.carga - dt * 0.35);
    }

    abrirCorral() {
      this.corralAbierto = true;
      Ovi.aviso('¡Llévalas al corral!', 1.6);
      Ovi.sonar('abrir');
      this.ponerCorral();
    }

    ponerCorral() {
      for (const c of this.corralIm) c.destroy();
      const nombre = this.cerrado ? 'corral-cerrado' : 'corral-abierto';
      const ancho = this.corralAncho * this.W, alto = ancho * PROP_CORRAL, x = (0.5 - this.corralAncho / 2) * this.W, y = this.corralArriba * this.H;
      const atras = this.add.image(x, y + alto, mundo(nombre)).setOrigin(0, 1).setDisplaySize(ancho, alto).setDepth(10 + this.enCorral(0, 0.3).y * 1000);
      const frente = this.add.image(x, y + alto, mundo(nombre + '-frente')).setOrigin(0, 1).setDisplaySize(ancho, alto).setDepth(10 + this.corralAbajo * 1000);
      atras.setScale(atras.scaleX * 0.4, atras.scaleY * 0.4);
      this.tweens.add({ targets: atras, scaleX: ancho / atras.width, scaleY: alto / atras.height, duration: 500, ease: 'Back.easeOut' });
      this.corralIm = [atras, frente];
    }

    corralTick(dt) {
      if (!this.adentro || this.cerrado) {
        if (this.cerrado && this.terminaT >= 0) {
          this.terminaT -= dt;
          if (this.terminaT < 0) {
            if (this.nivel + 1 < NIVELES) { this.empezarNivel(this.nivel + 1); this.pos = { x: 0.5, y: 0.7 }; }
            else this.terminar(true);
          }
        }
        return;
      }
      const todas = this.ovejas.every((o) => o.enPuerta && this.dist(o.pos, this.lugarAdentro(o.lugar)) < 0.01);
      if (todas && this.pasoOvi === 2 && this.reloj - this.quietaT > 0.3) {
        this.cerrado = true; this.terminaT = 1.6;
        Ovi.aviso('¡Completado!', 1.6);
        Ovi.sonar('cerrar'); Ovi.sonar(this.nivel + 1 < NIVELES ? 'nivel' : 'ganar');
        this.ponerCorral();
      }
    }

    premiosTick(dt) {
      if (!this.corralAbierto) {
        this.premioEn -= dt;
        if (this.premioEn <= 0) {
          const pos = { x: 0.12 + Math.random() * 0.76, y: MIN_Y + 0.03 + Math.random() * (MAX_Y - MIN_Y - 0.06) };
          const lamp = Ovi.datos.lampara && !this.lamparaSalio && Math.random() < 0.3;
          if (lamp) this.lamparaSalio = true;
          const tipo = lamp ? 'lampara' : 'espiga';
          const im = this.add.image(0, 0, tipo === 'lampara' ? 'assets/juegos/objetos/lampara.png' : 'assets/juegos/honda/premio-espiga.png').setOrigin(0.5, 1);
          const t = im.texture.getSourceImage(), caja = this.W * 0.1, s = Math.min(caja / t.width, caja / t.height);
          im.setDisplaySize(t.width * s, t.height * s);
          this.premios.push({ tipo, pos, vida: lamp ? 4 : 4.5, edad: 0, im });
          this.premioEn = 2.5 + Math.random() * 2;
        }
      }
      for (const p of this.premios) {
        p.edad += dt;
        if (this.dist(p.pos, this.pos) < 0.07) {
          p.edad = 99;
          if (p.tipo === 'espiga') { this.espigas++; Ovi.sumar('espiga'); Ovi.sonar('espiga'); }
          else { this.lamps++; Ovi.aviso('¡Una lámpara!', 1); Ovi.sonar('lampara'); }
        }
      }
      this.premios = this.premios.filter((p) => { if (p.edad > p.vida) { p.im.destroy(); return false; } return true; });
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.033, dms / 1000);
      this.reloj += dt;
      if (!this.adentro) {
        this.resta -= dt;
        if (this.resta <= 0) { this.resta = 0; this.terminar(false); return; }
      }
      this.moverOvi(dt); this.entrarOvejas(dt); this.moverOvejas(dt); this.juntar(dt);
      if (!desafio()) this.premiosTick(dt);
      if (this.corralAbierto) this.corralTick(dt);
      this.dibujar();
    }

    dibujar() {
      const W = this.W, H = this.H, tam = W * 0.14, g = this.guias;
      g.clear();
      const quieta = this.pasoOvi === 2;
      for (const o of this.ovejas) {
        const quietaAdentro = o.estado === 'corral' && o.enPuerta && this.dist(o.pos, this.lugarAdentro(o.lugar)) < 0.01;
        const pose = quietaAdentro ? 1 : 1 + (Math.floor(this.reloj * 7 + o.pos.x * 10) % 3);
        const key = mundo(o.color ? 'oveja-' + o.color : 'oveja-' + pose);
        if (o.im.texture.key !== key) o.im.setTexture(key);
        const t = o.im.texture.getSourceImage(), s = Math.min(tam / t.width, tam / t.height);
        const salto = o.color === '' || quietaAdentro ? 0 : Math.abs(Math.sin(this.reloj * 14 + o.pos.x * 9)) * 6;
        o.im.setDisplaySize(t.width * s, t.height * s);
        o.im.setFlipX(o.cara > 0);
        o.im.setPosition(o.pos.x * W, o.pos.y * H - salto);
        o.im.setDepth(10 + o.pos.y * 1000);
      }
      for (const p of this.premios) {
        const fade = Math.max(0, Math.min(1, 1 - (p.edad - p.vida + 0.6) / 0.6));
        p.im.setAlpha(fade);
        p.im.setPosition(p.pos.x * W, (p.pos.y + Math.sin(this.reloj * 5) * 0.01) * H);
        p.im.setDepth(10 + p.pos.y * 1000);
      }
      this.ovi.poner(quieta ? this.quietaT : this.reloj, this.moviendo ? 'corre' : 'quieta', this.cara >= 0);
      this.ovi.c.setPosition(this.pos.x * W, this.pos.y * H);
      this.ovi.c.setDepth(10 + this.pos.y * 1000);
      const o = this.cerca;
      if (o) {
        const latido = 0.5 + 0.5 * Math.sin(this.reloj * 6);
        g.fillStyle(0xFFE45C, 0.35 + 0.35 * this.carga); g.fillEllipse(o.pos.x * W, o.pos.y * H, tam * 1.1, tam * 0.36);
        g.lineStyle(3, 0xFFD640, 0.5 + 0.4 * latido); g.strokeEllipse(o.pos.x * W, o.pos.y * H, tam * 1.1, tam * 0.36);
        if (this.carga > 0) {
          g.lineStyle(7, 0x43A047, 1); g.beginPath();
          g.arc(o.pos.x * W, o.pos.y * H - tam * 0.9, tam * 0.3, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * this.carga); g.strokePath();
        }
      }
      // La palanca (solo mientras se juega, abajo a la izquierda).
      if (!this.joyBase) {
        this.joyBase = this.add.image(0, 0, 'assets/iconos/joy-base.png').setDepth(5001).setAlpha(0.85);
        this.joyPalanca = this.add.image(0, 0, 'assets/iconos/joy-palanca.png').setDepth(5002).setAlpha(0.95);
      }
      this.joyBase.setPosition(this.cJoy.x, this.cJoy.y).setDisplaySize(this.rJoy * 2, this.rJoy * 2);
      this.joyPalanca.setPosition(this.cJoy.x + this.joy.x * this.rJoy * 0.6, this.cJoy.y + this.joy.y * this.rJoy * 0.6).setDisplaySize(this.rJoy, this.rJoy);
      const resta = Math.max(0, Math.ceil(this.resta));
      Ovi.tablero(Ovi.dato('reloj', resta + ' s') + Ovi.dato('puntos', desafio() ? this.juntadas : this.juntadas + ' / ' + this.meta)
        + (desafio() ? '' : '<span>Nivel ' + (this.nivel + 1) + '</span>') + Ovi.dato('espiga', this.espigas));
    }

    terminar(gano) {
      if (this.fin) return;
      this.fin = true; this.apretando = false;
      if (desafio()) {
        const texto = '¡Juntaste ' + this.juntadas + ' ' + (this.juntadas === 1 ? 'oveja' : 'ovejas') + '!';
        Ovi.sonar('ganar'); Ovi.aviso(texto, 3);
        this.time.delayedCall(1400, () => {
          this.jugando = false;
          Ovi.fin({ gano: this.juntadas > 0, estrellas: 0, espigas: 0, talentos: 0, titulo: texto, datos: { ovejas: this.juntadas },
            marca: { ms: segundosDesafio() * 1000, puntos: this.juntadas, extra: 0, completo: true, datos: { ultima_ms: this.ultimaMs } } });
        });
        return;
      }
      const completos = gano ? NIVELES : this.nivel;
      const estrellas = gano ? 3 : (completos > 0 ? completos : (this.juntadas > 0 ? 1 : 0));
      const texto = gano ? '¡Todo el rebaño en casa!' : '¡Se acabó el tiempo!';
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 3);
      this.time.delayedCall(1500, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, nivel: gano ? nivelBase() + 1 : nivelBase(), espigas: this.espigas, talentos: gano ? 1 : 0, lamparas: this.lamps, titulo: texto, datos: { ovejas: this.juntadas },
          marca: { ms: Date.now() - this.inicio, puntos: this.juntadas, extra: 0, completo: gano, datos: { ovejas: this.juntadas } },
          consejo: 'Acércate despacio: si vas muy rápido, las ovejas huyen.' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#9AD7F5', scene: [Rebano] });
  window.oviPrueba = { escena: () => escena };
})();
