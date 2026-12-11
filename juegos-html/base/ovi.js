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
  window.oviIniciar = (d) => { Object.assign(datos, d || {}); if (alIniciar) alIniciar(); };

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
      const b = document.createElement('b'); b.textContent = icono;
      d.appendChild(b); d.appendChild(document.createTextNode(texto));
      $('ovi-consejos').appendChild(d);
    }
    $('ovi-dibujo').innerHTML = o.dibujo && R.img[o.dibujo] ? `<img src="${R.img[o.dibujo]}" alt="">` : '';
    $('ovi-intro').style.backgroundImage = o.fondo && R.img[o.fondo] ? `url(${R.img[o.fondo]})` : '';
    $('ovi-jugar').textContent = '▶ ¡A jugar! · Nivel ' + datos.nivel;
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
  function fin(o) {
    const m = { tipo: 'fin', gano: !!o.gano, estrellas: o.estrellas | 0, espigas: o.espigas | 0, talentos: o.talentos | 0, datos: o.datos || {} };
    // Juegos de varias etapas por partida: hasta qué nivel llegó. Lamparita escondida atrapada.
    if (typeof o.nivel === 'number') m.nivel = o.nivel | 0;
    if (o.lamparas) m.lamparas = 1;
    enviar(m);
    mostrarJuego(false);
    if (hayApp()) return;
    $('ovi-final-titulo').textContent = o.titulo || (o.gano ? '¡Muy bien!' : '¡Casi!');
    $('ovi-final-estrellas').textContent = '★'.repeat(o.estrellas | 0) + '☆'.repeat(3 - (o.estrellas | 0));
    $('ovi-final-puntos').textContent = puntos.toLocaleString('es') + ' puntos';
    $('ovi-seguir').textContent = o.gano ? 'Siguiente nivel' : 'Otra vez';
    $('ovi-seguir').onclick = () => {
      if (o.gano) datos.nivel++;
      if (introActual) intro(introActual.rehacer ? introActual.rehacer() : introActual);
    };
    $('ovi-final').classList.add('ver');
  }
  $('ovi-menu').onclick = () => { if (introActual) intro(introActual.rehacer ? introActual.rehacer() : introActual); };

  // Juego Phaser nítido: Canvas (WebGL rechaza los dibujos file:// del
  // teléfono) a la resolución real de la pantalla. Las escenas trabajan en
  // puntos de pantalla: ancho()/alto() y la cámara ya ampliada.
  const dpr = Math.min(3, Math.max(1, window.devicePixelRatio || 1));
  let juego = null;
  function suavizar() {
    const c = juego && juego.context;
    if (c) { c.imageSmoothingEnabled = true; c.imageSmoothingQuality = 'high'; }
  }
  function phaser(conf) {
    juego = new Phaser.Game(Object.assign({
      type: Phaser.CANVAS,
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
  // En create() de cada escena: la cámara muestra puntos de pantalla.
  function camara(escena) {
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
  const letra = (estilo) => Object.assign({ resolution: dpr }, estilo);

  return {
    R, datos, hayApp, dpr, phaser, camara, ancho, alto, letra, degrade, textoFin, ovejaLado, enviar, sonar, vibrar, sumar, carga, cargado, intro, controles, tablero, aviso, fin,
    get puntos() { return puntos; },
    pesos: (p) => Object.assign(pesosDef, p),
    alIniciar: (f) => { alIniciar = f; },
    alSalir: (f) => { alSalir = f; },
    horizontal: (si) => document.body.classList.toggle('acostado', si !== false),
  };
})();
