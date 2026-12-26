'use strict';
// =====================================================================
// ¡Salta! Moisés sube al monte Sinaí (Éxodo 19:20) — juego Phaser sobre la
// base Ovi. Igual que el de la app: la ovejita rebota sola en nubes y
// piedras; con ◀ ▶ se mueve a los costados. Las nubes grises se deshacen,
// los resortes lanzan muy alto y, desde el nivel 3, algunas nubes se mueven.
// Desde el nivel 2 caen piedras del monte. Si se cae por debajo de la
// pantalla pierde un corazón y vuelve a una nube. Datiles (espigas) y
// talentos en el camino; llegar a la cima gana.
//
// TODOS LOS NÚMEROS SE CAMBIAN DESDE EL SERVIDOR, sin compilar ni rearmar: van
// en games.config.web.salta y lo que no esté puesto usa el valor de siempre
// (el que figura como defecto acá abajo). Así se puede hacer el monte más
// alto, dar más corazones, que las piedras caigan antes o que los resortes
// lancen más, probando en caliente.
// =====================================================================
(() => {
  const R = Ovi.R;
  const M = 'assets/juegos/mundo/';
  Ovi.pesos({ meta: 200, espiga: 10, talento: 50 });

  // Las perillas del juego, del servidor (games.config.web.salta). Cada una
  // con el valor de hoy como defecto: si no se toca nada, el juego es igual.
  const ajustes = () => (Ovi.datos.ajustes || {}).salta || {};
  const num = (clave, si) => {
    const v = ajustes()[clave];
    return Number.isFinite(Number(v)) ? Number(v) : si;
  };

  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  // En un desafío el nivel lo pone el servidor, el mismo para los dos: con
  // el suyo, cada uno subiría un monte de distinta altura.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio'
    ? Number(Ovi.desafio.nivel) || 1
    : Ovi.datos.nivel) | 0);
  // Cuánto más difícil se pone: por edad y por nivel (hasta el nivel 25).
  const dificultad = (n) => {
    const porEdad = ajustes().dificultad_edad;
    const base = Array.isArray(porEdad) && Number.isFinite(Number(porEdad[edad()]))
      ? Number(porEdad[edad()])
      : [0.7, 0.85, 1.0, 1.12][edad()];
    return base * (1 + Math.min(n - 1, num('dificultad_tope_nivel', 24)) * num('dificultad_por_nivel', 0.045));
  };

  function presentacion() {
    return {
      titulo: 'Subir al monte',
      referencia: 'Éxodo 19:20',
      historia: 'Dios llamó a Moisés a la cima del monte Sinaí, y Moisés subió para escucharlo. ¡Ayuda a tu ovejita a subir de nube en nube hasta lo más alto del monte!',
      consejos: [
        ['flechas', 'Mantén {izq} {der} para moverte.'],
        [M + 'nube.png', 'Rebota sola en las nubes y las piedras.'],
        [M + 'nube-gris.png', 'Las nubes grises se deshacen al pisarlas; los resortes te lanzan alto.'],
        [M + 'roca2.png', 'Desde el nivel 2 caen piedras: ¡esquívalas!'],
        ['estrella', '{e3} llegar arriba sin perder corazones · {e2} llegar · {e1} pasar la mitad.'],
      ],
      fondo: M + 'fondo-monte.jpg',
      dibujo: M + 'nube.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;
  const azar = (a, b) => a + Ovi.azar() * (b - a);
  // Lo que sube un salto normal (pantallas) y lo que avanza de costado (por segundo).
  // Lo que sube un salto (pantallas) y lo que avanza de costado (por segundo).
  const SALTO = () => num('salto', 0.325);
  const VX = () => num('ancho_por_segundo', 0.8);

  class Salta extends Phaser.Scene {
    constructor() { super('salta'); }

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
      this.mover = 0;
      this.fondo = this.add.image(0, 0, M + 'fondo-monte.jpg').setOrigin(0, 0).setDepth(0);
      this.capa = this.add.container(0, 0).setDepth(1);
      this.medidas();
      this.scale.on('resize', () => this.medidas());
      Ovi.controles({
        separados: true,
        izq: (si) => { this.mover = si ? -1 : (this.mover === -1 ? 0 : this.mover); },
        der: (si) => { this.mover = si ? 1 : (this.mover === 1 ? 0 : this.mover); },
      });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    medidas() {
      this.W = Ovi.ancho(); this.H = Ovi.alto();
      // h = la zona de juego (sin los botones de abajo).
      this.h = this.H - Math.min(140, this.H * 0.16);
      const s = this.textures.get(M + 'fondo-monte.jpg').getSourceImage();
      this.fondoAlto = this.W * s.height / s.width;
      this.fondo.setDisplaySize(this.W, this.fondoAlto);
    }

    // ---- Partida --------------------------------------------------------
    empezar() {
      const n = nivel();
      this.capa.removeAll(true);
      // Alto del monte: una base más lo que suma cada nivel.
      this.meta = num('alto_base', 5) + n * num('alto_por_nivel', 1);
      this.plats = [{ x: 0.5, y: 0, tipo: 'piedra', mueve: 0, dir: 1, rota: false, rotaT: 0, x0: 0.5 }];
      this.cosas = [];
      // Todo salto debe alcanzarse: la ovejita sube como mucho SALTO (0,325 de
      // pantalla) y a los costados llega VX por segundo. Cada nube firme queda
      // a lo sumo a 0,24 de la firme anterior y a un costado que se alcance.
      // Las grises (que se deshacen) son extras: nunca hacen falta para seguir
      // subiendo. Las que se mueven se quedan cerca de su lugar.
      const dif = dificultad(n);
      const hueco = Math.min(num('hueco_tope', 0.1),
        num('hueco_base', 0.05) + n * num('hueco_por_nivel', 0.004));
      const gris = Math.min(num('grises_tope', 0.3), Math.max(num('grises_base', 0.06),
        num('grises_base', 0.06) + n * num('grises_por_nivel', 0.02)));
      let base = this.plats[0];
      while (base.y < this.meta) {
        const paso = num('paso_minimo', 0.14) + Ovi.azar() * hueco;
        const y = base.y + paso;
        const r = Ovi.azar();
        const tipo = r < num('prob_resorte', 0.08) ? 'resorte'
          : (r < num('prob_nube', 0.55) ? 'nube' : 'piedra');
        const mueve = n >= num('nubes_que_se_mueven_desde', 3) && tipo === 'nube'
          && Ovi.azar() < num('prob_que_se_mueva', 0.35)
          ? num('cuanto_se_mueve', 0.12) + Ovi.azar() * 0.1 : 0;
        const w = tipo === 'piedra' ? 0.13 : 0.16;
        // Tiempo que tiene en el aire para llegar a esa altura (bajando).
        const t = (0.5 + Math.sqrt(Math.max(0, SALTO() - paso) / num('impulso_nube', 1.3))) / Math.sqrt(dif);
        const lado = Math.max(0.08, Math.min(0.6, VX() * 0.8 * t + w - (mueve ? 0.15 : 0)));
        const x = Math.min(0.88, Math.max(0.12, base.x + (Ovi.azar() * 2 - 1) * lado));
        const sig = { x, x0: x, y, tipo, mueve, dir: 1, rota: false, rotaT: 0 };
        // Una gris extra entre las dos (no hace falta pisarla).
        if (Ovi.azar() < gris && y < this.meta) {
          const yg = base.y + paso * (0.4 + Ovi.azar() * 0.3);
          const xg = Math.min(0.88, Math.max(0.12, (base.x + x) / 2 + (Ovi.azar() * 2 - 1) * 0.2));
          this.plats.push({ x: xg, x0: xg, y: yg, tipo: 'gris', mueve: 0, dir: 1, rota: false, rotaT: 0 });
        }
        this.plats.push(sig);
        if (Ovi.azar() < num('prob_premio', 0.35)) {
          this.cosas.push({ tipo: Ovi.azar() < num('prob_talento', 0.12) ? 'talento' : 'datiles',
            x, y: y + 0.09, ya: false });
        }
        base = sig;
      }
      for (const p of this.plats) {
        if (p.tipo === 'resorte') {
          p.im = this.add.image(0, 0, M + 'nube.png'); p.res = this.add.image(0, 0, M + 'resorte.png');
          this.capa.add([p.im, p.res]);
        } else {
          p.im = this.add.image(0, 0, M + (p.tipo === 'gris' ? 'nube-gris' : (p.tipo === 'piedra' ? 'plat-piedra' : 'nube')) + '.png');
          this.capa.add(p.im);
        }
      }
      for (const c of this.cosas) { c.im = this.add.image(0, 0, M + c.tipo + '.png'); this.capa.add(c.im); }
      this.altar = this.add.image(0, 0, M + 'plat-piedra.png'); this.bandera = this.add.image(0, 0, M + 'bandera.png');
      this.capa.add([this.altar, this.bandera]);
      this.rocas = [];
      if (this.oveja) this.oveja.c.destroy();
      this.oveja = Ovi.ovejaLado(this, this.W * 0.18, 3);
      this.x = 0.5; this.y = 0.05; this.vy = 0; this.cara = 1; this.cam = 0; this.herida = 0;
      this.rocaEn = 3; this.reloj = 0; this.espera = 0; this.apoyo = null;
      this.corazones = Math.max(1, num('corazones', 3) | 0); this.espigas = 0; this.talentos = 0; this.fin = false;
      this.inicio = Date.now();
      // Azar aparte para las piedras que caen, contado por piedra: la número
      // N cae en el mismo lugar para los dos. Si compartieran el azar del
      // armado, el que tarda más gastaría más números y de ahí en adelante
      // el monte le saldría distinto al del otro.
      const sem = Ovi.datos.semilla;
      const propio = typeof sem === 'number' ? Ovi.azarDe(sem + 1013) : null;
      this.azarRoca = propio || Math.random;
      this.jugando = true;
      Ovi.aviso('¡Sube a la cima! Nivel ' + n, 1.5);
      this.tablero();
    }

    sy(y) { return this.h - (y - this.cam) * this.h - this.h * 0.08; }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.033, dms / 1000), dif = dificultad(nivel());
      this.reloj += dt;
      this.herida = Math.max(0, this.herida - dt);
      // ◀ ▶ mantenidos: se mueve parejo y se frena al soltar.
      const obj = this.mover ? Math.min(0.94, Math.max(0.06, this.x + this.mover * 0.1)) : this.x;
      const dx = (obj - this.x) * Math.min(1, dt * 8);
      if (Math.abs(dx) > 0.0005) this.cara = dx > 0 ? 1 : -1;
      this.x += dx;
      const antes = this.y;
      if (this.espera > 0) {
        // Recién vuelta: parada en su nube, titilando, y salta de nuevo.
        this.espera -= dt;
        this.vy = 0;
        this.y = this.apoyo.y;
        if (this.apoyo.mueve > 0) this.x += this.apoyo.dir * this.apoyo.mueve * dt;
        if (this.espera <= 0) { this.vy = 1.3 * Math.sqrt(dif); Ovi.sonar('salto'); }
      } else {
        this.vy -= 2.6 * dif * dt;
        this.y += this.vy * dt;
      }
      if (this.vy < 0 && !(this.espera > 0)) {
        for (const p of this.plats) {
          if (p.rota) continue;
          const w = p.tipo === 'piedra' ? 0.13 : 0.16;
          if (Math.abs(p.x - this.x) < w && antes >= p.y && this.y <= p.y) {
            this.y = p.y;
            this.vy = (p.tipo === 'resorte' ? num('impulso_resorte', 2.2) : num('impulso_nube', 1.3)) * Math.sqrt(dif);
            Ovi.sonar('salto');
            if (p.tipo === 'gris') p.rota = true;
            break;
          }
        }
      }
      for (const p of this.plats) {
        if (p.rota) p.rotaT += dt;
        if (p.mueve > 0) { p.x += p.dir * p.mueve * dt; if (p.x < Math.max(0.15, p.x0 - 0.15) || p.x > Math.min(0.85, p.x0 + 0.15)) p.dir = -p.dir; }
      }
      // Piedras que caen del monte (desde el nivel 2).
      if (nivel() >= num('rocas_desde_nivel', 2)) {
        this.rocaEn -= dt;
        if (this.rocaEn <= 0) {
          const im = this.add.image(0, 0, M + 'roca2.png').setDisplaySize(this.W * 0.12, this.W * 0.12);
          this.capa.add(im);
          this.rocas.push({ x: 0.1 + this.azarRoca() * 0.8, y: this.cam + 1.15, giro: 0, im });
          this.rocaEn = Math.min(num('roca_cada_max', 5),
            Math.max(num('roca_cada_min', 1.6), num('roca_cada', 4.5) / dif));
        }
      }
      for (const r of this.rocas) {
        r.y -= num('roca_velocidad', 0.55) * dt; r.giro += dt * 4;
        if (this.herida <= 0 && Math.abs(r.x - this.x) < 0.07 && Math.abs(r.y - this.y - 0.06) < 0.07) {
          r.y = -99; this.golpe();
          if (this.fin) return;
        }
      }
      this.rocas = this.rocas.filter((r) => { if (r.y < this.cam - 0.3) { r.im.destroy(); return false; } return true; });
      for (const c of this.cosas) {
        if (!c.ya && Math.abs(c.x - this.x) < 0.08 && Math.abs(c.y - this.y - 0.05) < 0.07) {
          c.ya = true; c.im.setVisible(false);
          if (c.tipo === 'datiles') { this.espigas++; Ovi.sumar('espiga'); Ovi.sonar('espiga'); }
          else { this.talentos++; Ovi.sumar('talento'); Ovi.sonar('moneda'); }
          this.tablero();
        }
      }
      // La cámara solo sube.
      this.cam = Math.max(this.cam, this.y - 0.4);
      if (this.y < this.cam - 0.1) {
        this.golpe();
        if (this.fin) return;
        // Reaparece parada en la nube firme más baja que se ve, titilando un
        // momento, y de ahí salta otra vez (no cae desde arriba).
        let p = null;
        for (const q of this.plats) {
          if (q.rota || q.tipo === 'gris' || q.y < this.cam + 0.04) continue;
          if (!p || q.y < p.y) p = q;
        }
        if (!p) p = this.plats.filter((q) => !q.rota && q.tipo !== 'gris' && q.y >= this.cam).sort((a, b) => a.y - b.y)[0];
        if (p) {
          this.apoyo = p; this.x = p.x; this.y = p.y; this.vy = 0;
          this.espera = 1; this.herida = Math.max(this.herida, 1.2);
        }
      }
      if (this.y >= this.meta) { this.terminar(true); return; }
      this.dibujar();
    }

    golpe() {
      Ovi.vibrar('golpe'); Ovi.sonar('herida');
      this.corazones--; this.herida = 1.2;
      this.tablero();
      if (this.corazones <= 0) this.terminar(false);
    }

    dibujar() {
      const W = this.W;
      const prog = Math.min(1, Math.max(0, this.cam / this.meta));
      this.fondo.y = -(this.fondoAlto - this.H) * (1 - prog);
      for (const p of this.plats) {
        const y = this.sy(p.y), ve = y > -80 && y < this.H + 80;
        const ancho = (p.tipo === 'piedra' ? 0.24 : 0.32) * W, alto = W * (p.tipo === 'piedra' ? 0.1 : 0.11);
        p.im.setVisible(ve);
        if (p.res) p.res.setVisible(ve);
        if (!ve) continue;
        const cae = p.rotaT * 200, alfa = Math.max(0, 1 - p.rotaT * 2);
        p.im.setDisplaySize(ancho, alto).setPosition(p.x * W, y - 6 + cae + alto / 2).setAlpha(alfa);
        if (p.res) { p.res.setDisplaySize(W * 0.1, W * 0.1).setPosition(p.x * W, y - W * 0.04); }
      }
      for (const c of this.cosas) {
        if (c.ya) continue;
        const y = this.sy(c.y);
        c.im.setVisible(y > -40 && y < this.H + 40).setDisplaySize(W * 0.1, W * 0.1)
          .setPosition(c.x * W, y - W * 0.05 + Math.sin(this.reloj * 5 + c.x * 9) * 4);
      }
      for (const r of this.rocas) r.im.setPosition(r.x * W, this.sy(r.y) - W * 0.06).setRotation(r.giro);
      // Altar de la cima con su bandera.
      const ym = this.sy(this.meta);
      this.altar.setDisplaySize(W * 0.5, W * 0.12).setPosition(W / 2, ym - W * 0.04);
      this.bandera.setDisplaySize(W * 0.12, W * 0.16).setPosition(W / 2, ym - W * 0.16);
      const pose = this.vy > 0.2 ? 'salta' : 'corre';
      this.oveja.poner(this.reloj, pose, this.cara >= 0);
      this.oveja.c.setPosition(this.x * W, this.sy(this.y) + W * 0.01);
      this.oveja.c.setAlpha(this.herida > 0 && Math.floor(this.herida * 10) % 2 === 0 ? 0.35 : 1);
    }

    tablero() {
      Ovi.tablero(Ovi.corazones(this.corazones) + Ovi.dato(M + 'datiles.png', this.espigas) + Ovi.dato(M + 'talento.png', this.talentos) + Ovi.dato('puntos', Ovi.puntos.toLocaleString('es')));
    }

    terminar(gano) {
      if (this.fin) return;
      this.fin = true;
      if (gano) Ovi.sumar('meta');
      const enteros = Math.max(1, num('corazones', 3) | 0);
      const estrellas = gano ? (this.corazones >= enteros ? 3 : 2) : (this.y > this.meta / 2 ? 1 : 0);
      const texto = gano ? '¡Llegaste a la cima del monte!' : Ovi.textoFin(estrellas, ['Te caíste muy abajo. ¡Inténtalo otra vez!', '¡Casi llegas! Pasaste la mitad del monte', '', '']);
      Ovi.sonar(gano ? 'ganar' : 'perder');
      Ovi.aviso(texto, 2.6);
      this.time.delayedCall(1500, () => {
        this.jugando = false;
        Ovi.fin({ gano, estrellas, espigas: this.espigas, talentos: this.talentos, titulo: texto, datos: {},
          // Para los desafíos: gana el que subió más alto y, si empatan, el
          // que perdió menos corazones.
          marca: { ms: Date.now() - this.inicio, puntos: Math.max(0, Math.round(Math.min(this.y, this.meta) * 100)),
            extra: Math.max(0, enteros - this.corazones), completo: gano,
            datos: { corazones: this.corazones } },
          consejo: '¡No pierdas corazones!' });
      });
    }
  }

  Ovi.phaser({ backgroundColor: '#9CC9E8', scene: [Salta] });
  // Para probarlo desde afuera (navegador sin manos).
  window.oviPrueba = { escena: () => escena, ajustes, num };
  window.oviPrueba = { escena: () => escena };
})();
