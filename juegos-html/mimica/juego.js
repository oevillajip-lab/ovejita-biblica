'use strict';
// =====================================================================
// Mímica bíblica — el único juego que se juega DE A DOS, juntos, con un
// solo teléfono.
//
// El que tiene el teléfono LEE la escena y la ACTÚA sin hablar; el otro
// adivina en voz alta. Cuando acierta, el que actúa toca ACERTÓ y sale la
// siguiente. Si no le sale, PASO.
//
// Lo primero que aparece no es el juego: es un aviso de que hace falta
// alguien al lado. Dentro de la app la portada la pone la app, así que ese
// aviso tiene que vivir ACÁ adentro, antes de que arranque el reloj; si
// viviera en la intro, dentro de la app no lo vería nadie.
//
// POR QUÉ ESTE JUEGO NO SE DIBUJA EN EL LIENZO. Los demás juegos dibujan
// todo con Phaser, o sea que el texto y los botones terminan siendo píxeles.
// Para una pelota o una oveja da igual; para una pantalla que es puro texto
// se nota muchísimo al lado de la app, que usa texto de verdad: se ve
// blando, como una foto de un texto. Acá la tarjeta y los botones son HTML,
// así que el teléfono los dibuja con sus fuentes, nítidos a cualquier
// tamaño. Phaser sigue corriendo (carga, sonidos, reloj y medición de
// cuadros por segundo son los mismos que en el resto), pero no dibuja nada.
//
// Nadie teclea nada: dos botones grandes. No usa el sensor de inclinación a
// propósito: pedir permisos en medio de una ronda rompe la gracia, y hay
// teléfonos donde ni siquiera se puede.
//
// Las escenas salen del servidor (juegos.json → mimica). Cada una tiene
// «que» (lo que el otro tiene que DECIR: corto y conocido, porque si no es
// imposible adivinarlo) y «como» (la pista para actuarlo, que ve solo el que
// actúa). Los chicos ven solo las «faciles»; los grandes, esas y el «resto».
// Cambiarlas no necesita compilar ni rearmar el juego.
//
// En un desafío las dos parejas reciben LAS MISMAS escenas y en el mismo
// orden (Ovi.azar() va con semilla). Gana quien más acertó; si empatan, el
// que pasó menos veces; si siguen iguales, el que tardó menos.
// =====================================================================
(() => {
  const R = Ovi.R;
  const D = () => (R.datos && R.datos.mimica) || {};
  const ajustes = () => (Ovi.datos.ajustes || {}).mimica || {};
  const num = (v, si) => (Number.isFinite(Number(v)) ? Number(v) : si);
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));
  // Chicos (3 a 11): solo las escenas de una sola acción.
  const chicos = () => edad() <= 1;
  const segundos = () => num(ajustes().segundos, chicos() ? 90 : 60);
  const metas = () => {
    const a = ajustes();
    return chicos()
      ? [num(a.estrella1_chicos, 2), num(a.estrella2_chicos, 4), num(a.estrella3_chicos, 6)]
      : [num(a.estrella1, 3), num(a.estrella2, 6), num(a.estrella3, 9)];
  };

  // Escenas revueltas. Con semilla en desafío: las dos parejas tienen que
  // recibir lo mismo.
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

  // ---- La pantalla, en HTML ----
  // Los colores y el contorno grueso son los del resto del juego; la fuente
  // la hereda de la página (Fredoka), que es la misma que usa la app.
  const CSS = `
#mim { position: fixed; inset: 0; z-index: 4; display: none;
  flex-direction: column; align-items: center; justify-content: center;
  gap: 2.2vh; padding: calc(8vh + env(safe-area-inset-top)) 5vw
    calc(3vh + env(safe-area-inset-bottom)); box-sizing: border-box;
  text-align: center; -webkit-tap-highlight-color: transparent; }
#mim.ver { display: flex; }
#mim .tarjeta { width: 100%; max-width: 560px; background: #fff;
  border: 5px solid #2E3A40; border-radius: 30px;
  box-shadow: 0 8px 0 rgba(0,0,0,.18); padding: 4vh 5vw; box-sizing: border-box; }
#mim .que { font-size: clamp(26px, 8.6vw, 46px); font-weight: 800;
  color: #3B2F2A; line-height: 1.12; }
#mim .sep { height: 2px; background: #E6DED2; margin: 3vh 8%; }
#mim .como { font-size: clamp(15px, 4.5vw, 21px); font-weight: 600;
  color: #7A6E63; line-height: 1.3; }
#mim .ayuda { font-size: clamp(14px, 4.2vw, 19px); font-weight: 700;
  color: #5E5248; letter-spacing: .2px; }
/* El contorno va con -webkit-text-stroke y paint-order, no con sombras en
   las esquinas: cuatro sombras dejan huecos en las curvas y el borde se ve
   cortado (se notaba feo en la Ó de ACERTÓ y en los números de la cuenta).
   paint-order pinta el borde DETRÁS del relleno, si no la letra se adelgaza. */
#mim .titulo { font-size: clamp(24px, 7.6vw, 40px); font-weight: 800; color: #fff;
  -webkit-text-stroke: .085em #2E3A40; paint-order: stroke fill;
  filter: drop-shadow(0 3px 2px rgba(0,0,0,.25)); }
#mim .cara { width: min(26vw, 130px); height: auto; }
#mim button { font: inherit; width: 100%; max-width: 560px; border: 5px solid #2E3A40;
  border-radius: 999px; background: #4CAF50; color: #fff; font-weight: 800;
  font-size: clamp(26px, 8vw, 40px); padding: 2.1vh 4vw; cursor: pointer;
  box-shadow: 0 7px 0 rgba(0,0,0,.22); touch-action: manipulation;
  -webkit-text-stroke: .07em #2E3A40; paint-order: stroke fill; }
#mim button:active { transform: translateY(4px); box-shadow: 0 3px 0 rgba(0,0,0,.22); }
#mim button.paso { background: #B0A99F; max-width: 58%;
  font-size: clamp(18px, 5.4vw, 26px); padding: 1.4vh 4vw; }
#mim .cuenta { font-size: clamp(70px, 30vw, 170px); font-weight: 800; color: #fff;
  -webkit-text-stroke: .07em #2E3A40; paint-order: stroke fill; line-height: 1;
  filter: drop-shadow(0 5px 3px rgba(0,0,0,.25)); }
#mim .reglas { font-size: clamp(15px, 4.6vw, 21px); font-weight: 600;
  color: #3B2F2A; line-height: 1.55; }
#mim .reloj { font-size: clamp(34px, 11vw, 56px); font-weight: 800; color: #fff;
  -webkit-text-stroke: .075em #2E3A40; paint-order: stroke fill; line-height: 1;
  filter: drop-shadow(0 3px 2px rgba(0,0,0,.25)); }
#mim .reloj.poco { color: #FFD54F; }`;

  let capa = null;
  function armarCapa() {
    if (capa) return capa;
    const e = document.createElement('style');
    e.textContent = CSS;
    document.head.appendChild(e);
    capa = document.createElement('div');
    capa.id = 'mim';
    document.body.appendChild(capa);
    return capa;
  }
  const ver = (si) => { armarCapa().classList.toggle('ver', !!si); };
  // El texto entra como texto, nunca como HTML: una escena del servidor no
  // puede meter etiquetas en la pantalla.
  function poner(padre, clase, texto, etiqueta) {
    const d = document.createElement(etiqueta || 'div');
    if (clase) d.className = clase;
    d.textContent = texto;
    padre.appendChild(d);
    return d;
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
      armarCapa();
      Ovi.alSalir(() => {
        this.jugando = false;
        if (this.reloj) this.reloj.remove();
        ver(false);
      });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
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
      ver(true);
      this.dibujar();
    }

    // El reloj arranca acá: el aviso puede quedar en pantalla todo lo que
    // haga falta mientras se acomodan los dos.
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
            this.marcador();
            this.reloj = this.time.addEvent({
              delay: 100, loop: true, callback: () => {
                if (!this.jugando) return;
                this.resta -= 0.1;
                if (this.resta <= 0) { this.resta = 0; this.terminar(); return; }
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
      // Sin reloj acá: arriba ya está el de la app y dos relojes de arena
      // uno al lado del otro confunden. El de la ronda va en la pantalla
      // del juego, grande, que es el que importa mientras se actúa.
      Ovi.tablero(
        Ovi.dato('estrella', this.aciertos) +
        (this.pasos ? Ovi.dato('pasos', this.pasos) : '<span>Mímica</span>'));
      const seg = Math.max(0, Math.ceil(this.resta));
      if (this.elReloj) {
        this.elReloj.textContent = seg + '"';
        this.elReloj.classList.toggle('poco', seg <= 10);
      }
    }

    // ---- Dibujo (HTML, no lienzo) ----
    dibujar() {
      const c = armarCapa();
      c.textContent = '';
      this.elReloj = null;
      if (this.pantalla === 'aviso') this.verAviso(c);
      else if (this.pantalla === 'cuenta') this.verCuenta(c);
      else this.verJuego(c);
    }

    verAviso(c) {
      poner(c, 'titulo', 'Se juega de a dos');
      const src = R.img['assets/juegos/lado/ovejita-cabeza-guino.png'];
      if (src) {
        const im = document.createElement('img');
        im.className = 'cara';
        im.src = src;
        im.alt = '';
        c.appendChild(im);
      }
      const t = poner(c, 'tarjeta', '');
      poner(t, 'reglas', 'Hace falta alguien al lado tuyo.');
      poner(t, 'sep', '');
      poner(t, 'reglas', 'El que tiene el teléfono ACTÚA la escena, sin hablar. El otro adivina en voz alta.');
      poner(t, 'sep', '');
      poner(t, 'reglas', 'Adivinó → ACERTÓ\nNo sale → PASO').style.whiteSpace = 'pre-line';
      poner(c, 'ayuda', 'Tienen ' + segundos() + ' segundos');
      poner(c, '', '¡Listos!', 'button').onclick = () => this.arrancar();
    }

    verCuenta(c) {
      poner(c, 'cuenta', this.cuenta > 0 ? String(this.cuenta) : '¡YA!');
      if (this.cuenta > 0) poner(c, 'ayuda', 'Preparate para actuar');
    }

    verJuego(c) {
      const e = this.lista[this.i] || {};
      this.elReloj = poner(c, 'reloj', Math.max(0, Math.ceil(this.resta)) + '"');
      const t = poner(c, 'tarjeta', '');
      poner(t, 'que', e.que || '');
      if (e.como) { poner(t, 'sep', ''); poner(t, 'como', e.como); }
      poner(c, 'ayuda', 'Actualo sin hablar');
      poner(c, '', 'ACERTÓ', 'button').onclick = () => this.acerto();
      poner(c, 'paso', 'PASO', 'button').onclick = () => this.paso();
    }

    // ---- Final ----
    terminar() {
      if (this.fin) return;
      this.fin = true;
      this.jugando = false;
      if (this.reloj) this.reloj.remove();
      ver(false);
      const a = this.aciertos;
      const [m1, m2, m3] = metas();
      const estrellas = a >= m3 ? 3 : (a >= m2 ? 2 : (a >= m1 ? 1 : 0));
      const texto = estrellas === 3 ? '¡Perfecto!' : (estrellas ? '¡Muy bien!' : '¡Casi!');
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

  Ovi.phaser({ backgroundColor: '#E8F4FD', scene: [Mimica] });
  // Para probar desde afuera.
  window.oviPrueba = { escena: () => escena, bolsa, metas, segundos, chicos, Mimica };
})();
