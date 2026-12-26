'use strict';
// =====================================================================
// Base Ovi para juegos HTML (con Phaser): lo que todos los juegos tienen
// igual. Cada juego solo arma su escena y llama a Ovi.
//   Ovi.R           recursos (img: dibujos, snd: sonidos) del juego
//   Ovi.datos       lo que manda la app (edad, nivel, personaje, puntos…)
//   Ovi.carga(p)    avance de la carga (0 a 1); Ovi.cargado() al terminar
//   Ovi.intro({...})  presentación del nivel (entra siempre entera)
//   Ovi.controles({...}) botones táctiles; Ovi.tablero(html) arriba
//   Ovi.sumar(que, n), Ovi.sonar(k), Ovi.vibrar(f), Ovi.aviso(t)
//   Ovi.fin({gano, estrellas, espigas, talentos}) termina la partida
//   Ovi.modo()      'libre' (minijuego), 'desafio' o 'parada' (aventura)
//   Ovi.azar()      número al azar; con semilla (desafío) el mismo para los
//                   dos jugadores. Ovi.desafio / Ovi.parada: sus ajustes.
//   Ovi.ruta(k)     dirección de un dibujo (del juego o de la app)
//   Ovi.fin({..., marca}) en un desafío, marca = {ms, puntos, extra, completo, datos}
// Habla con la app por OviApp (ver docs/juegos-web.md). Abierto suelto en
// un navegador, se juega igual, con un selector de nivel para probar.
// =====================================================================
const Ovi = (() => {
  const $ = (id) => document.getElementById(id);
  const R = JSON.parse($('recursos').textContent);
  const hayApp = () => !!window.OviApp;
  const enviar = (m) => {
    try { if (window.OviApp) window.OviApp.postMessage(JSON.stringify(m)); } catch (e) { console.error(e); }
  };
  window.addEventListener('error', (e) => enviar({ tipo: 'error', mensaje: e.message + ' (línea ' + e.lineno + ')' }));

  const datos = { edad: 3, nivel: 1, personaje: 'ovejita', puntos: null, noche: false };
  let alIniciar = null;
  window.oviIniciar = (d) => { Object.assign(datos, d || {}); reiniciarAzar(); if (alIniciar) alIniciar(); };

  // ---- Modo de la partida ----
  // libre: el minijuego de siempre. desafio: una partida con la semilla y
  // los ajustes del servidor (datos.desafio), la misma para los dos. parada:
  // una prueba de la aventura (datos.parada: parejas, segundos, dibujos…).
  const modo = () => (datos.modo === 'desafio' || datos.modo === 'parada' ? datos.modo : 'libre');
  // Azar con semilla (mulberry32): mismo número de semilla, misma partida.
  function azarDe(semilla) {
    let a = (semilla | 0) >>> 0;
    return () => {
      a = (a + 0x6D2B79F5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  let azarActual = null;
  // Se rehace en cada partida (y al llegar los datos de la app).
  const reiniciarAzar = () => {
    azarActual = typeof datos.semilla === 'number' ? azarDe(datos.semilla) : null;
  };
  const azar = () => (azarActual ? azarActual() : Math.random());
  // Un dibujo del juego (embebido) o de la app (llegó con la carpeta, en app/).
  const ruta = (k) => (R.img && R.img[k]) || ('app/' + k);

  // ---- Sonidos (dentro de la app suena la app; suelto, WebAudio) ----
  let audio = null;
  const SND = {};
  function prenderAudio() {
    if (audio) { if (audio.state === 'suspended') audio.resume(); return; }
    const C = window.AudioContext || window.webkitAudioContext;
    if (!C || !R.snd) return;
    audio = new C();
    for (const [k, s] of Object.entries(R.snd)) {
      const bin = atob(s.src.split(',')[1]);
      const buf = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) buf[i] = bin.charCodeAt(i);
      audio.decodeAudioData(buf.buffer).then((d) => { SND[k] = { d, vol: s.vol, vel: s.vel }; },
        (e) => enviar({ tipo: 'error', mensaje: 'sonido ' + k + ': ' + e }));
    }
  }
  function sonar(k) {
    enviar({ tipo: 'sonido', nombre: k });
    if (hayApp()) return;
    const s = SND[k];
    if (!audio || !s) return;
    const src = audio.createBufferSource(), g = audio.createGain();
    src.buffer = s.d; src.playbackRate.value = s.vel || 1; g.gain.value = s.vol == null ? 1 : s.vol;
    src.connect(g).connect(audio.destination); src.start();
  }
  function vibrar(fuerza) {
    enviar({ tipo: 'vibrar', fuerza: fuerza || 'suave' });
    if (!hayApp() && navigator.vibrate) navigator.vibrate(fuerza === 'fuerte' ? 120 : fuerza === 'golpe' ? 60 : 15);
  }

  // ---- Puntos ----
  let puntos = 0;
  const pesosDef = {};
  function sumar(que, n) {
    n = n || 1;
    const p = datos.puntos || pesosDef;
    puntos += (p[que] || 0) * n;
    enviar({ tipo: 'sumar', que, n });
    return puntos;
  }

  // ---- Carga ----
  function carga(p) { $('ovi-carga-barra').style.width = Math.round(100 * Math.min(1, p)) + '%'; }
  function cargado() { $('ovi-carga').classList.remove('ver'); enviar({ tipo: 'listo' }); }

  // ---- Presentación ----
  let introActual = null;
  function intro(o) {
    introActual = o;
    // Dentro de la app, la entrada del juego (descripción, nivel, ¡Jugar!)
    // la muestra la app: acá se arranca directo, sin una segunda portada.
    if (hayApp()) { $('ovi-jugar').onclick(); return; }
    $('ovi-titulo').textContent = o.titulo || '';
    $('ovi-ref').textContent = o.referencia || '';
    $('ovi-historia').textContent = o.historia || '';
    $('ovi-consejos').innerHTML = '';
    for (const [icono, texto] of o.consejos || []) {
      const d = document.createElement('div');
      const b = document.createElement('b');
      const svg = ico(icono);
      if (svg) b.innerHTML = svg; else b.textContent = icono;
      const t = document.createElement('span'); t.innerHTML = conIconos(texto);
      d.appendChild(b); d.appendChild(t);
      $('ovi-consejos').appendChild(d);
    }
    $('ovi-dibujo').innerHTML = o.dibujo && R.img[o.dibujo] ? `<img src="${R.img[o.dibujo]}" alt="">` : '';
    $('ovi-intro').style.backgroundImage = o.fondo && R.img[o.fondo] ? `url(${R.img[o.fondo]})` : '';
    $('ovi-jugar').innerHTML = ico('jugar') + ' ¡A jugar! · Nivel ' + Number(datos.nivel);
    $('ovi-menos').innerHTML = ico('boton_izq');
    $('ovi-mas').innerHTML = ico('boton_der');
    $('ovi-nivel-n').textContent = 'Nivel ' + datos.nivel;
    $('ovi-elegir').style.display = hayApp() ? 'none' : 'flex';
    $('ovi-intro').classList.add('ver');
    $('ovi-final').classList.remove('ver');
    mostrarJuego(false);
  }
  $('ovi-menos').onclick = () => { datos.nivel = Math.max(1, datos.nivel - 1); if (introActual) intro(introActual.rehacer ? introActual.rehacer() : introActual); };
  $('ovi-mas').onclick = () => { datos.nivel += 1; if (introActual) intro(introActual.rehacer ? introActual.rehacer() : introActual); };
  $('ovi-jugar').onclick = () => {
    prenderAudio();
    if (!hayApp() && document.body.classList.contains('acostado') && document.documentElement.requestFullscreen && !document.fullscreenElement) {
      document.documentElement.requestFullscreen()
        .then(() => (screen.orientation && screen.orientation.lock ? screen.orientation.lock('landscape') : null))
        .catch((e) => console.warn('pantalla completa:', e));
    }
    $('ovi-intro').classList.remove('ver');
    puntos = 0;
    reiniciarAzar();
    mostrarJuego(true);
    if (introActual && introActual.alJugar) introActual.alJugar();
  };

  // ---- Botones, tablero, salir, aviso ----
  // Controles: botones cartoon (cruceta.js). o: { izq, der, arriba, abajo, a, b },
  // cada uno fn(apretado); «accion» es el botón A; aTexto/bTexto, rótulos.
  let hayControles = false;
  function controles(o) {
    // Sin ninguna función (juegos de tocar la pantalla) no se muestra.
    hayControles = ['izq', 'der', 'arriba', 'abajo', 'a', 'b', 'accion'].some((k) => typeof o[k] === 'function');
    Cruceta.armar(Object.assign({}, o, { a: o.a || o.accion || null, aTexto: o.aTexto || '' }));
  }
  function mostrarJuego(si) {
    // Se mide la velocidad solo mientras se juega (de cero en cada partida).
    if (si && !midiendo) muestras.length = 0;
    midiendo = si;
    Cruceta.ver(si && hayControles);
    // Dentro de la app, para salir está la de la app.
    $('ovi-salir').classList.toggle('ver', si && !hayApp());
    $('ovi-tablero').classList.toggle('ver', si);
  }
  let alSalir = null;
  $('ovi-salir').onclick = () => { if (alSalir) alSalir(); if (introActual) intro(introActual); };
  function tablero(html) { $('ovi-tablero').innerHTML = html; }
  let avisoT = null;
  function aviso(texto, seg) {
    const a = $('ovi-aviso');
    a.textContent = texto; a.classList.remove('ver'); void a.offsetWidth; a.classList.add('ver');
    clearTimeout(avisoT);
    avisoT = setTimeout(() => a.classList.remove('ver'), (seg || 1.6) * 1000);
  }

  // ---- Fin de la partida ----
  // Al terminar, si el juego manda o.consejo: las estrellas y una frase
  // corta de cómo ganar más (con 3, «¡Perfecto!»). Con «Continuar», los
  // premios.
  function fin(o) {
    // Desafío y parada: la app muestra el resultado; acá no hay resumen.
    if (modo() !== 'libre') {
      mostrarJuego(false);
      terminar(o);
      return;
    }
    if (o.consejo) {
      mostrarJuego(false);
      resumen(o, () => terminar(o));
      return;
    }
    terminar(o);
  }

  function resumen(o, seguir) {
    const e = Math.max(0, Math.min(3, o.estrellas | 0));
    $('ovi-resumen-titulo').textContent = o.titulo || (o.gano ? '¡Muy bien!' : '¡Casi!');
    $('ovi-resumen-estrellas').innerHTML = estrellas(e);
    $('ovi-resumen-consejo').textContent = e < 3 ? o.consejo : '¡Perfecto!';
    $('ovi-resumen-seguir').onclick = () => { $('ovi-resumen').classList.remove('ver'); seguir(); };
    $('ovi-resumen').classList.add('ver');
    unaLinea($('ovi-resumen-titulo'));
    unaLinea($('ovi-resumen-consejo'));
  }

  // Un texto en un solo renglón: si no entra, la letra se achica (hasta la
  // mitad). Solo si ni así entra, pasa a dos renglones cortando entre
  // palabras, nunca en medio de una.
  function unaLinea(el) {
    el.style.fontSize = '';
    el.style.whiteSpace = 'nowrap';
    const base = parseFloat(getComputedStyle(el).fontSize);
    let t = base;
    while (el.scrollWidth > el.clientWidth + 1 && t > base * 0.5) {
      t -= 1;
      el.style.fontSize = t + 'px';
    }
    if (el.scrollWidth > el.clientWidth + 1) el.style.whiteSpace = 'normal';
  }

  function terminar(o) {
    const m = { tipo: 'fin', gano: !!o.gano, estrellas: o.estrellas | 0, espigas: o.espigas | 0, talentos: o.talentos | 0, datos: Object.assign({}, o.datos || {}, medida()) };
    // Juegos de varias etapas por partida: hasta qué nivel llegó. Lamparita escondida atrapada.
    if (typeof o.nivel === 'number') m.nivel = o.nivel | 0;
    if (o.lamparas) m.lamparas = 1;
    // Desafío: la marca que compara el servidor.
    if (o.marca) {
      const mk = o.marca;
      m.marca = { ms: Math.max(0, Math.round(mk.ms || 0)), puntos: Math.max(0, mk.puntos | 0), extra: Math.max(0, mk.extra | 0), completo: mk.completo !== false, datos: mk.datos || {} };
    }
    enviar(m);
    mostrarJuego(false);
    if (hayApp()) return;
    $('ovi-final-titulo').textContent = o.titulo || (o.gano ? '¡Muy bien!' : '¡Casi!');
    $('ovi-final-estrellas').innerHTML = estrellas(o.estrellas | 0);
    $('ovi-final-puntos').textContent = puntos.toLocaleString('es') + ' puntos';
    $('ovi-seguir').textContent = o.gano ? 'Siguiente nivel' : 'Otra vez';
    $('ovi-seguir').onclick = () => {
      if (o.gano) datos.nivel++;
      if (introActual) intro(introActual.rehacer ? introActual.rehacer() : introActual);
    };
    $('ovi-final').classList.add('ver');
  }
  $('ovi-menu').onclick = () => { if (introActual) intro(introActual.rehacer ? introActual.rehacer() : introActual); };

  // Juego Phaser nítido, a la resolución de la pantalla (hasta 2×): con la
  // placa de video si se puede, si no con Canvas. Las escenas trabajan en
  // puntos de pantalla: ancho()/alto() y la cámara ya ampliada.
  // Hasta 2 puntos por punto de pantalla: nítido y liviano (a 3 el teléfono
  // dibuja más del doble y el juego se pone pesado).
  // Hasta 2 puntos por punto de pantalla. Un juego quieto (sin cosas
  // moviéndose en cada cuadro, como la sopa de letras, que solo se redibuja
  // al tocarla) puede pedir más con Ovi.nitidez(3) ANTES de Ovi.phaser: ahí
  // dibujar el doble no cuesta nada y las letras salen nítidas en las
  // pantallas de 3×. Para un juego con movimiento NO se sube: el teléfono
  // dibuja más del doble y se pone pesado.
  let dpr = Math.min(2, Math.max(1, window.devicePixelRatio || 1));
  const nitidez = (max) => { dpr = Math.min(Math.max(1, max || 2), Math.max(1, window.devicePixelRatio || 1)); };
  let juego = null;
  function suavizar() {
    const c = juego && juego.context;
    if (c) { c.imageSmoothingEnabled = true; c.imageSmoothingQuality = 'medium'; }
  }
  // Velocidad real en el teléfono: cuadros por segundo mientras se juega
  // (promedio y el peor 10 %), memoria y núcleos. Va con los datos de la
  // partida al servidor: así se ve qué juego sufre y en qué teléfonos.
  const muestras = [];
  let midiendo = false;
  setInterval(() => {
    if (!midiendo || !juego || !juego.loop) return;
    muestras.push(juego.loop.actualFps);
    if (muestras.length > 600) muestras.shift();
  }, 1000);
  function medida() {
    const v = muestras.slice(2).sort((a, b) => a - b); // sin los primeros segundos (carga)
    const prom = v.length ? v.reduce((a, b) => a + b, 0) / v.length : 0;
    return {
      fps: Math.round(prom), fps_bajo: Math.round(v.length ? v[Math.floor(v.length * 0.1)] : 0),
      memoria_gb: Math.round(navigator.deviceMemory || 0), nucleos: navigator.hardwareConcurrency || 0,
      resolucion: Math.round(dpr * 10), webgl: juego && juego.renderer && juego.renderer.type === Phaser.WEBGL ? 1 : 0,
    };
  }
  function phaser(conf) {
    juego = new Phaser.Game(Object.assign({
      // Servido por la app desde el teléfono (http://127.0.0.1): placa de
      // video (WebGL). Abierto como archivo: Canvas (con file:// el visor no
      // deja que la placa de video use los dibujos).
      type: location.protocol === 'file:' ? Phaser.CANVAS : Phaser.AUTO,
      parent: 'juego',
      scale: { mode: Phaser.Scale.NONE, width: innerWidth * dpr, height: innerHeight * dpr, zoom: 1 / dpr },
      render: { antialias: true },
      // Dibujos como <img>: dentro de la app vienen de archivos del teléfono.
      loader: { imageLoadType: 'HTMLImageElement' },
    }, conf));
    juego.events.once('ready', suavizar);
    addEventListener('resize', () => {
      juego.scale.resize(innerWidth * dpr, innerHeight * dpr);
      juego.scale.setZoom(1 / dpr);
      suavizar();
    });
    return juego;
  }
  // Los dibujos grandes se achican una sola vez al empezar, al tamaño que se
  // usan: dibujar una imagen enorme achicada en cada cuadro es lo que más
  // pesa en el teléfono. Fondos y fotos de rompecabezas quedan más grandes.
  function aligerar(escena) {
    const tope = (k) => (/fondo|\/fondos\//.test(k) ? 2600 : (/rompecabezas/.test(k) ? 1400 : 512)) * dpr / 2;
    // recorre-todo: la base ajusta la nitidez de CADA textura, íconos
    // incluidos. Elegir un dibujo para jugar va sobre R.propios.
    for (const k of Object.keys(R.img)) {
      if (!escena.textures.exists(k)) continue;
      const src = escena.textures.get(k).getSourceImage();
      const t = tope(k), m = Math.max(src.width, src.height);
      if (!m || m <= t) continue;
      // Por mitades, así queda suave.
      let img = src, w = src.width, h = src.height;
      const fw = Math.round(src.width * t / m), fh = Math.round(src.height * t / m);
      while (w / 2 > fw) {
        w = Math.round(w / 2); h = Math.round(h / 2);
        const cv = document.createElement('canvas'); cv.width = w; cv.height = h;
        const cx = cv.getContext('2d'); cx.imageSmoothingQuality = 'high'; cx.drawImage(img, 0, 0, w, h); img = cv;
      }
      const cv = document.createElement('canvas'); cv.width = fw; cv.height = fh;
      const cx = cv.getContext('2d'); cx.imageSmoothingQuality = 'high'; cx.drawImage(img, 0, 0, fw, fh);
      escena.textures.remove(k);
      escena.textures.addCanvas(k, cv);
    }
  }
  // En create() de cada escena: la cámara muestra puntos de pantalla.
  function camara(escena) {
    aligerar(escena);
    escena.cameras.main.setOrigin(0, 0).setZoom(dpr);
    escena.scale.on('resize', () => escena.cameras.main.setOrigin(0, 0).setZoom(dpr));
  }
  const ancho = () => (juego ? juego.scale.width : innerWidth * dpr) / dpr;
  const alto = () => (juego ? juego.scale.height : innerHeight * dpr) / dpr;
  // Degradé vertical en franjas (en Canvas, fillGradientStyle pinta un solo color).
  function degrade(g, x, y, w, h, arriba, abajo) {
    const C = Phaser.Display.Color, de = C.ValueToColor(arriba), a = C.ValueToColor(abajo), n = 32;
    for (let i = 0; i < n; i++) {
      const c = C.Interpolate.ColorWithColor(de, a, n - 1, i);
      g.fillStyle(C.GetColor(c.r, c.g, c.b), 1);
      g.fillRect(x, y + Math.floor(h * i / n), w, Math.ceil(h / n) + 1);
    }
    return g;
  }

  // Íconos del tablero y los consejos: los dibujos de la app (espiga,
  // talento, corazón, reloj de arena, estrella de Belén para los puntos…),
  // los mismos en todos los juegos (base/iconos.json → R.iconos). Dibujados
  // acá solo los de los controles (los botones A y B, flechas, toques).
  // Un nombre de la lista o la clave de un dibujo del juego (R.img).
  const O = '#2E2A28';
  const SVG = (d) => `<svg viewBox="0 0 24 24" class="ovi-ico" aria-hidden="true">${d}</svg>`;
  const MINI = 'width:.78em;height:.78em';
  const CONTROLES = {
    alerta: () => SVG(`<path d="M12 3l9.6 17H2.4z" fill="#FFB300" stroke="${O}" stroke-width="1.7" stroke-linejoin="round"/><path d="M12 9.5v5" stroke="${O}" stroke-width="2.2" stroke-linecap="round"/><circle cx="12" cy="17.4" r="1.3" fill="${O}"/>`),
    toque: () => SVG(`<circle cx="12" cy="9" r="6.5" fill="none" stroke="#4FC3F7" stroke-width="1.6" opacity=".8"/><path d="M10.2 21.5l-3-4.3c-.5-.8.4-1.7 1.2-1.1l1.4 1.1V8.6c0-.9 1.4-.9 1.4 0v5.2l5 .9c1 .2 1.6 1 1.5 2l-.5 4.8z" fill="#FFE0C2" stroke="${O}" stroke-width="1.4" stroke-linejoin="round"/>`),
    flechas: () => img('assets/iconos/boton-izq.png', MINI) + img('assets/iconos/boton-der.png', MINI),
    cruz: () => ['arriba', 'abajo', 'izq', 'der'].map((k) => img('assets/iconos/boton-' + k + '.png', 'width:.62em;height:.62em')).join(''),
    joystick: () => img('assets/iconos/joy-base.png'),
    A: () => img('assets/iconos/boton-a.png'),
    B: () => img('assets/iconos/boton-b.png'),
  };
  const img = (k, estilo) => R.img && R.img[k] ? `<img class="ovi-ico" src="${R.img[k]}" alt=""${estilo ? ` style="${estilo}"` : ''}>` : '';
  function ico(nombre) {
    if (CONTROLES[nombre]) return CONTROLES[nombre]();
    const dib = R.iconos || {};
    // El corazón perdido: el mismo dibujo, apagado.
    if (nombre === 'vacio') return dib.vacio ? img(dib.vacio) : img(dib.corazon, 'opacity:.25;filter:grayscale(1)');
    return img(dib[nombre] || nombre);
  }
  // Corazones del tablero: llenos los que quedan, vacíos los perdidos.
  const corazones = (n, max = 3) => '<span class="ovi-cor">' + ico('corazon').repeat(Math.max(0, n)) + ico('vacio').repeat(Math.max(0, max - n)) + '</span>';
  // Las 3 estrellas con el dibujo del juego: ganadas y apagadas.
  const estrellas = (n) => {
    const e = Math.max(0, Math.min(3, n | 0));
    return ico('estrella_si').repeat(e) + ico('estrella_no').repeat(3 - e);
  };
  // Un dato del tablero: ícono y número.
  const dato = (icono, texto) => `<span>${ico(icono)}${texto}</span>`;
  // En un texto, {e3} son tres estrellas con el dibujo del juego ({e2} dos,
  // {e1} una): nunca el símbolo ★.
  const conIconos = (texto) => String(texto).replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c])).replace(/\{e([123])\}/g, (_, n) => ico('estrella_si').repeat(+n)).replace(/\{(izq|der)\}/g, (_, k) => img('assets/iconos/boton-' + k + '.png'));
  // Ovejita (o carnerito) de costado, armada con sus partes (lado/rig.json en
  // R.rig): corre con las patas en diagonal, el cuerpo rebota y la cola se
  // mueve; quieta respira; al saltar encoge las patas. Los dibujos van en
  // assets/juegos/lado/. Devuelve { c (container), poner(t, pose, derecha) }.
  function ovejaLado(escena, alto, profundidad) {
    const quien = datos.personaje === 'ovejito' ? 'carnerito' : 'ovejita';
    const rig = R.rig && (R.rig[quien] || R.rig.ovejita);
    const c = escena.add.container(0, 0).setDepth(profundidad || 5);
    const s = alto / rig.size[1], partes = {};
    for (const p of rig.parts) {
      const img = p.img.replace('ovejita', quien);
      const im = escena.add.image(0, 0, 'assets/juegos/lado/' + img + '.png').setOrigin(p.px ?? 0.5, p.py ?? 0.5);
      im.setDisplaySize(p.w * s, p.h * s);
      c.add(im);
      partes[p.id] = { p, im };
    }
    const ancho = rig.size[0] * s;
    // Ubica las piezas (el centro de abajo del muñeco queda en 0, 0).
    function poner(t, pose, derecha) {
      const corre = pose === 'corre', salta = pose === 'salta';
      const paso = Math.sin(t * 2.4 * Math.PI * 2);
      const rebote = corre ? -Math.abs(paso) * 22 : (salta ? 0 : Math.sin(t * 2.6) * 4);
      for (const id in partes) {
        const { p, im } = partes[id];
        let rot = 0, dy = rebote;
        if (id.startsWith('pata')) {
          dy = id.includes('tras') ? rebote * 0.3 : rebote * 0.3;
          const fase = (id === 'pata-del' || id === 'pata-tras-lejos') ? 1 : -1;
          rot = corre ? paso * 0.55 * fase : (salta ? (id.includes('del') ? -0.6 : 0.6) : 0);
        } else if (id === 'cola') rot = Math.sin(t * 9) * 0.25;
        else if (id === 'cabeza') rot = corre ? Math.sin(t * 2.4 * Math.PI * 2 - 0.6) * 0.05 : Math.sin(t * 1.3) * 0.04;
        im.setPosition((p.x + (p.px ?? 0.5) * p.w) * s - ancho / 2, (p.y + (p.py ?? 0.5) * p.h + dy) * s - alto);
        im.setRotation(rot);
      }
      c.setScale(derecha === false ? -1 : 1, 1);
    }
    poner(0, 'quieta', true);
    return { c, poner, ancho, alto };
  }
  // El mensaje del final sale de las estrellas (regla de todos los juegos:
  // sin estrellas no hay felicitación). textos: [0, 1, 2, 3 estrellas].
  const textoFin = (estrellas, textos) => textos[Math.max(0, Math.min(3, estrellas | 0))];
  // Estilo de texto Phaser con la resolución de la pantalla.
  // (Sin tipografía propia, Phaser usa una de máquina de escribir: por eso la
  // de la app, Fredoka, va siempre por defecto.)
  const letra = (estilo) => Object.assign({ resolution: dpr, fontFamily: 'Fredoka, Nunito, system-ui, sans-serif' }, estilo);

  return {
    R, datos, hayApp, modo, azar, azarDe, ruta,
    get desafio() { return datos.desafio || {}; },
    get parada() { return datos.parada || {}; },
    get dpr() { return dpr; }, nitidez, phaser, camara, ancho, alto, letra, degrade, textoFin, ovejaLado, ico, corazones, dato, enviar, sonar, vibrar, sumar, carga, cargado, intro, controles, tablero, aviso, fin,
    get puntos() { return puntos; },
    pesos: (p) => Object.assign(pesosDef, p),
    alIniciar: (f) => { alIniciar = f; },
    alSalir: (f) => { alSalir = f; },
    horizontal: (si) => document.body.classList.toggle('acostado', si !== false),
  };
})();
