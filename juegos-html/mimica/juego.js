'use strict';
// =====================================================================
// Mímica bíblica — el único juego que se juega DE A DOS, juntos, con un
// solo teléfono.
//
// El que tiene el teléfono LEE la escena y la ACTÚA sin hablar; el otro
// adivina en voz alta. Cuando acierta, el que actúa toca ACERTÓ y sale la
// siguiente. Si no le sale, PASO.
//
// Por eso lo primero que aparece no es el juego: es una pantalla que avisa
// que hace falta alguien al lado. Dentro de la app la portada la pone la
// app, así que ese aviso tiene que vivir ACÁ adentro, antes de que arranque
// el reloj; si viviera en la intro, dentro de la app no lo vería nadie.
//
// Nadie teclea nada: dos botones grandes y listo. No usa el sensor de
// inclinación a propósito: pedir permisos en el medio de una ronda rompe la
// gracia, y hay teléfonos donde ni siquiera se puede.
//
// Las escenas salen del servidor (juegos.json → mimica): los chicos ven solo
// las «faciles» (una sola acción, fáciles de actuar) y los grandes esas más
// el «resto». Agregar, sacar o cambiar una escena no necesita compilar ni
// rearmar el juego.
//
// En un desafío las dos parejas reciben LAS MISMAS escenas y en el mismo
// orden (Ovi.azar() va con semilla), porque si no, comparar cuántas sacó
// cada uno no significaría nada.
// Gana quien más acertó; si empatan, el que pasó menos veces; si siguen
// iguales, el que tardó menos.
// =====================================================================
(() => {
  const R = Ovi.R;
  const D = () => (R.datos && R.datos.mimica) || {};
  const ajustes = () => (Ovi.datos.ajustes || {}).mimica || {};
  const num = (v, si) => (Number.isFinite(Number(v)) ? Number(v) : si);
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  // Chicos (3 a 11): solo las escenas de una sola acción. Un chico no va a
  // actuar «Isaac oliendo a Jacob disfrazado de Esaú».
  const chicos = () => edad() <= 1;
  const segundos = () => num(ajustes().segundos, chicos() ? 90 : 60);
  // Cuántas hacen falta para cada estrella. A los chicos se les pide menos
  // porque además tienen escenas más simples y más tiempo.
  const metas = () => {
    const a = ajustes();
    return chicos()
      ? [num(a.estrella1_chicos, 2), num(a.estrella2_chicos, 4), num(a.estrella3_chicos, 6)]
      : [num(a.estrella1, 3), num(a.estrella2, 6), num(a.estrella3, 9)];
  };

  // La bolsa de escenas, ya revuelta. Con semilla en desafío: las dos
  // parejas tienen que recibir lo mismo.
  function bolsa() {
    const d = D();
    const lista = (d.faciles || []).concat(chicos() ? [] : (d.resto || []));
    const copia = lista.slice();
    for (let i = copia.length - 1; i > 0; i--) {
      const j = Math.floor(Ovi.azar() * (i + 1));
      [copia[i], copia[j]] = [copia[j], copia[i]];
    }
    return copia;
  }

  function presentacion() {
    return {
      titulo: 'Mímica bíblica',
      referencia: 'Para jugar de a dos',
      historia: 'Uno actúa, el otro adivina. Hace falta alguien al lado tuyo.',
      dibujo: 'assets/juegos/lado/ovejita-cabeza-guino.png',
      consejos: [
        ['pareja', 'El que tiene el teléfono ACTÚA. No vale hablar.'],
        ['reloj', 'Tienen ' + segundos() + ' segundos.'],
        ['estrella', 'Cuantas más adivinen, más estrellas.'],
      ],
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Mimica extends Phaser.Scene {
    constructor() { super('mimica'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      this.load.on('progress', (p) => Ovi.carga(p));
      this.load.on('loaderror', (f) => Ovi.enviar({ tipo: 'error', mensaje: 'no cargó ' + f.key }));
    }

    create() {
      Ovi.camara(this);
      escena = this;
      Ovi.horizontal(false);
      // Solo valen abierto suelto: adentro de la app los puntos los pone el
      // servidor (app_config.puntaje.mimica).
      Ovi.pesos({ acierto: 30 });
      this.jugando = false;
      this.cosas = [];
      this.scale.on('resize', () => this.dibujar());
      Ovi.alSalir(() => { this.jugando = false; this.limpiar(); });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    limpiar() {
      for (const c of this.cosas) c.destroy();
      this.cosas = [];
    }

    // ---- Arranque: primero el aviso, el reloj recién después ----
    empezar() {
      this.lista = bolsa();
      this.i = 0;
      this.aciertos = 0;
      this.pasos = 0;
      this.jugando = false;
      this.fin = false;
      this.resta = segundos();
      if (!this.lista.length) { Ovi.aviso('No llegaron las escenas', 2); return; }
      this.pantalla = 'aviso';
      this.dibujar();
    }

    // El reloj arranca acá, no antes: el aviso puede quedar en pantalla todo
    // lo que haga falta mientras se acomodan los dos.
    arrancar() {
      this.pantalla = 'cuenta';
      this.cuenta = 3;
      this.dibujar();
      this.time.addEvent({
        delay: 700, repeat: 3, callback: () => {
          this.cuenta--;
          Ovi.sonar('toque');
          if (this.cuenta <= 0) {
            this.pantalla = 'juego';
            this.jugando = true;
            this.inicio = Date.now();
            this.reloj = this.time.addEvent({
              delay: 100, loop: true, callback: () => {
                if (!this.jugando) return;
                this.resta -= 0.1;
                if (this.resta <= 0) { this.resta = 0; this.terminar(); }
                this.marcador();
              },
            });
          }
          this.dibujar();
        },
      });
    }

    acerto() {
      if (!this.jugando) return;
      this.aciertos++;
      Ovi.sumar('acierto');
      Ovi.sonar('premio');
      Ovi.vibrar(40);
      this.siguiente();
    }

    paso() {
      if (!this.jugando) return;
      this.pasos++;
      Ovi.sonar('tuf');
      this.siguiente();
    }

    siguiente() {
      this.i++;
      // Si se acabaron las escenas antes que el tiempo, se termina ahí: no
      // se repiten, porque la segunda vuelta ya se sabría de memoria.
      if (this.i >= this.lista.length) { this.terminar(); return; }
      this.marcador();
      this.dibujar();
    }

    marcador() {
      Ovi.tablero(
        Ovi.dato('estrella', this.aciertos) +
        (this.pasos ? Ovi.dato('pasos', this.pasos) : '<span>Mímica</span>') +
        Ovi.dato('reloj', Math.max(0, Math.ceil(this.resta))));
    }

    // ---- Dibujo ----
    dibujar() {
      if (this.fin) return;
      this.limpiar();
      const an = Ovi.ancho(), al = Ovi.alto();
      if (this.pantalla === 'aviso') this.verAviso(an, al);
      else if (this.pantalla === 'cuenta') this.verCuenta(an, al);
      else this.verJuego(an, al);
    }

    // Todo lleva contorno grueso y sombra, como el resto del juego: sin eso
    // queda una pantalla de texto plano que no parece del mismo juego.
    caja(x, y, an, al, color, radio, borde) {
      const g = this.add.graphics();
      g.fillStyle(0x000000, 0.16);
      g.fillRoundedRect(x, y + al * 0.055, an, al, radio);
      g.fillStyle(color, 1);
      g.fillRoundedRect(x, y, an, al, radio);
      g.lineStyle(borde || Math.max(4, an * 0.016), 0x2E3A40, 1);
      g.strokeRoundedRect(x, y, an, al, radio);
      this.cosas.push(g);
      return g;
    }

    texto(x, y, txt, tam, color, anchoMax, borde) {
      const t = this.add.text(x, y, txt, {
        fontFamily: 'Fredoka, system-ui, sans-serif',
        fontStyle: 'bold',
        fontSize: Math.round(tam) + 'px',
        color: color || '#3B2F2A',
        align: 'center',
        wordWrap: anchoMax ? { width: anchoMax } : undefined,
      }).setOrigin(0.5);
      if (borde) t.setStroke('#2E3A40', borde).setShadow(0, Math.max(2, tam * 0.06), 'rgba(0,0,0,.25)', 0, true, true);
      this.cosas.push(t);
      return t;
    }

    boton(x, y, an, al, color, rotulo, tam, alTocar) {
      this.caja(x - an / 2, y - al / 2, an, al, color, al * 0.34);
      this.texto(x, y, rotulo, tam, '#FFFFFF', an * 0.88, Math.max(4, tam * 0.13));
      const z = this.add.zone(x, y, an, al).setOrigin(0.5).setInteractive();
      z.on('pointerdown', alTocar);
      this.cosas.push(z);
    }

    verAviso(an, al) {
      this.texto(an / 2, al * 0.085, 'Se juega de a dos', an * 0.095, '#FFFFFF', an * 0.9, an * 0.018);
      const cara = R.img['assets/juegos/lado/ovejita-cabeza-guino.png'];
      if (cara && this.textures.exists('assets/juegos/lado/ovejita-cabeza-guino.png')) {
        const im = this.add.image(an / 2, al * 0.185, 'assets/juegos/lado/ovejita-cabeza-guino.png');
        im.setDisplaySize(an * 0.20, an * 0.20);
        this.cosas.push(im);
      }
      this.caja(an * 0.07, al * 0.26, an * 0.86, al * 0.40, 0xFFFFFF, an * 0.07);
      const cuerpo = [
        'Hace falta alguien al lado tuyo.',
        '',
        'El que tiene el teléfono ACTÚA',
        'la escena, sin hablar.',
        'El otro adivina en voz alta.',
        '',
        'Adivinó → ACERTÓ',
        'No sale → PASO',
      ].join('\n');
      this.texto(an / 2, al * 0.46, cuerpo, an * 0.056, '#3B2F2A', an * 0.76);
      this.texto(an / 2, al * 0.71, 'Tienen ' + segundos() + ' segundos', an * 0.055, '#FFFFFF', an * 0.88, an * 0.012);
      this.boton(an / 2, al * 0.84, an * 0.76, al * 0.115, 0x4CAF50, '¡Listos!', an * 0.082,
        () => this.arrancar());
    }

    verCuenta(an, al) {
      this.texto(an / 2, al * 0.45, this.cuenta > 0 ? String(this.cuenta) : '¡YA!',
        an * (this.cuenta > 0 ? 0.42 : 0.26), '#FFFFFF', 0, an * 0.035);
      this.texto(an / 2, al * 0.68, this.cuenta > 0 ? 'Preparate para actuar' : '',
        an * 0.058, '#FFFFFF', an * 0.88, an * 0.013);
    }

    verJuego(an, al) {
      const e = this.lista[this.i] || {};
      const que = e.que || '';
      const como = e.como || '';
      // Arriba, grande: lo que el otro tiene que DECIR. Abajo, más chico: la
      // pista de cómo actuarlo. Es lo único que ve el que actúa.
      const tam = que.length > 24 ? an * 0.082 : (que.length > 16 ? an * 0.097 : an * 0.115);
      this.caja(an * 0.06, al * 0.10, an * 0.88, al * 0.42, 0xFFFFFF, an * 0.07);
      this.texto(an / 2, al * 0.235, que, tam, '#3B2F2A', an * 0.78);
      const linea = this.add.graphics();
      linea.lineStyle(Math.max(2, an * 0.006), 0xD9D2C7, 1);
      linea.lineBetween(an * 0.18, al * 0.345, an * 0.82, al * 0.345);
      this.cosas.push(linea);
      this.texto(an / 2, al * 0.43, como, an * 0.052, '#7A6E63', an * 0.74);
      this.texto(an / 2, al * 0.575, 'Actualo sin hablar', an * 0.05, '#FFFFFF', an * 0.88, an * 0.011);
      this.boton(an / 2, al * 0.70, an * 0.82, al * 0.135, 0x4CAF50, 'ACERTÓ', an * 0.092,
        () => this.acerto());
      this.boton(an / 2, al * 0.87, an * 0.50, al * 0.085, 0xB0A99F, 'PASO', an * 0.058,
        () => this.paso());
    }

    // ---- Final ----
    terminar() {
      if (this.fin) return;
      this.fin = true;
      this.jugando = false;
      if (this.reloj) this.reloj.remove();
      this.limpiar();
      const a = this.aciertos;
      const [m1, m2, m3] = metas();
      const estrellas = a >= m3 ? 3 : (a >= m2 ? 2 : (a >= m1 ? 1 : 0));
      const texto = estrellas === 3 ? '¡Perfecto!'
        : (estrellas ? '¡Muy bien!' : '¡Casi!');
      Ovi.sonar(estrellas === 3 ? 'perfecto' : (estrellas ? 'ganar' : 'perder'));
      Ovi.aviso(a === 1 ? '1 escena' : a + ' escenas', 1.4);
      const ms = Date.now() - (this.inicio || Date.now());
      this.time.delayedCall(1400, () => {
        Ovi.fin({
          gano: estrellas >= 1,
          estrellas,
          espigas: a * 4,
          talentos: estrellas === 3 ? 1 : 0,
          titulo: texto,
          datos: { aciertos: a, pasos: this.pasos },
          // El servidor compara: más aciertos, después menos pasadas,
          // después menos tiempo.
          marca: {
            ms, puntos: a, extra: Math.min(999, this.pasos),
            completo: this.i >= this.lista.length,
            datos: { aciertos: a, pasos: this.pasos },
          },
          consejo: 'Actuá la primera idea: pensarla de más gasta el reloj.',
        });
      });
    }
  }

  // La pantalla está quieta (una frase y dos botones): se dibuja a la
  // resolución de verdad para que la letra salga nítida y grande.
  Ovi.nitidez(3);
  Ovi.phaser({ backgroundColor: '#E8F4FD', scene: [Mimica] });
  // Para probar desde afuera.
  window.oviPrueba = { escena: () => escena, bolsa, metas, segundos, chicos, Mimica };
})();
