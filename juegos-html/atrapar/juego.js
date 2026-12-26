'use strict';
// =====================================================================
// Atrapar — caen cosas del cielo y la ovejita las junta moviéndose de lado.
// Lo bueno suma 1; lo malo (si la parada lo trae) resta 1 y hace un
// destello rojo. Las espigas y los talentos que caen se cobran al final.
// Mover: tocar o arrastrar el dedo (la ovejita corre hasta ahí) o las
// flechas ◀ ▶. Estrellas: meta con hasta 3 golpes ★★★, 60 % ★★, 25 % ★.
// Qué cae, el pedido y el fondo salen de la parada (mapa.json); la meta
// y los segundos, de games.config.web.atrapar (ajustes) y del modo.
//
// Es UN SOLO juego, que se abre desde los dos lados. La parada no lo copia:
// lo llama y le pasa su temática (qué cae, el pedido, el fondo) según el
// mundo donde esté. Suelto en minijuegos no hay parada, así que lo que cae
// sale del servidor (config.web.atrapar.buenos y .malos).
//
// El nivel sube despacio a propósito: son chicos. La meta crece de a uno cada
// varios niveles, nunca de golpe, y todo eso se gradúa desde el servidor.
// =====================================================================
(() => {
  const R = Ovi.R;
  const ajustes = () => (Ovi.datos.ajustes || {}).atrapar || {};
  const num = (v, si) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : si);
  const facil = () => Ovi.parada.facil === true || (Ovi.datos.edad | 0) === 0;
  const desafio = () => Ovi.modo() === 'desafio';
  // En un desafío el nivel lo pone el servidor, igual para los dos.
  const nivel = () => Math.max(1, (desafio()
    ? Number(Ovi.desafio.nivel) || 1
    : Ovi.datos.nivel) | 0);
  // Cuánto crece la meta con el nivel. Para los más chicos, de a uno cada
  // tantos niveles más; para el resto, un poco más seguido.
  const sube = () => Math.floor((nivel() - 1) /
    num(facil() ? ajustes().niveles_por_paso_facil : ajustes().niveles_por_paso, facil() ? 4 : 2));
  const meta = () => num(Ovi.parada.meta, desafio()
    ? num(ajustes().meta_desafio, 20)
    : Math.min(num(ajustes().meta_tope, facil() ? 24 : 40),
        num(facil() ? ajustes().meta_facil : ajustes().meta, facil() ? 12 : 15) + sube()));
  const segundos = () => num(Ovi.parada.segundos, desafio() ? num(ajustes().segundos_desafio, 40) : num(ajustes().segundos, 35));
  const golpesMax = () => num(ajustes().golpes_3_estrellas, 3);
  const VELOCIDAD = () => num(ajustes().velocidad_ovejita, 1.1); // pantallas de ancho por segundo
  const lista = (v, si) => (Array.isArray(v) && v.length ? v : si);
  // Suelto en minijuegos, lo que cae sale del servidor; en una parada, de ella.
  const buenos = () => lista(Ovi.parada.buenos, lista(ajustes().buenos, ['premios/estrella']));
  // Si la parada no dice nada de lo malo, se usa lo que diga el servidor. Los
  // más chiquitos tienen su propia lista, vacía por defecto: a los 3 años
  // esquivar mientras juntás es demasiado.
  const malos = () => lista(Ovi.parada.malos,
    facil() ? lista(ajustes().malos_facil, []) : lista(ajustes().malos, []));
  const ruta = (k) => 'assets/juegos/' + k + '.png';
  const ALIAS = ((R.datos && R.datos.recolectar && R.datos.recolectar.alias) || {});
  // Dibujos que en realidad son la espiga o el talento de la economía.
  const juntable = (k) => ALIAS[k] || null;
  const color = (hex) => parseInt(String(hex || '#BFE6F7').replace('#', ''), 16);

  function presentacion() {
    const mal = malos().length > 0;
    return {
      titulo: 'Atrapar',
      historia: String(Ovi.parada.pedido || '¡Atrapa lo que cae!') + '\nJunta ' + meta() + '.',
      referencia: Ovi.parada.pedido ? '' : 'Rut 2:2',
      consejos: [
        ['toque', 'Toca o arrastra el dedo: tu ovejita corre hasta ahí.'],
        ['estrella', 'Atrapa lo bueno: ' + buenos().slice(0, 4).map((k) => k.split('/')[1]).join(', ') + '.'],
        ...(mal ? [['alerta', 'Esto no: te resta 1.']] : []),
        ['reloj', 'Tienes ' + segundos() + ' segundos.'],
      ],
      dibujo: ruta(buenos()[0]),
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Atrapar extends Phaser.Scene {
    constructor() { super('atrapar'); }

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
      this.efectos = this.add.graphics().setDepth(7);
      this.items = [];
      this.pops = [];
      this.objetivo = 0.5; this.jugador = 0.5; this.mirandoIzq = false; this.reloj = 0;
      this.oveja = null;
      this.flash = 0;
      this.pintarFondo();
      this.scale.on('resize', () => { this.pintarFondo(); this.ubicarOveja(); });
      this.input.on('pointerdown', (p) => this.apuntar(p));
      this.input.on('pointermove', (p) => { if (p.isDown) this.apuntar(p); });
      Ovi.controles({
        izq: (s) => { this.tecla = s ? -1 : (this.tecla === -1 ? 0 : this.tecla); },
        der: (s) => { this.tecla = s ? 1 : (this.tecla === 1 ? 0 : this.tecla); },
      });
      this.tecla = 0;
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    apuntar(p) { if (this.jugando) this.objetivo = Math.max(0.1, Math.min(0.9, p.worldX / this.W)); }

    pintarFondo() {
      this.W = Ovi.ancho(); this.H = Ovi.alto();
      const g = this.fondo, W = this.W, H = this.H;
      g.clear();
      const c = color(Ovi.parada.fondo);
      g.fillStyle(c, 1); g.fillRect(0, 0, W, H);
      const paisaje = String(Ovi.parada.fondo_imagen || '');
      if (paisaje && this.textures.exists(paisaje)) {
        const t = this.textures.get(paisaje).getSourceImage(), k = Math.max(W / t.width, H / t.height);
        if (this.paisaje) this.paisaje.destroy();
        this.paisaje = this.add.image(W / 2, H / 2, paisaje).setDisplaySize(t.width * k, t.height * k).setAlpha(num(ajustes().opacidad_fondo, 0.35)).setDepth(0.5);
      }
      g.fillStyle(0xFFFFFF, 0.12); g.fillRect(0, 0, W, H * 0.4);
      this.suelo = H * 0.9;
      g.fillStyle(0x8DC85A, 1); g.fillRect(0, this.suelo, W, H - this.suelo);
      g.lineStyle(4, 0x5D8F34, 1); g.lineBetween(0, this.suelo, W, this.suelo);
    }

    ubicarOveja() {
      if (!this.oveja) return;
      this.oveja.c.setPosition(this.xDe(this.jugador), this.suelo + 6);
    }

    xDe(u) { return 12 + u * (this.W - 24); }

    empezar() {
      for (const it of this.items) it.im.destroy();
      for (const p of this.pops) p.t.destroy();
      if (this.oveja) this.oveja.c.destroy();
      this.items = []; this.pops = [];
      this.oveja = Ovi.ovejaLado(this, this.W * 0.3, 5);
      this.jugador = 0.5; this.objetivo = 0.5; this.reloj = 0;
      this.puntos = 0; this.golpes = 0; this.espigas = 0; this.talentos = 0;
      this.pasado = 0; this.nace = 0.6; this.flash = 0; this.fin = false;
      this.inicio = Date.now();
      this.ubicarOveja();
      this.tablero();
      this.jugando = true;
    }

    ritmo() { return Math.max(0, Math.min(1, this.pasado / segundos())); }

    soltar() {
      const m = malos(), malo = m.length > 0 && Ovi.azar() < 0.22 + 0.12 * this.ritmo();
      const lista = malo ? m : buenos();
      const k = lista[Math.floor(Ovi.azar() * lista.length)];
      // Caen un poquito más rápido por nivel, con tope: que se note, pero que
      // un chico de nivel 15 no reciba una lluvia imposible.
      const base = num(facil() ? ajustes().caida_facil : ajustes().caida, facil() ? 0.28 : 0.34)
        + sube() * num(ajustes().caida_por_paso, 0.01);
      const vel = Math.min(num(ajustes().caida_tope, 1.1),
        base * (1 + 1.4 * this.ritmo()) + Ovi.azar() * 0.08);
      const lado = Math.min(this.W * 0.24, this.H * 0.15) * 0.8;
      const im = this.add.image(0, 0, ruta(k)).setDepth(3);
      const t = this.textures.get(ruta(k)).getSourceImage(), s = Math.min(lado / t.width, lado / t.height);
      im.setDisplaySize(t.width * s, t.height * s);
      this.items.push({ k, bueno: !malo, x: 0.1 + Ovi.azar() * 0.8, y: -0.1, vel, im });
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const dt = Math.min(0.05, dms / 1000);
      this.pasado += dt; this.nace -= dt;
      this.flash = Math.max(0, this.flash - dt * 3);
      if (this.tecla) this.objetivo = Math.max(0.1, Math.min(0.9, this.objetivo + this.tecla * VELOCIDAD() * dt));
      const dif = this.objetivo - this.jugador;
      let corre = false;
      if (Math.abs(dif) > 0.01) {
        const paso = VELOCIDAD() * dt * Math.sign(dif);
        this.jugador = Math.abs(paso) >= Math.abs(dif) ? this.objetivo : this.jugador + paso;
        this.mirandoIzq = dif < 0; this.reloj += dt; corre = true;
      }
      this.oveja.poner(this.reloj, corre ? 'corre' : 'quieta', !this.mirandoIzq);
      this.oveja.c.setPosition(this.xDe(this.jugador), this.suelo + 6);
      if (this.nace <= 0) {
        this.soltar();
        // Y salen un poco más seguido, nunca por debajo del piso.
        const hueco = Math.max(num(ajustes().hueco_minimo, 0.25),
          (num(facil() ? ajustes().hueco_facil : ajustes().hueco, facil() ? 0.85 : 0.7)
            - sube() * num(ajustes().hueco_por_paso, 0.02)) * (1 - 0.55 * this.ritmo()));
        this.nace = hueco + Ovi.azar() * 0.2;
      }
      for (const it of this.items) {
        it.y += it.vel * dt;
        it.im.setPosition(this.xDe(it.x), it.y * this.H);
        if (!it.hecho && it.y > 0.72 && it.y < 0.92 && Math.abs(it.x - this.jugador) < 0.15) this.atrapar(it);
      }
      for (const p of this.pops) { p.edad += dt; p.t.setY(this.H * (0.66 - p.edad * 0.12)).setAlpha(Math.max(0, 1 - p.edad / 0.8)); }
      this.pops = this.pops.filter((p) => { if (p.edad > 0.8) { p.t.destroy(); return false; } return true; });
      this.items = this.items.filter((it) => { if (it.hecho || it.y > 1.1) { it.im.destroy(); return false; } return true; });
      const g = this.efectos; g.clear();
      if (this.flash > 0) { g.fillStyle(0xFF8A80, this.flash * 0.5); g.fillRect(0, 0, this.W, this.H); }
      this.tablero();
      if (this.pasado >= segundos() || this.puntos >= meta()) this.terminar();
    }

    atrapar(it) {
      it.hecho = true;
      const x = this.xDe(it.x);
      const texto = this.add.text(x, 0, it.bueno ? '+1' : '-1', Ovi.letra({ fontSize: '30px', fontStyle: 'bold', color: it.bueno ? '#2E7D32' : '#C62828' })).setOrigin(0.5, 0).setDepth(8);
      this.pops.push({ t: texto, edad: 0 });
      if (it.bueno) {
        this.puntos++;
        const j = juntable(it.k);
        if (j === 'espiga') { this.espigas++; Ovi.sonar('espiga'); } else if (j === 'talento') { this.talentos++; Ovi.sonar('moneda'); } else Ovi.sonar('premio');
        // Cada cosa atrapada se le informa al servidor, que es el que pone
        // cuánto vale y cuánto acepta por minuto. Se informa siempre, igual
        // que memoria y el rompecabezas, que también se juegan en los dos
        // lados: el servidor sabe si la partida es de parada o suelta.
        Ovi.sumar('atrapado');
      } else {
        Ovi.sonar('tuf'); Ovi.vibrar('suave');
        this.puntos = Math.max(0, this.puntos - 1);
        this.golpes++;
        this.flash = 1;
      }
    }

    tablero() {
      const resta = Math.max(0, Math.ceil(segundos() - this.pasado));
      Ovi.tablero('<span>' + String(Ovi.parada.pedido || '') + '</span>' + Ovi.dato('estrella', this.puntos + ' / ' + meta()) + Ovi.dato('reloj', resta + ' s'));
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      const r = this.puntos / meta();
      const estrellas = r >= 1 && this.golpes <= golpesMax() ? 3 : (r >= 0.6 ? 2 : (r >= 0.25 ? 1 : 0));
      const texto = Ovi.textoFin(estrellas, ['Se acabó el tiempo', '¡Bien! Atrapaste ' + this.puntos, '¡Muy bien! Atrapaste ' + this.puntos, '¡Atrapaste todo!']);
      Ovi.sonar(estrellas >= 1 ? (estrellas === 3 ? 'perfecto' : 'ganar') : 'perder');
      Ovi.aviso(texto, 1.4);
      this.time.delayedCall(600, () => {
        this.jugando = false;
        Ovi.fin({ gano: estrellas >= 1, estrellas, espigas: this.espigas, talentos: this.talentos, titulo: texto, datos: { golpes: this.golpes },
          marca: { ms: Date.now() - this.inicio, puntos: this.puntos, extra: this.golpes, completo: this.puntos >= meta(), datos: { golpes: this.golpes } },
          consejo: 'Muévete rápido y esquiva lo que te resta.' });
      });
    }
  }

  // Solo vale abierto suelto: adentro de la app los pone el servidor.
  Ovi.pesos({ atrapado: 4 });
  Ovi.phaser({ backgroundColor: '#BFE6F7', scene: [Atrapar] });
  // Para probarlo desde afuera (navegador sin manos).
  window.oviPrueba = { escena: () => escena, meta, segundos, nivel, buenos, malos };
})();
