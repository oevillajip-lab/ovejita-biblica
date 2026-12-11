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
      const b = document.createElement('b');
      const svg = ico(icono);
      if (svg) b.innerHTML = svg; else b.textContent = icono;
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
  function fin(o) {
    const m = { tipo: 'fin', gano: !!o.gano, estrellas: o.estrellas | 0, espigas: o.espigas | 0, talentos: o.talentos | 0, datos: Object.assign({}, o.datos || {}, medida()) };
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

  // Juego Phaser nítido, a la resolución de la pantalla (hasta 2×): con la
  // placa de video si se puede, si no con Canvas. Las escenas trabajan en
  // puntos de pantalla: ancho()/alto() y la cámara ya ampliada.
  // Hasta 2 puntos por punto de pantalla: nítido y liviano (a 3 el teléfono
  // dibuja más del doble y el juego se pone pesado).
  const dpr = Math.min(2, Math.max(1, window.devicePixelRatio || 1));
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

  // Íconos de la app (los mismos dibujos: espiga, talento, lámpara, corazón,
  // trofeo, reloj…) para el tablero y los consejos, en lugar de emojis. Un
  // nombre de la lista o la clave de un dibujo del juego (R.img).
  const O = '#2E2A28';
  const SVG = (d) => `<svg viewBox="0 0 24 24" class="ovi-ico" aria-hidden="true">${d}</svg>`;
  const granos = () => { let g = ''; for (let i = 0; i < 3; i++) { const y = 24 * (0.72 - i * 0.18); g += `<ellipse cx="9.1" cy="${y}" rx="2.4" ry="3.8" transform="rotate(-34 9.1 ${y})" fill="#F2B84B" stroke="${O}" stroke-width="1.6"/><ellipse cx="14.9" cy="${y}" rx="2.4" ry="3.8" transform="rotate(34 14.9 ${y})" fill="#F2B84B" stroke="${O}" stroke-width="1.6"/>`; } return g; };
  const ICONOS = {
    espiga: () => SVG(`<line x1="12" y1="23" x2="12" y2="7" stroke="${O}" stroke-width="1.7" stroke-linecap="round"/>${granos()}<ellipse cx="12" cy="4.1" rx="2.4" ry="3.8" fill="#F2B84B" stroke="${O}" stroke-width="1.6"/>`),
    talento: () => SVG(`<circle cx="12" cy="12" r="10.5" fill="#FFC93C" stroke="${O}" stroke-width="1.7"/><circle cx="12" cy="12" r="7.6" fill="#F2A92B"/><path d="M8.4 8.6h7.2M12 8.6v7.8" stroke="${O}" stroke-width="2.4" stroke-linecap="round"/>`),
    corazon: () => SVG(`<path d="M12 21s-8.5-5.3-8.5-11.2C3.5 6.6 5.8 4.5 8.4 4.5c1.6 0 2.9.8 3.6 2.1.7-1.3 2-2.1 3.6-2.1 2.6 0 4.9 2.1 4.9 5.3C20.5 15.7 12 21 12 21z" fill="#E53935" stroke="${O}" stroke-width="1.6" stroke-linejoin="round"/><ellipse cx="8" cy="8.6" rx="1.6" ry="1" fill="#fff" opacity=".7"/>`),
    vacio: () => SVG(`<path d="M12 21s-8.5-5.3-8.5-11.2C3.5 6.6 5.8 4.5 8.4 4.5c1.6 0 2.9.8 3.6 2.1.7-1.3 2-2.1 3.6-2.1 2.6 0 4.9 2.1 4.9 5.3C20.5 15.7 12 21 12 21z" fill="#FFFFFF" fill-opacity=".55" stroke="${O}" stroke-width="1.6" stroke-linejoin="round"/>`),
    trofeo: () => SVG(`<path d="M7 3.5h10v5.2a5 5 0 0 1-10 0z" fill="#FFC93C" stroke="${O}" stroke-width="1.6" stroke-linejoin="round"/><path d="M7 5.2H4.2a3.3 3.3 0 0 0 3.6 4.4M17 5.2h2.8a3.3 3.3 0 0 1-3.6 4.4" fill="none" stroke="${O}" stroke-width="1.6"/><path d="M10.6 13.4h2.8l.6 3.6h-4z" fill="#F2A92B" stroke="${O}" stroke-width="1.4" stroke-linejoin="round"/><rect x="7.4" y="17" width="9.2" height="3.6" rx="1.2" fill="#8D5A3B" stroke="${O}" stroke-width="1.5"/>`),
    reloj: () => SVG(`<circle cx="12" cy="13" r="8.8" fill="#4FC3F7" stroke="${O}" stroke-width="1.7"/><circle cx="12" cy="13" r="6.4" fill="#fff"/><path d="M12 9v4.3l2.8 1.8" stroke="${O}" stroke-width="1.8" stroke-linecap="round" fill="none"/><rect x="10" y="1.6" width="4" height="2.6" rx="1" fill="${O}"/>`),
    estrella: () => SVG(`<path d="M12 2.5l2.8 5.9 6.4.8-4.7 4.4 1.2 6.4L12 17l-5.7 3 1.2-6.4-4.7-4.4 6.4-.8z" fill="#FFC93C" stroke="${O}" stroke-width="1.6" stroke-linejoin="round"/>`),
    alerta: () => SVG(`<path d="M12 3l9.6 17H2.4z" fill="#FFB300" stroke="${O}" stroke-width="1.7" stroke-linejoin="round"/><path d="M12 9.5v5" stroke="${O}" stroke-width="2.2" stroke-linecap="round"/><circle cx="12" cy="17.4" r="1.3" fill="${O}"/>`),
    toque: () => SVG(`<circle cx="12" cy="9" r="6.5" fill="none" stroke="#4FC3F7" stroke-width="1.6" opacity=".8"/><path d="M10.2 21.5l-3-4.3c-.5-.8.4-1.7 1.2-1.1l1.4 1.1V8.6c0-.9 1.4-.9 1.4 0v5.2l5 .9c1 .2 1.6 1 1.5 2l-.5 4.8z" fill="#FFE0C2" stroke="${O}" stroke-width="1.4" stroke-linejoin="round"/>`),
    flechas: () => SVG(`<circle cx="6.5" cy="12" r="5.6" fill="#4F6D8F" stroke="${O}" stroke-width="1.5"/><path d="M8 9.4L5 12l3 2.6z" fill="#fff"/><circle cx="17.5" cy="12" r="5.6" fill="#4F6D8F" stroke="${O}" stroke-width="1.5"/><path d="M16 9.4l3 2.6-3 2.6z" fill="#fff"/>`),
    cruz: () => SVG(`<circle cx="12" cy="4.6" r="3.9" fill="#4F6D8F" stroke="${O}" stroke-width="1.3"/><circle cx="12" cy="19.4" r="3.9" fill="#4F6D8F" stroke="${O}" stroke-width="1.3"/><circle cx="4.6" cy="12" r="3.9" fill="#4F6D8F" stroke="${O}" stroke-width="1.3"/><circle cx="19.4" cy="12" r="3.9" fill="#4F6D8F" stroke="${O}" stroke-width="1.3"/>`),
    A: () => SVG(`<circle cx="12" cy="12" r="10.4" fill="#E53935" stroke="${O}" stroke-width="1.7"/><text x="12" y="16.6" text-anchor="middle" font-size="13" font-weight="900" font-family="system-ui" fill="#fff">A</text>`),
    B: () => SVG(`<circle cx="12" cy="12" r="10.4" fill="#FFB300" stroke="${O}" stroke-width="1.7"/><text x="12" y="16.6" text-anchor="middle" font-size="13" font-weight="900" font-family="system-ui" fill="#fff">B</text>`),
    carta: () => SVG(`<rect x="4.5" y="2.5" width="15" height="19" rx="3" fill="#A87BF0" stroke="${O}" stroke-width="1.6"/><path d="M12 7.5l1.2 3.3 3.3 1.2-3.3 1.2L12 16.5l-1.2-3.3-3.3-1.2 3.3-1.2z" fill="#fff"/>`),
    pieza: () => SVG(`<path d="M4 7h4.2a2.4 2.4 0 1 1 4.6 0H17v4.2a2.4 2.4 0 1 1 0 4.6V20H4z" fill="#8BC34A" stroke="${O}" stroke-width="1.6" stroke-linejoin="round"/>`),
    muro: () => SVG(`<rect x="2.5" y="4" width="19" height="16" rx="1.5" fill="#E0A46A" stroke="${O}" stroke-width="1.6"/><path d="M2.5 9.3h19M2.5 14.7h19M9 4v5.3M15.5 9.3v5.4M9 14.7V20" stroke="${O}" stroke-width="1.3"/>`),
    pez: () => SVG(`<path d="M3 12c3-5 9.5-6.2 14-1.6l4-3v9.2l-4-3C12.5 18.2 6 17 3 12z" fill="#4FC3F7" stroke="${O}" stroke-width="1.6" stroke-linejoin="round"/><circle cx="8" cy="11" r="1.3" fill="${O}"/>`),
    puerta: () => SVG(`<path d="M5 21V7a7 7 0 0 1 14 0v14z" fill="#8D5A3B" stroke="${O}" stroke-width="1.6"/><path d="M8.4 21V8.8a3.6 3.6 0 0 1 7.2 0V21z" fill="#FFE082"/>`),
    pareja: () => SVG(`<path d="M8.5 17s-6-3.7-6-7.9c0-2.2 1.6-3.7 3.4-3.7 1.1 0 2 .6 2.6 1.5.5-.9 1.4-1.5 2.6-1.5 1.8 0 3.4 1.5 3.4 3.7 0 4.2-6 7.9-6 7.9z" fill="#F06292" stroke="${O}" stroke-width="1.4"/><path d="M15.5 21s-6-3.7-6-7.9c0-2.2 1.6-3.7 3.4-3.7 1.1 0 2 .6 2.6 1.5.5-.9 1.4-1.5 2.6-1.5 1.8 0 3.4 1.5 3.4 3.7 0 4.2-6 7.9-6 7.9z" fill="#E53935" stroke="${O}" stroke-width="1.4"/>`),
    huella: () => SVG(`<ellipse cx="12" cy="15.5" rx="4.6" ry="4" fill="#8E6BD8" stroke="${O}" stroke-width="1.3"/><circle cx="6" cy="9.5" r="2" fill="#8E6BD8" stroke="${O}" stroke-width="1.2"/><circle cx="9.6" cy="5.8" r="2" fill="#8E6BD8" stroke="${O}" stroke-width="1.2"/><circle cx="14.4" cy="5.8" r="2" fill="#8E6BD8" stroke="${O}" stroke-width="1.2"/><circle cx="18" cy="9.5" r="2" fill="#8E6BD8" stroke="${O}" stroke-width="1.2"/>`),
    nube: () => SVG(`<path d="M6.5 18.5a4 4 0 0 1-.4-8 5.6 5.6 0 0 1 10.8-1.6 4.8 4.8 0 1 1 .6 9.6z" fill="#fff" stroke="${O}" stroke-width="1.6"/>`),
    piedra: () => SVG(`<path d="M4 17l2.2-7.5L11 5.5l6.5 1.8 3 6.7-2.2 5.5H7z" fill="#9E9E9E" stroke="${O}" stroke-width="1.6" stroke-linejoin="round"/>`),
    luz: () => SVG(`<circle cx="12" cy="12" r="4.6" fill="#FFE082" stroke="${O}" stroke-width="1.5"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1" stroke="#FFB300" stroke-width="2" stroke-linecap="round"/>`),
  };
  function ico(nombre) {
    if (ICONOS[nombre]) return ICONOS[nombre]();
    if (R.img && R.img[nombre]) return `<img class="ovi-ico" src="${R.img[nombre]}" alt="">`;
    return '';
  }
  // Corazones del tablero: llenos los que quedan, vacíos los perdidos.
  const corazones = (n, max = 3) => '<span class="ovi-cor">' + ico('corazon').repeat(Math.max(0, n)) + ico('vacio').repeat(Math.max(0, max - n)) + '</span>';
  // Un dato del tablero: ícono y número.
  const dato = (icono, texto) => `<span>${ico(icono)}${texto}</span>`;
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
    R, datos, hayApp, dpr, phaser, camara, ancho, alto, letra, degrade, textoFin, ovejaLado, ico, corazones, dato, enviar, sonar, vibrar, sumar, carga, cargado, intro, controles, tablero, aviso, fin,
    get puntos() { return puntos; },
    pesos: (p) => Object.assign(pesosDef, p),
    alIniciar: (f) => { alIniciar = f; },
    alSalir: (f) => { alSalir = f; },
    horizontal: (si) => document.body.classList.toggle('acostado', si !== false),
  };
})();
