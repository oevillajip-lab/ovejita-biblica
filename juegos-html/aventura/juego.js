'use strict';
// (todo adentro de main: se arranca después de mostrar la pantalla de carga)
function main() {
// =====================================================================
// La gran aventura (Ovi): plataformas 2D de Génesis a Apocalipsis.
// Mismo motor que la versión de la app (armado, física, dibujo), en HTML.
// Habla con la app por OviApp (ver docs/juegos-web.md); suelta, se juega
// en el navegador con un selector de mundo.
// =====================================================================
const R = JSON.parse(document.getElementById('recursos').textContent);
const AV = R.aventura;
const FIS = AV.fisica || {};
const f = (k, d) => (typeof FIS[k] === 'number' ? FIS[k] : d);
const TAU = Math.PI * 2;
const CONTORNO = '#2E2A28';

// ---- La app -----------------------------------------------------------
const app = {
  hay: () => !!window.OviApp,
  enviar(m) {
    try { if (window.OviApp) window.OviApp.postMessage(JSON.stringify(m)); } catch (e) { console.error(e); }
  },
};
window.onerror = (msg, src, linea) => { app.enviar({ tipo: 'error', mensaje: msg + ' (línea ' + linea + ')' }); };
let datos = { edad: 3, nivel: 1, personaje: 'ovejita', puntos: null };
window.oviIniciar = (d) => {
  datos = Object.assign(datos, d || {});
  // En una parada de la aventura se juega el mundo de la parada (parada.nivel,
  // de 1 a 20); en el minijuego, el nivel del jugador.
  const enParada = datos.modo === 'parada' && datos.parada && Number(datos.parada.nivel) > 0;
  nivelJugador = Math.max(1, (enParada ? Number(datos.parada.nivel) : datos.nivel) | 0);
  if (cargados >= totalImg) mostrarIntro();
};

// ---- Dibujos y sonidos --------------------------------------------------
const IMG = {};
let cargados = 0;
const totalImg = Object.keys(R.img).length;
for (const [k, src] of Object.entries(R.img)) {
  const im = new Image();
  im.onload = () => { IMG[k] = aligerar(k, im); cargados++; avanceCarga(); };
  im.onerror = () => { cargados++; avanceCarga(); };
  im.src = src;
  IMG[k] = im;
}
function avanceCarga() {
  const barra = document.getElementById('carga-barra');
  if (barra) barra.style.width = Math.round(100 * cargados / totalImg) + '%';
  if (cargados >= totalImg) {
    document.getElementById('carga').classList.remove('ver');
    mostrarIntro();
  }
}
const aspecto = (k) => { const t = R.tam[k]; return t ? t[0] / t[1] : 1; };
const listo = (im) => im && (im.aligerado || (im.complete && im.naturalWidth > 0));
// Los dibujos grandes se achican una sola vez al cargar, al tamaño que se
// usan (dibujar imágenes enormes achicadas en cada cuadro pone pesado el
// juego en el teléfono). Los fondos quedan más grandes.
function aligerar(k, im) {
  const tope = (/fondo|franja|\/fondos\//.test(k) ? 2600 : 512) * Math.min(2, window.devicePixelRatio || 1) / 2;
  const m = Math.max(im.naturalWidth, im.naturalHeight);
  if (!m || m <= tope) return im;
  let src = im, w = im.naturalWidth, h = im.naturalHeight;
  const fw = Math.round(w * tope / m), fh = Math.round(h * tope / m);
  while (w / 2 > fw) {
    w = Math.round(w / 2); h = Math.round(h / 2);
    const cv = document.createElement('canvas'); cv.width = w; cv.height = h;
    const cx = cv.getContext('2d'); cx.imageSmoothingQuality = 'high'; cx.drawImage(src, 0, 0, w, h); src = cv;
  }
  const cv = document.createElement('canvas'); cv.width = fw; cv.height = fh;
  const cx = cv.getContext('2d'); cx.imageSmoothingQuality = 'high'; cx.drawImage(src, 0, 0, fw, fh);
  // Lo que el dibujo usa de una imagen: su tamaño natural y que está lista.
  cv.naturalWidth = fw; cv.naturalHeight = fh; cv.complete = true; cv.aligerado = true;
  return cv;
}
let audio = null;
const SND = {};
function prenderAudio() {
  if (audio) { if (audio.state === 'suspended') audio.resume(); return; }
  const C = window.AudioContext || window.webkitAudioContext;
  if (!C) return;
  audio = new C();
  for (const [k, s] of Object.entries(R.snd)) {
    const bin = atob(s.src.split(',')[1]);
    const buf = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) buf[i] = bin.charCodeAt(i);
    audio.decodeAudioData(buf.buffer).then(
      (d) => { SND[k] = { d, vol: s.vol, vel: s.vel }; },
      (e) => app.enviar({ tipo: 'error', mensaje: 'sonido ' + k + ': ' + e }));
  }
}
function sonar(k) {
  app.enviar({ tipo: 'sonido', nombre: k });
  if (app.hay()) return; // dentro de la app suena la app
  const s = SND[k];
  if (!audio || !s) return;
  const src = audio.createBufferSource(), g = audio.createGain();
  src.buffer = s.d;
  src.playbackRate.value = s.vel || 1;
  g.gain.value = s.vol == null ? 1 : s.vol;
  src.connect(g).connect(audio.destination);
  src.start();
}
function vibrar(fuerza, ms) {
  app.enviar({ tipo: 'vibrar', fuerza });
  if (!app.hay() && navigator.vibrate) navigator.vibrate(ms);
}

// ---- Datos de la aventura ------------------------------------------------
const NIVELES = AV.niveles;
const num = (m, k, d) => (m && typeof m[k] === 'number' ? m[k] : d);
function obj(id) {
  const m = AV.objetos[id];
  if (!m) return null;
  return {
    dibujo: m.dibujo || '', ancho: num(m, 'ancho', 0.1), alto: num(m, 'alto', 0.1), anim: m.anim || 'ninguna',
    dano: !!m.dano, animal: !!m.animal, impulso: num(m, 'impulso', 0), camina: num(m, 'camina', 0),
    rueda: num(m, 'rueda', 0), vuela: num(m, 'vuela', 0), cae: !!m.cae, empuja: num(m, 'empuja', 0),
    frena: num(m, 'frena', 0), premio: m.premio || null,
  };
}
const SUELO_DEF = { arriba: '#7CC24A', tierra: '#9A6A45', borde: '#3E6B24', detalle: '#86592F', dibujo: 'puntos' };
const CIELO_DEF = { arriba: '#52B2E4', abajo: '#CDEEFF', astro: 'sol', estrellas: false };

// Azar con semilla: cada mundo sale siempre igual (para el ranking).
function azar(semilla) {
  let a = semilla >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
function hash(s) {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); }
  return h >>> 0;
}

// ---- Estado ---------------------------------------------------------------
let nivelJugador = 1;
let N, indice, vuelta, dif;
let tramos = [], plats = [], cosas = [], agua = [], banderaX = 1e9, metaX = 30;
const S = {}; // la ovejita y la partida
let jugando = false;

function nivelActual() {
  indice = (nivelJugador - 1) % NIVELES.length;
  vuelta = Math.floor((nivelJugador - 1) / NIVELES.length);
  N = NIVELES[indice];
}

function pesos() {
  return datos.puntos || { espiga: 10, talento: 50, mana: 20, estrella: 30, bandera: 50, meta: 200 };
}
function sumar(que, n) {
  S.puntos += (pesos()[que] || 0) * (n || 1);
  app.enviar({ tipo: 'sumar', que, n: n || 1 });
}

// ---- Armado del camino (el mismo de la app) --------------------------------
function armar() {
  nivelActual();
  const rnd = azar(hash(N.id || 'n' + indice) ^ (vuelta * 7919));
  const rint = (n) => Math.floor(rnd() * n);
  dif = Math.min(1.2, Math.max(0, num(N, 'dificultad', 0.2) + vuelta * 0.15));
  const base = N.piezas || AV.piezas_comunes || { llano: 1 };
  const piezas = {};
  for (const [k, v] of Object.entries(base)) {
    piezas[k] = ['obstaculo', 'zanja', 'agua', 'escalones'].includes(k) ? v * (1 + dif) : v;
  }
  const premios = N.premios || { espiga: 12, talento: 1 };
  const obstaculos = N.obstaculos || [];
  const animales = N.animales || [];
  // En una parada el tramo puede ser más corto (parada.largo_factor, de
  // juegos.json → paradas.pruebas): así no dura lo que un mundo entero.
  const factorParada = datos.modo === 'parada' && datos.parada && Number(datos.parada.largo_factor) > 0 ? Number(datos.parada.largo_factor) : 1;
  const largo = num(N, 'largo', 30) * factorParada;
  const mazo = [];
  const elegir = () => {
    if (!mazo.length) {
      for (const [k, v] of Object.entries(piezas)) for (let i = 0; i < Math.round(v); i++) mazo.push(k);
      if (!mazo.length) mazo.push('llano');
      for (let i = mazo.length - 1; i > 0; i--) { const j = rint(i + 1); [mazo[i], mazo[j]] = [mazo[j], mazo[i]]; }
    }
    return mazo.pop();
  };
  const premioAlAzar = () => {
    const t = Object.values(premios).reduce((a, b) => a + b, 0);
    let r = rnd() * t;
    for (const [k, v] of Object.entries(premios)) { r -= v; if (r <= 0) return k; }
    return 'espiga';
  };
  tramos = []; plats = []; cosas = []; agua = []; banderaX = 1e9;
  let y = 0.8, x = -2;
  let pts = [[x, y]];
  x = 2.2; pts.push([x, y]);
  const poner = (id, cx, b) => {
    const o = obj(id);
    if (!o) return;
    cosas.push({ id, o, x: cx, y: b - o.vuela, origen: cx, dir: -1, vy: 0, cayendo: false, fuera: false, fase: rnd() * 6 });
  };
  const cortar = (hueco, conAgua) => {
    tramos.push(pts);
    if (conAgua) agua.push([x, x + hueco]);
    x += hueco;
    pts = [[x, y]];
  };
  const plat = (x0, y0, w, dx = 0, dy = 0, vel = 0, fase = 0) => plats.push({ x: x0, y: y0, w, x0, y0, dx, dy, vel, fase });
  let banderaPuesta = false;
  while (x < largo) {
    if (!banderaPuesta && x > largo * 0.5) {
      banderaPuesta = true;
      banderaX = x + 0.5;
      poner('bandera', banderaX, y);
      x += 1.2; pts.push([x, y]);
      continue;
    }
    switch (elegir()) {
      case 'subida': {
        const dy = 0.05 + rnd() * 0.09;
        x += 0.8 + rnd() * 0.6; y = Math.max(0.56, y - dy); pts.push([x, y]);
        x += 0.5; pts.push([x, y]);
        break;
      }
      case 'bajada': {
        const dy = 0.05 + rnd() * 0.09;
        x += 0.8 + rnd() * 0.6; y = Math.min(0.86, y + dy); pts.push([x, y]);
        x += 0.5; pts.push([x, y]);
        break;
      }
      case 'escalones': {
        const sube = y > 0.68 || rnd() < 0.5;
        for (let i = 0; i < 3; i++) {
          const ny = Math.min(0.86, Math.max(0.56, sube ? y - 0.055 : y + 0.055));
          x += 0.02; y = ny; pts.push([x, y]);
          x += 0.38; pts.push([x, y]);
        }
        break;
      }
      case 'zanja':
        x += 0.4; pts.push([x, y]);
        cortar(0.28 + rnd() * (0.18 + 0.3 * dif), false);
        x += 0.4; pts.push([x, y]);
        break;
      case 'agua': {
        x += 0.4; pts.push([x, y]);
        const ancho = 0.55 + rnd() * (0.3 + 0.4 * dif);
        const antes = x;
        cortar(ancho, true);
        if (ancho > 0.7) plat(antes + ancho / 2 - 0.17, y - 0.1, 0.34);
        x += 0.4; pts.push([x, y]);
        break;
      }
      case 'plataformas': {
        x += 0.4; pts.push([x, y]);
        const cuantas = 2 + rint(2);
        const hueco = 0.5 + cuantas * 0.45;
        const antes = x;
        cortar(hueco, rnd() < 0.4);
        for (let i = 0; i < cuantas; i++) {
          const ppx = antes + 0.2 + i * (hueco - 0.4) / Math.max(1, cuantas - 1) - 0.16;
          const ppy = y - 0.1 - (i % 2 ? 0.08 : 0);
          plat(ppx, ppy, 0.32);
          poner(premioAlAzar(), ppx + 0.16, ppy - 0.04);
        }
        x += 0.4; pts.push([x, y]);
        break;
      }
      case 'moviles': {
        // Pozo con plataformas que se mueven: hay que esperar el momento.
        x += 0.4; pts.push([x, y]);
        const ancho = 1.3 + rnd() * (0.3 + 0.4 * dif);
        const antes = x;
        cortar(ancho, rnd() < 0.5);
        const vel = f('moviles_velocidad', 0.25) * (1 + 0.6 * dif);
        if (rnd() < 0.5) {
          plat(antes + ancho / 2 - 0.15, y - 0.06, 0.3, ancho / 2 - 0.25, 0, vel);
          poner(premioAlAzar(), antes + ancho / 2, y - 0.1);
        } else {
          for (let i = 0; i < 2; i++) plat(antes + ancho * (i === 0 ? 0.3 : 0.7) - 0.14, y - 0.08, 0.28, 0, 0.1, vel, i * Math.PI);
        }
        x += 0.4; pts.push([x, y]);
        break;
      }
      case 'obstaculo': {
        if (!obstaculos.length) break;
        const id = obstaculos[rint(obstaculos.length)];
        const o = obj(id);
        x += 0.7; pts.push([x, y]);
        poner(id, x, o && o.cae ? y - 0.75 : y);
        x += o && o.empuja > 0 ? 1.1 : 0.7; pts.push([x, y]);
        break;
      }
      case 'animal': {
        if (!animales.length) break;
        const id = animales[rint(animales.length)];
        x += 0.8; pts.push([x, y]);
        poner(id, x, y);
        poner(premioAlAzar(), x, y - 0.4); // un premio arriba invita a saltar
        x += 0.8; pts.push([x, y]);
        break;
      }
      case 'premios': {
        const cuantos = 3 + rint(3);
        for (let i = 0; i < cuantos; i++) {
          const arco = Math.sin(Math.PI * i / Math.max(1, cuantos - 1));
          poner(premioAlAzar(), x + 0.3 + i * 0.16, y - 0.06 - arco * 0.12);
        }
        x += 0.4 + cuantos * 0.16; pts.push([x, y]);
        break;
      }
      default:
        x += 0.6 + rnd() * 0.6; pts.push([x, y]);
    }
  }
  x += 1.4; pts.push([x, y]);
  metaX = x;
  poner(N.meta || 'carpa', x + 0.2, y);
  x += 3; pts.push([x, y]);
  tramos.push(pts);
}

function alturaEn(t, x) {
  if (x < t[0][0] || x > t[t.length - 1][0]) return null;
  for (let i = 1; i < t.length; i++) {
    const a = t[i - 1], b = t[i];
    if (x <= b[0]) { const k = b[0] === a[0] ? 1 : (x - a[0]) / (b[0] - a[0]); return a[1] + (b[1] - a[1]) * k; }
  }
  return t[t.length - 1][1];
}
function piso(x) {
  for (const t of tramos) { const h = alturaEn(t, x); if (h != null) return h; }
  return null;
}

// ---- Física (la misma de la app) ------------------------------------------
const MEDIO = 0.045, ALTO = 0.11;
// Alto del dibujo de la ovejita (fisica.oveja_alto; la de la app usa 0.126).
const TAM_OVEJA = f('oveja_alto', 0.15);
const gravedad = () => f('gravedad', 4.4);
function velocidad() {
  const avance = Math.min(1, Math.max(0, S.px / metaX));
  return f('velocidad', 0.72) * (1 + f('velocidad_por_nivel', 0.015) * (nivelJugador - 1)) * (1 + f('en_el_camino', 0.15) * avance);
}

function empezar() {
  armar();
  muestras.length = 0;
  Object.assign(S, {
    px: 0.4, py: 0.8, vy: 0, mira: 1, seguro: 0.4, mover: 0, enPiso: true, sobre: null,
    coyote: 0, pideSalto: 0, herida: 0, estrella: 0, quieta: 0,
    corre: false, pideAire: false, saltosAire: 0,
    maxCorazones: Math.max(1, Math.min(9, Math.round(f('corazones', 3)))),
    espigas: 0, talentos: 0, pasoBandera: false, puntos: 0, fin: false, reloj: 0, tiempo: 0,
    aviso: N.titulo, avisoT: 2, ultimoPaso: 0,
  });
  S.corazones = S.maxCorazones;
  jugando = true;
}

function saltar() {
  if (!jugando || S.fin) return;
  S.pideSalto = 0.12;
  // Ya en el aire: el segundo toque es el doble salto.
  if (!S.enPiso && S.coyote <= 0) S.pideAire = true;
}
function soltarSalto() { if (S.vy < -0.6) S.vy *= 0.55; }
function avisar(t, seg) { S.aviso = t; S.avisoT = seg || 1.6; }

// Suelo firme cerca de [desde]: parejo a los dos lados (no al borde de un pozo)
// y sin nada que dañe cerca. Busca hacia atrás; si no hay, hacia adelante.
function sitioFirme(desde) {
  const firme = (x) => {
    const h = piso(x);
    if (h == null) return false;
    for (const d of [-0.6, -0.3, -0.15, 0.15, 0.3, 0.6]) {
      const q = piso(x + d);
      if (q == null || Math.abs(q - h) > 0.12) return false;
    }
    return !cosas.some((c) => !c.fuera && c.o.dano && Math.abs(c.x - x) < 0.5);
  };
  for (let x = desde; x > desde - 6 && x > -1.4; x -= 0.05) if (firme(x)) return x;
  for (let x = desde; x < desde + 6; x += 0.05) if (firme(x)) return x;
  return desde;
}

function paso(dt) {
  S.reloj += dt; S.tiempo += dt;
  S.avisoT = Math.max(0, S.avisoT - dt);
  S.herida = Math.max(0, S.herida - dt);
  S.quieta = Math.max(0, S.quieta - dt);
  S.estrella = Math.max(0, S.estrella - dt);
  S.pideSalto = Math.max(0, S.pideSalto - dt);
  S.coyote = S.enPiso ? 0.1 : Math.max(0, S.coyote - dt);

  // Las plataformas que se mueven llevan a la ovejita si está encima.
  for (const p of plats) {
    if (!p.vel) continue;
    const s = Math.sin(S.reloj * p.vel * TAU + p.fase);
    const nx = p.x0 + p.dx * s, ny = p.y0 + p.dy * s;
    if (p === S.sobre) { S.px += nx - p.x; S.py += ny - p.y; }
    p.x = nx; p.y = ny;
  }

  let empuje = 0, freno = 0;
  for (const c of cosas) {
    if (c.fuera) continue;
    if (c.o.empuja > 0 && Math.abs(S.px - c.x) < c.o.ancho / 2) empuje = c.o.empuja;
    if (c.o.frena > 0 && S.enPiso && Math.abs(S.px - c.x) < c.o.ancho / 2) freno = c.o.frena;
  }

  // Horizontal (con paredes: los escalones se saltan). B corre.
  if (S.mover) S.mira = S.mover;
  const mover = S.quieta > 0 ? 0 : S.mover * (S.corre ? f('correr', 1.6) : 1);
  const dx = (mover * velocidad() * (1 - freno) - empuje * 0.5) * dt;
  if (dx) {
    const nx = Math.max(-1.5, S.px + dx);
    const pf = piso(nx + MEDIO * Math.sign(dx));
    const pared = pf != null && pf < S.py - (S.enPiso ? 0.03 : 0.005);
    if (!pared) S.px = nx;
  }

  // Saltar (con un instante de gracia al borde y antes de tocar el piso).
  if (S.pideSalto > 0 && (S.enPiso || S.coyote > 0)) {
    S.vy = -f('salto', 1.7); S.pideSalto = 0; S.coyote = 0; S.enPiso = false; S.pideAire = false;
    sonar('salto');
  } else if (S.pideAire && S.saltosAire < f('saltos_en_el_aire', 1)) {
    S.vy = -f('salto', 1.7) * f('doble_salto', 0.85); S.saltosAire++; S.pideSalto = 0;
    sonar('salto'); vibrar('suave', 10);
  }
  S.pideAire = false;

  // Vertical: piso, plataformas y animales (que impulsan).
  const antes = S.py;
  S.vy += gravedad() * dt;
  S.py += S.vy * dt;
  const estabaEnPiso = S.enPiso && !S.sobre;
  S.enPiso = false;
  const p0 = piso(S.px);
  if (p0 != null && S.vy >= 0 && S.py >= p0 && antes <= p0 + 0.05) {
    S.py = p0; S.vy = 0; S.enPiso = true; S.seguro = S.px; S.saltosAire = 0;
  } else if (p0 != null && estabaEnPiso && S.vy >= 0 && S.py < p0 && p0 - S.py < 0.05) {
    // Bajando una pendiente: sigue pegada al suelo (no «salta» a cada paso).
    S.py = p0; S.vy = 0; S.enPiso = true; S.seguro = S.px;
  }
  S.sobre = null;
  for (const p of plats) {
    if (S.px + MEDIO > p.x && S.px - MEDIO < p.x + p.w && S.vy >= 0 && antes <= p.y + 0.002 && S.py >= p.y) {
      S.py = p.y; S.vy = 0; S.enPiso = true; S.sobre = p; S.saltosAire = 0;
    }
  }
  for (const c of cosas) {
    if (c.fuera || !c.o.animal) continue;
    const arriba = c.y - c.o.alto * 0.85;
    if (Math.abs(c.x - S.px) < c.o.ancho / 2 && S.vy > 0 && antes <= arriba + 0.01 && S.py >= arriba) {
      S.py = arriba; S.vy = -c.o.impulso; c.fase = 0; S.saltosAire = 0;
      sonar('rebote'); vibrar('suave', 15);
    }
  }

  // Patitas al correr.
  if (S.enPiso && S.mover) {
    const t = Math.floor(S.reloj * (S.corre ? 3.6 : 2.4));
    if (t !== S.ultimoPaso) { S.ultimoPaso = t; sonar('pasos'); }
  }

  // Se cayó a un pozo o al agua: vuelve parada en suelo firme (lejos del borde
  // del pozo), titilando, y se queda quieta un momento. No cae desde arriba.
  if (S.py > 1.2) {
    golpe(true);
    S.px = sitioFirme(S.pasoBandera ? banderaX : S.seguro);
    S.py = piso(S.px) ?? 0.8;
    S.vy = 0; S.enPiso = true; S.sobre = null; S.saltosAire = 0; S.coyote = 0; S.pideSalto = 0;
    S.seguro = S.px;
    S.quieta = f('quieta_al_volver', 0.8);
    S.herida = Math.max(S.herida, f('invencible', 1.3));
  }

  moverCosas(dt);
  tocarCosas();
  if (S.px >= metaX) terminar(true);
}

function moverCosas(dt) {
  for (const c of cosas) {
    if (c.fuera) continue;
    const o = c.o;
    c.fase += dt;
    if (o.camina > 0) {
      c.x += c.dir * o.camina * dt;
      if (Math.abs(c.x - c.origen) > 0.4) c.dir = -c.dir;
      const p = piso(c.x);
      if (p == null) { c.dir = -c.dir; c.x += c.dir * o.camina * dt * 2; } else if (o.vuela === 0) c.y = p;
    }
    if (o.rueda > 0 && c.x - S.px < 1.8) {
      c.x -= o.rueda * dt;
      const p = piso(c.x);
      if (p == null) { c.vy += gravedad() * dt; c.y += c.vy * dt; if (c.y > 1.3) c.fuera = true; } else c.y = p;
    }
    if (o.cae && !c.cayendo && c.x - S.px < 0.55 && c.x > S.px - 0.2) c.cayendo = true;
    if (c.cayendo) {
      c.vy += gravedad() * 0.8 * dt;
      c.y += c.vy * dt;
      const p = piso(c.x);
      if (p != null && c.y >= p) { c.y = p; c.cayendo = false; c.vy = 0; sonar('tuf'); }
      if (c.y > 1.3) c.fuera = true;
    }
  }
}

function tocarCosas() {
  for (const c of cosas) {
    if (c.fuera) continue;
    const o = c.o;
    const cerca = Math.abs(c.x - S.px) < (o.ancho / 2 + MEDIO) * 0.8 && S.py > c.y - o.alto && S.py - ALTO < c.y;
    if (!cerca) continue;
    if (o.premio) { c.fuera = true; juntar(o.premio); }
    else if (c.id === 'bandera' && !S.pasoBandera) {
      S.pasoBandera = true; sumar('bandera'); sonar('estrella');
      avisar('¡Bandera! Si caes, vuelves acá');
    } else if (o.dano) golpe(false);
  }
}

function juntar(premio) {
  switch (premio) {
    case 'espiga': S.espigas++; sonar('espiga'); break;
    case 'talento': S.talentos++; sonar('moneda'); break;
    case 'mana': S.corazones = Math.min(S.maxCorazones, S.corazones + 1); sonar('comer'); break;
    case 'estrella': S.estrella = f('estrella_segundos', 6); sonar('perfecto'); avisar('¡La estrella te cuida!'); break;
  }
  sumar(premio);
}

function golpe(forzado) {
  if (!forzado && (S.herida > 0 || S.estrella > 0)) return;
  if (forzado && S.herida > 0) return; // cayó justo después de otro golpe
  vibrar('golpe', 60);
  sonar('herida');
  S.corazones--;
  S.herida = f('invencible', 1.3);
  if (!forzado) S.vy = -0.9;
  if (S.corazones <= 0) terminar(false);
}

function terminar(gano) {
  if (S.fin) return;
  S.fin = true; S.mover = 0;
  if (gano) { sumar('meta'); sonar('ganar'); } else sonar('perder');
  const estrellas = gano ? (S.corazones === S.maxCorazones ? 3 : 2) : (S.pasoBandera ? 1 : 0);
  // Sin estrellas no hay «casi»: el mensaje sale de las estrellas.
  avisar(gano ? '¡Llegaste!' : (estrellas ? '¡Casi! Llegaste a la bandera' : 'No llegaste esta vez. ¡Inténtalo otra vez!'), 3);
  setTimeout(() => {
    jugando = false;
    app.enviar({ tipo: 'fin', gano, estrellas, espigas: S.espigas, talentos: S.talentos, datos: Object.assign({ segundos: Math.round(S.tiempo) }, medida()) });
    if (!app.hay()) mostrarFinal(gano, estrellas);
  }, 1500);
}

// ---- Dibujo -----------------------------------------------------------------
const lienzo = document.getElementById('lienzo');
const g = lienzo.getContext('2d');
let W = 0, H = 0;
function medir() {
  // Hasta 2 puntos por punto de pantalla: nítido y liviano.
  const r = Math.min(2, window.devicePixelRatio || 1);
  W = window.innerWidth; H = window.innerHeight;
  lienzo.width = Math.round(W * r); lienzo.height = Math.round(H * r);
  g.setTransform(r, 0, 0, r, 0, 0);
}
window.addEventListener('resize', medir);
medir();

function sol(c, x, y, r, t) {
  c.save();
  c.strokeStyle = '#FFD54A'; c.lineWidth = r * 0.16; c.lineCap = 'round';
  const pulso = 1 + 0.06 * Math.sin(t * 2);
  for (let i = 0; i < 12; i++) {
    const a = t * 0.15 + i * Math.PI / 6;
    c.beginPath();
    c.moveTo(x + Math.cos(a) * r * 1.3, y + Math.sin(a) * r * 1.3);
    c.lineTo(x + Math.cos(a) * r * 1.75 * pulso, y + Math.sin(a) * r * 1.75 * pulso);
    c.stroke();
  }
  c.fillStyle = '#FFC93C'; c.beginPath(); c.arc(x, y, r, 0, TAU); c.fill();
  c.strokeStyle = CONTORNO; c.lineWidth = r * 0.12; c.stroke();
  c.fillStyle = CONTORNO;
  c.beginPath(); c.arc(x - r * 0.32, y - r * 0.1, r * 0.1, 0, TAU); c.fill();
  c.beginPath(); c.arc(x + r * 0.32, y - r * 0.1, r * 0.1, 0, TAU); c.fill();
  c.lineWidth = r * 0.1;
  c.beginPath(); c.moveTo(x - r * 0.35, y + r * 0.2); c.quadraticCurveTo(x, y + r * 0.55, x + r * 0.35, y + r * 0.2); c.stroke();
  c.restore();
}
function luna(c, x, y, r) {
  c.save();
  c.fillStyle = 'rgba(255,246,200,0.13)'; c.beginPath(); c.arc(x, y, r * 1.6, 0, TAU); c.fill();
  // Cuarto creciente: la luna menos un mordisco (recortado a la luna).
  c.beginPath(); c.arc(x, y, r, 0, TAU); c.clip();
  c.beginPath(); c.arc(x, y, r, 0, TAU);
  c.moveTo(x + r * 0.5 + r * 0.85, y - r * 0.25);
  c.arc(x + r * 0.5, y - r * 0.25, r * 0.85, 0, TAU, true);
  c.fillStyle = '#FFF1B0'; c.fill();
  c.restore();
}
function espiga(c, x, y, s) { // el dibujo oficial (EspigaIcon), arriba a la izquierda en (x, y)
  c.save(); c.translate(x, y);
  c.strokeStyle = CONTORNO; c.lineWidth = s * 0.07; c.lineCap = 'round';
  c.beginPath(); c.moveTo(s * 0.5, s * 0.95); c.lineTo(s * 0.5, s * 0.3); c.stroke();
  const grano = (cx, cy, a) => {
    c.save(); c.translate(cx, cy); c.rotate(a);
    c.beginPath(); c.ellipse(0, 0, s * 0.1, s * 0.16, 0, 0, TAU);
    c.fillStyle = '#F2B84B'; c.fill(); c.stroke(); c.restore();
  };
  for (let i = 0; i < 3; i++) { const yy = s * (0.72 - i * 0.18); grano(s * 0.38, yy, -0.6); grano(s * 0.62, yy, 0.6); }
  grano(s * 0.5, s * 0.17, 0);
  c.restore();
}
function talento(c, x, y, s) { // moneda con T (TalentoIcon)
  c.save(); c.translate(x + s / 2, y + s / 2);
  const r = s * 0.44;
  c.fillStyle = '#FFC93C'; c.beginPath(); c.arc(0, 0, r, 0, TAU); c.fill();
  c.fillStyle = '#F2A92B'; c.beginPath(); c.arc(0, 0, r * 0.72, 0, TAU); c.fill();
  c.strokeStyle = CONTORNO; c.lineWidth = s * 0.07; c.beginPath(); c.arc(0, 0, r, 0, TAU); c.stroke();
  c.lineWidth = s * 0.1; c.lineCap = 'round';
  c.beginPath(); c.moveTo(-s * 0.15, -s * 0.14); c.lineTo(s * 0.15, -s * 0.14); c.moveTo(0, -s * 0.14); c.lineTo(0, s * 0.18); c.stroke();
  c.strokeStyle = 'rgba(255,255,255,0.8)'; c.lineWidth = s * 0.06;
  c.beginPath(); c.arc(0, 0, r * 0.82, Math.PI * 1.1, Math.PI * 1.45); c.stroke();
  c.restore();
}
function fuego(c, w, h, t) { // tres llamas que se estiran (en una caja w x h, base abajo)
  const llama = (k, col, fase) => {
    const lw = w * k, alto = h * k * (1 + 0.08 * Math.sin(t * 9 + fase));
    const bx = w / 2, by = h;
    const tx = bx + Math.sin(t * 6 + fase) * lw * 0.12, ty = by - alto;
    c.beginPath(); c.moveTo(bx - lw / 2, by);
    c.quadraticCurveTo(bx - lw * 0.6, by - alto * 0.55, tx, ty);
    c.quadraticCurveTo(bx + lw * 0.6, by - alto * 0.55, bx + lw / 2, by);
    c.closePath(); c.fillStyle = col; c.fill();
  };
  llama(1, '#E53935', 0); llama(0.72, '#FF9800', 1.3); llama(0.45, '#FFEB3B', 2.1);
  c.fillStyle = '#6D4C41'; c.beginPath(); c.roundRect(w * 0.1, h * 0.9, w * 0.8, h * 0.1, 4); c.fill();
}
function tiniebla(c, w, h, t) {
  c.beginPath();
  for (let i = 0; i <= 14; i++) {
    const a = i * TAU / 14, r = 1 + 0.12 * Math.sin(a * 3 + t * 4);
    const x = w / 2 + Math.cos(a) * w * 0.48 * r, y = h / 2 + Math.sin(a) * h * 0.44 * r;
    if (i) c.lineTo(x, y); else c.moveTo(x, y);
  }
  c.closePath(); c.fillStyle = 'rgba(38,27,58,0.9)'; c.fill();
  for (const dx of [-0.16, 0.16]) {
    const ox = w / 2 + w * dx, oy = h / 2 - h * 0.06;
    c.fillStyle = '#fff'; c.beginPath(); c.arc(ox, oy, w * 0.09, 0, TAU); c.fill();
    c.fillStyle = '#261B3A'; c.beginPath(); c.arc(ox - w * 0.03, oy, w * 0.045, 0, TAU); c.fill();
  }
}
function viento(c, w, h, t) {
  c.strokeStyle = 'rgba(255,255,255,0.75)'; c.lineWidth = h * 0.035; c.lineCap = 'round';
  for (let i = 0; i < 5; i++) {
    const y = h * (0.15 + i * 0.17), x = w * (1 - ((t * 0.9 + i * 0.37) % 1.2));
    c.beginPath(); c.moveTo(x, y); c.lineTo(x + w * 0.3, y);
    c.arc(x + w * 0.3, y - h * 0.06, h * 0.06, Math.PI / 2, -Math.PI / 2, true);
    c.stroke();
  }
}

// Dibujo de una cosa en su caja (w x h, apoyada abajo) con su animación.
function dibujarCosa(c, k, x, y, w, h, t) {
  const o = k.o;
  c.save();
  c.translate(x, y); // arriba a la izquierda de la caja
  if (o.camina > 0 && k.dir > 0) { c.translate(w, 0); c.scale(-1, 1); }
  switch (o.anim) {
    case 'gelatina': { const s = 0.07 * Math.sin(t * 7); c.translate(w / 2, h); c.scale(1 + s, 1 - s); c.translate(-w / 2, -h); break; }
    case 'gira': c.translate(w / 2, h / 2); c.rotate(-t * 4); c.translate(-w / 2, -h / 2); break;
    case 'late': { const s = 1 + 0.05 * Math.abs(Math.sin(t * 5)); c.translate(w / 2, h); c.scale(s, s); c.translate(-w / 2, -h); break; }
    case 'flota': c.translate(0, Math.sin(t * 2.5) * 5); break;
    case 'tiembla': c.translate(Math.sin(t * 40) * 1.5, 0); break;
  }
  const d = o.dibujo;
  if (d === 'icono:espiga') espiga(c, (w - h) / 2, 0, h);
  else if (d === 'icono:talento') talento(c, (w - h) / 2, 0, h);
  else if (d === 'codigo:fuego') fuego(c, w, h, t);
  else if (d === 'codigo:tiniebla') tiniebla(c, w, h, t);
  else if (d === 'codigo:viento') viento(c, w, h, t);
  else {
    const im = IMG['assets/juegos/' + d + '.png'];
    if (listo(im)) { // contener, apoyado abajo al centro
      const a = im.naturalWidth / im.naturalHeight;
      let dw = w, dh = w / a;
      if (dh > h) { dh = h; dw = h * a; }
      c.drawImage(im, (w - dw) / 2, h - dh, dw, dh);
    }
  }
  c.restore();
}

// La ovejita de costado con su esqueleto (como SideSheep de la app).
function oveja(c, cx, base, alto, t, pose, derecha, feliz) {
  const nombre = datos.personaje === 'ovejito' ? 'carnerito' : 'ovejita';
  const rig = R.rig[nombre];
  if (!rig) return;
  const [RW, RH] = rig.size;
  const P = {}; for (const p of rig.parts) P[p.id] = p;
  const esc = alto / RH;
  const run = pose === 'run', jump = pose === 'jump';
  const stride = t * 2.4 * TAU;
  const pisada = Math.abs(Math.sin(stride * 2));
  const bob = run ? -pisada * 20 : 0;
  const squash = run ? 0.035 * (pisada - 0.5) * 2 : (jump ? 0.05 : 0.012 * Math.sin(t * 0.42 * TAU));
  const resp = Math.sin(t * 0.42 * TAU);
  const piv = (p) => [p.x + p.w * p.px, p.y + p.h * p.py];
  const alrededor = (pv, ang = 0, sx = 1, sy = 1, mx = 0, my = 0) => {
    c.translate(pv[0] + mx, pv[1] + my); c.rotate(ang); c.scale(sx, sy); c.translate(-pv[0], -pv[1]);
  };
  const img = (p, otro) => {
    const im = IMG['assets/juegos/lado/' + (otro || p.img) + '.png'];
    if (listo(im)) c.drawImage(im, p.x, p.y, p.w, p.h);
  };
  const pata = (id, fase, encoge) => {
    const p = P[id];
    c.save();
    if (jump) alrededor(piv(p), encoge, 1, 0.9);
    else if (run) {
      const s = Math.sin(stride + fase), adelante = Math.max(0, Math.cos(stride + fase));
      alrededor(piv(p), s * 0.55, 1, 1 - 0.12 * adelante);
    }
    img(p); c.restore();
  };
  const parpadeo = (t * 0.7) % 3.2 < 0.12;
  const cabezaImg = feliz ? nombre + '-cabeza-feliz' : (parpadeo ? nombre + '-cabeza-guino' : nombre + '-cabeza');
  c.save();
  c.translate(cx, base);
  if (!derecha) c.scale(-1, 1);
  c.scale(esc, esc);
  c.translate(-RW / 2, -RH);
  const cuerpo = P['cuerpo'];
  alrededor([cuerpo.x + cuerpo.w / 2, 690], 0, 1 - squash * 0.6, 1 + squash, 0, bob);
  pata('pata-tras-lejos', 0, 0.6);
  pata('pata-del-lejos', Math.PI, -0.5);
  c.save();
  alrededor(piv(cuerpo), run ? Math.sin(stride + 0.6) * 0.035 : (jump ? -0.09 : 0), 1, run || jump ? 1 : 1 + 0.012 * resp);
  c.save();
  const angCabeza = run ? Math.sin(stride * 2 - 1.1) * 0.05 : jump ? -0.16
    : Math.sin(t * 0.23 * TAU) * 0.05 + Math.sin(t * 0.61 * TAU) * 0.015;
  alrededor(piv(P['cabeza']), angCabeza - (feliz ? 0.08 : 0), 1, 1, 0, run ? pisada * 6 : 2 * resp);
  img(P['cabeza'], cabezaImg);
  c.restore();
  img(cuerpo);
  c.save();
  alrededor(piv(P['cola']), Math.sin(t * (run || feliz ? 18 : 4.5)) * 0.35);
  img(P['cola']);
  c.restore();
  c.restore();
  pata('pata-tras', Math.PI, 0.8);
  pata('pata-del', 0, -0.7);
  c.restore();
}

function oscurecer(hex, k) { // mezcla con negro
  const n = parseInt(hex.slice(1), 16);
  const r = (n >> 16) & 255, gg = (n >> 8) & 255, b = n & 255;
  return `rgb(${Math.round(r * (1 - k))},${Math.round(gg * (1 - k))},${Math.round(b * (1 - k))})`;
}
const color = (v, d) => (typeof v === 'string' && v[0] === '#' ? (v.length === 9 ? '#' + v.slice(3) + v.slice(1, 3) : v) : d);

function dibujarSuelo(cam, h, t) {
  const sx = (x) => (x - cam) * h;
  const su = Object.assign({}, SUELO_DEF, AV.suelos[N.suelo] || {});
  // Pozos: un hueco oscuro.
  for (let i = 1; i < tramos.length; i++) {
    const a = tramos[i - 1], b = tramos[i];
    if (sx(b[0][0]) < 0 || sx(a[a.length - 1][0]) > W) continue;
    const arriba = Math.min(a[a.length - 1][1], b[0][1]) * h + h * 0.03;
    const gr = g.createLinearGradient(0, arriba, 0, h);
    gr.addColorStop(0, oscurecer(su.tierra, 0.45)); gr.addColorStop(1, oscurecer(su.borde, 0.75));
    g.fillStyle = gr;
    g.fillRect(sx(a[a.length - 1][0]), arriba, sx(b[0][0]) - sx(a[a.length - 1][0]), h - arriba);
  }
  // Agua.
  for (const [a, b] of agua) {
    if (sx(b) < 0 || sx(a) > W) continue;
    g.beginPath(); g.moveTo(sx(a), h);
    for (let x = sx(a); x <= sx(b); x += 6) g.lineTo(x, 0.9 * h + Math.sin(x * 0.05 + t * 3) * h * 0.008);
    g.lineTo(sx(b), h); g.closePath();
    g.fillStyle = '#3B8FD9'; g.fill();
    g.strokeStyle = '#9FD4FF'; g.lineWidth = h * 0.006; g.stroke();
  }
  for (const tr of tramos) {
    const desde = tr[0][0], hasta = tr[tr.length - 1][0];
    if (sx(hasta) < -10 || sx(desde) > W + 10) continue;
    g.beginPath(); g.moveTo(sx(desde), h + 2);
    for (const [x, y] of tr) g.lineTo(sx(x), y * h);
    g.lineTo(sx(hasta), h + 2); g.closePath();
    g.fillStyle = su.tierra; g.fill();
    // Textura fija al mundo.
    g.save(); g.clip();
    g.strokeStyle = su.detalle; g.fillStyle = su.detalle; g.lineWidth = h * 0.005; g.lineCap = 'round';
    const pasoT = 0.09;
    const d0 = Math.max(desde, cam - 0.2), d1 = Math.min(hasta, cam + W / h + 0.2);
    let i = Math.floor(d0 / pasoT);
    for (let x = i * pasoT; x < d1; x += pasoT, i++) {
      for (let fila = 0; fila < 4; fila++) {
        const y = 0.6 + fila * 0.09 + ((i * 7 + fila * 3) % 5) * 0.012;
        const ppx = sx(x + ((i * 13 + fila * 5) % 7) * 0.008);
        if (su.dibujo === 'ladrillos') {
          const desf = fila % 2 ? pasoT / 2 : 0;
          g.beginPath();
          g.moveTo(sx(x + desf), (0.6 + fila * 0.09) * h); g.lineTo(sx(x + desf), (0.69 + fila * 0.09) * h);
          g.moveTo(sx(x), (0.6 + fila * 0.09) * h); g.lineTo(sx(x + pasoT), (0.6 + fila * 0.09) * h);
          g.stroke();
        } else if (su.dibujo === 'grietas') {
          if ((i + fila) % 3 === 0) { g.beginPath(); g.moveTo(ppx, y * h); g.lineTo(ppx + h * 0.02, (y + 0.025) * h); g.stroke(); }
        } else { g.beginPath(); g.arc(ppx, y * h, h * 0.006, 0, TAU); g.fill(); }
      }
    }
    g.restore();
    // Borde de arriba siguiendo el perfil.
    g.lineJoin = 'round';
    g.beginPath(); g.moveTo(sx(tr[0][0]), tr[0][1] * h + h * 0.018);
    for (const [x, y] of tr.slice(1)) g.lineTo(sx(x), y * h + h * 0.018);
    g.strokeStyle = su.arriba; g.lineWidth = h * 0.04; g.stroke();
    g.beginPath(); g.moveTo(sx(tr[0][0]), tr[0][1] * h);
    for (const [x, y] of tr.slice(1)) g.lineTo(sx(x), y * h);
    g.strokeStyle = su.borde; g.lineWidth = h * 0.007; g.stroke();
    g.beginPath();
    g.moveTo(sx(desde), tr[0][1] * h); g.lineTo(sx(desde), h);
    g.moveTo(sx(hasta), tr[tr.length - 1][1] * h); g.lineTo(sx(hasta), h);
    g.stroke();
  }
  for (const p of plats) {
    if (sx(p.x + p.w) < 0 || sx(p.x) > W) continue;
    const r = h * 0.012;
    g.fillStyle = su.tierra; g.beginPath(); g.roundRect(sx(p.x), p.y * h, p.w * h, h * 0.055, r); g.fill();
    g.fillStyle = su.arriba; g.beginPath(); g.roundRect(sx(p.x), p.y * h, p.w * h, h * 0.018, [r, r, 0, 0]); g.fill();
    g.strokeStyle = su.borde; g.lineWidth = h * 0.006; g.beginPath(); g.roundRect(sx(p.x), p.y * h, p.w * h, h * 0.055, r); g.stroke();
  }
}

function dibujarMundo() {
  const h = H, w = W, t = S.reloj;
  const cam = Math.max(-0.4, S.px - (w / h) * 0.33);
  const sx = (x) => (x - cam) * h;
  const ci = Object.assign({}, CIELO_DEF, AV.cielos[N.cielo] || {});
  const gr = g.createLinearGradient(0, 0, 0, h);
  gr.addColorStop(0, color(ci.arriba, '#52B2E4')); gr.addColorStop(1, color(ci.abajo, '#CDEEFF'));
  g.fillStyle = gr; g.fillRect(0, 0, w, h);
  if (ci.estrellas) {
    const rnd = azar(3);
    for (let i = 0; i < 36; i++) {
      const x = rnd() * w, y = rnd() * h * 0.5, rr = 1 + rnd() * 1.6;
      g.fillStyle = `rgba(255,255,255,${0.4 + 0.6 * (0.5 + 0.5 * Math.sin(t * 2 + i))})`;
      g.beginPath(); g.arc(x, y, rr, 0, TAU); g.fill();
    }
  }
  if (ci.astro === 'sol') sol(g, w * 0.82, h * 0.15, h * 0.065, t);
  else if (ci.astro === 'luna') luna(g, w * 0.82, h * 0.15, h * 0.065);
  // Fondo del mundo: una imagen que se repite y va más lento.
  if (N.fondo && listo(IMG[N.fondo])) {
    const aw = h * aspecto(N.fondo);
    for (let x = -(((cam * h * 0.3) % aw) + aw) % aw; x < w; x += aw) g.drawImage(IMG[N.fondo], x, 0, aw + 1, h);
  }
  // Franja de paisaje sin cielo, apoyada sobre el suelo.
  if (N.franja && listo(IMG[N.franja])) {
    const af = num(N, 'alto_franja', 0.42);
    const fw = h * af * aspecto(N.franja);
    for (let x = -(((cam * h * 0.4) % fw) + fw) % fw; x < w; x += fw) g.drawImage(IMG[N.franja], x, h * (0.82 - af), fw + 1, h * af);
  }
  if (N.tinte) { g.fillStyle = color(N.tinte, 'transparent'); g.fillRect(0, 0, w, h); }
  dibujarSuelo(cam, h, t);
  for (const c of cosas) {
    if (c.fuera || sx(c.x + c.o.ancho) < -20 || sx(c.x - c.o.ancho) > w + 20) continue;
    const hunde = c.o.premio || c.o.vuela ? 0 : h * 0.01; // apoyado sobre el pasto
    dibujarCosa(g, c, sx(c.x) - c.o.ancho * h / 2, c.y * h - c.o.alto * h + hunde, c.o.ancho * h, c.o.alto * h, t + c.fase);
  }
  // Sombra y ovejita.
  const p = piso(S.px);
  if (p != null) {
    g.fillStyle = `rgba(0,0,0,${Math.min(0.22, Math.max(0.05, 0.22 - (p - S.py) * 0.5))})`;
    g.beginPath(); g.ellipse(sx(S.px), p * h, h * 0.045, h * 0.008, 0, 0, TAU); g.fill();
  }
  if (!(S.herida > 0 && Math.floor(S.herida * 10) % 2 === 0)) {
    if (S.estrella > 0) {
      const brillo = g.createRadialGradient(sx(S.px), S.py * h - h * 0.06, 2, sx(S.px), S.py * h - h * 0.06, h * 0.12);
      brillo.addColorStop(0, 'rgba(255,224,130,0.75)'); brillo.addColorStop(1, 'rgba(255,224,130,0)');
      g.fillStyle = brillo; g.fillRect(sx(S.px) - h * 0.12, S.py * h - h * 0.18, h * 0.24, h * 0.24);
    }
    const pose = !S.enPiso ? 'jump' : (S.mover ? 'run' : 'idle');
    oveja(g, sx(S.px), S.py * h + h * 0.012, h * TAM_OVEJA, t, pose, S.mira > 0, S.estrella > 0);
  } else {
    g.globalAlpha = 0.35;
    oveja(g, sx(S.px), S.py * h + h * 0.012, h * TAM_OVEJA, t, 'jump', S.mira > 0, false);
    g.globalAlpha = 1;
  }
  dibujarTablero(w, h);
}

// Íconos del tablero: los dibujos de la app (los mismos que los otros juegos).
const ICO = {
  corazon: 'assets/juegos/honda/premio-corazon.png',
  espiga: 'assets/juegos/honda/premio-espiga.png',
  puntos: 'assets/juegos/objetos/estrella-belen.png',
  reloj: 'assets/iconos/reloj.png',
};

// Un ícono centrado en la altura y, dentro de un cuadro de lado s.
function icono(k, x, y, s, alfa = 1) {
  const im = IMG[ICO[k]];
  const iw = im && (im.naturalWidth || im.width), ih = im && (im.naturalHeight || im.height);
  if (!iw || !ih) return;
  const e = s / Math.max(iw, ih);
  g.globalAlpha = alfa;
  g.drawImage(im, x + (s - iw * e) / 2, y - ih * e / 2, iw * e, ih * e);
  g.globalAlpha = 1;
}

function dibujarTablero(w, h) {
  // Corazones, espigas, puntos y tiempo.
  g.save();
  g.font = '900 18px Fredoka, system-ui, sans-serif'; g.textBaseline = 'middle';
  let x = 12; const y = 22;
  for (let i = 0; i < S.maxCorazones; i++) {
    icono('corazon', x, y, 22, i < S.corazones ? 1 : 0.25); x += 25;
  }
  x += 8;
  const texto = (s) => {
    g.font = '900 18px Fredoka, system-ui, sans-serif';
    g.lineWidth = 4; g.strokeStyle = 'rgba(0,0,0,0.55)'; g.strokeText(s, x, y);
    g.fillStyle = '#fff'; g.fillText(s, x, y); x += g.measureText(s).width + 14;
  };
  icono('espiga', x, y, 24); x += 27; texto('' + S.espigas);
  icono('puntos', x, y, 24); x += 27; texto(S.puntos.toLocaleString('es'));
  icono('reloj', x, y, 22); x += 25;
  const seg = Math.floor(S.tiempo);
  texto(Math.floor(seg / 60) + ':' + String(seg % 60).padStart(2, '0'));
  g.restore();
  // Minimapa: los mundos de Génesis a Apocalipsis y el avance de este.
  const mw = Math.max(160, w * 0.42), mx = 10, my = 44, mh = 40;
  g.save();
  g.fillStyle = 'rgba(255,251,240,0.8)'; g.strokeStyle = '#5D4037'; g.lineWidth = 1.5;
  g.beginPath(); g.roundRect(mx, my, mw, mh, 14); g.fill(); g.stroke();
  const ix = mx + 14, iw = mw - 28, y1 = my + 12, y2 = my + 30;
  g.strokeStyle = 'rgba(93,64,55,0.5)'; g.lineWidth = 2;
  g.beginPath(); g.moveTo(ix, y1); g.lineTo(ix + iw, y1); g.moveTo(ix, y2); g.lineTo(ix + iw, y2); g.stroke();
  for (let i = 0; i < NIVELES.length; i++) {
    const cx = ix + iw * i / Math.max(1, NIVELES.length - 1);
    const este = i === indice;
    g.fillStyle = este ? '#FFB300' : (i < indice ? '#43A047' : '#BDB5A6');
    g.beginPath(); g.arc(cx, y1, este ? 5.5 : 3.2, 0, TAU); g.fill();
    if (este) { g.strokeStyle = '#5D4037'; g.lineWidth = 1.5; g.stroke(); }
  }
  const av = Math.min(1, Math.max(0, S.px / metaX));
  g.strokeStyle = '#43A047'; g.lineWidth = 3;
  g.beginPath(); g.moveTo(ix, y2); g.lineTo(ix + iw * av, y2); g.stroke();
  const xb = ix + iw * Math.min(1, banderaX / metaX);
  g.strokeStyle = S.pasoBandera ? '#43A047' : '#5D4037'; g.lineWidth = 1.5;
  g.beginPath(); g.moveTo(xb, y2 - 6); g.lineTo(xb, y2 + 1); g.stroke();
  g.fillStyle = '#E53935'; g.beginPath(); g.arc(ix + iw, y2, 4, 0, TAU); g.fill();
  g.fillStyle = '#fff'; g.beginPath(); g.arc(ix + iw * av, y2, 4.5, 0, TAU); g.fill();
  g.strokeStyle = '#5D4037'; g.stroke();
  g.restore();
  // Aviso.
  if (S.avisoT > 0 && S.aviso) {
    g.save();
    g.font = '900 20px Fredoka, system-ui, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    const tw = g.measureText(S.aviso).width + 36;
    g.fillStyle = 'rgba(255,251,240,0.93)'; g.strokeStyle = '#5D4037'; g.lineWidth = 2.5;
    g.beginPath(); g.roundRect(w / 2 - tw / 2, h * 0.28 - 20, tw, 40, 18); g.fill(); g.stroke();
    g.fillStyle = '#3E2723'; g.fillText(S.aviso, w / 2, h * 0.28);
    g.restore();
  }
}

// ---- Pantallas --------------------------------------------------------------
const $ = (id) => document.getElementById(id);
const intro = $('intro'), final = $('final'), salir = $('salir');
let ovejaIntro = 0;

function mostrarIntro() {
  nivelActual();
  jugando = false;
  // Dentro de la app, la entrada del juego la muestra la app: arranca directo.
  if (app.hay()) { $('jugar').onclick(); return; }
  $('titulo').textContent = N.titulo || '';
  $('ref').textContent = N.referencia || '';
  $('historia').textContent = N.historia || '';
  const fondo = N.fondo || 'assets/juegos/mundo/fondo-viajera.jpg';
  intro.style.backgroundImage = R.img[fondo] ? `url(${R.img[fondo]})` : '';
  $('menos').innerHTML = `<img src="${R.img['assets/iconos/boton-izq.png']}" alt="">`;
  $('mas').innerHTML = `<img src="${R.img['assets/iconos/boton-der.png']}" alt="">`;
  $('jugar').innerHTML = `<img src="${R.img['assets/iconos/boton-jugar.png']}" alt=""> ¡A jugar! · Nivel ` + Number(nivelJugador);
  $('mundo-n').textContent = 'Mundo ' + (indice + 1) + ' de ' + NIVELES.length;
  $('elegir').style.display = app.hay() ? 'none' : 'flex';
  intro.classList.add('ver'); final.classList.remove('ver');
  Cruceta.ver(false); salir.classList.remove('ver');
}
function mostrarFinal(gano, estrellas) {
  $('final-titulo').textContent = gano ? '¡Llegaste! · ' + (N.titulo || '') : (estrellas ? '¡Casi!' : '¡Inténtalo otra vez!');
  $('final-estrellas').innerHTML = ('<img src="data:image/webp;base64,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" alt="">').repeat(estrellas) + ('<img src="data:image/webp;base64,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" alt="">').repeat(3 - estrellas);
  $('final-puntos').textContent = S.puntos.toLocaleString('es') + ' puntos';
  $('seguir').textContent = gano ? 'Siguiente mundo' : 'Otra vez';
  $('seguir').onclick = () => { if (gano) nivelJugador++; mostrarIntro(); };
  final.classList.add('ver'); Cruceta.ver(false); salir.classList.remove('ver');
}
$('menos').onclick = () => { nivelJugador = Math.max(1, nivelJugador - 1); mostrarIntro(); };
$('mas').onclick = () => { nivelJugador += 1; mostrarIntro(); };
$('menu').onclick = () => mostrarIntro();
$('jugar').onclick = () => {
  prenderAudio();
  // Suelto en el navegador: pantalla completa y acostado si se puede.
  if (!app.hay() && document.documentElement.requestFullscreen && !document.fullscreenElement) {
    document.documentElement.requestFullscreen().then(() => {
      if (screen.orientation && screen.orientation.lock) return screen.orientation.lock('landscape');
      return null;
    }).catch((e) => console.warn('pantalla completa:', e));
  }
  intro.classList.remove('ver');
  Cruceta.ver(true);
  if (!app.hay()) salir.classList.add('ver'); // dentro de la app sale con la de la app
  empezar();
};
salir.onclick = () => { jugando = false; S.fin = true; mostrarIntro(); };

// Controles (cruceta.js): ← →, A salta (otra vez en el aire: doble salto),
// B corre.
Cruceta.armar({
  izq: (si) => { if (si) S.mover = -1; else if (S.mover === -1) S.mover = 0; },
  der: (si) => { if (si) S.mover = 1; else if (S.mover === 1) S.mover = 0; },
  a: (si) => { prenderAudio(); if (si) saltar(); else soltarSalto(); },
  b: (si) => { S.corre = si; },
  aTexto: 'saltar', bTexto: 'correr',
});

// La ovejita de la presentación, quieta y respirando.
const ci = $('oveja-intro'), gi = ci.getContext('2d');
function dibujarIntro(t) {
  const r = window.devicePixelRatio || 1, cw = ci.clientWidth, chh = ci.clientHeight;
  if (!cw || !chh) return;
  if (ci.width !== Math.round(cw * r)) { ci.width = Math.round(cw * r); ci.height = Math.round(chh * r); }
  gi.setTransform(r, 0, 0, r, 0, 0);
  gi.clearRect(0, 0, cw, chh);
  const alto = Math.min(chh * 0.9, cw * 0.55 * 0.7);
  oveja(gi, cw / 2, chh * 0.95, alto, t, 'idle', true, true);
}

// ---- Ciclo -------------------------------------------------------------------
let antes = performance.now();
// Velocidad real en el teléfono (cuadros por segundo mientras se juega), con
// los datos de la partida: así se ve en qué teléfonos sufre.
const muestras = [];
let cuadros = 0, segundo = 0;
function medida() {
  const v = muestras.slice(2).sort((a, b) => a - b);
  const prom = v.length ? v.reduce((a, b) => a + b, 0) / v.length : 0;
  return {
    fps: Math.round(prom), fps_bajo: Math.round(v.length ? v[Math.floor(v.length * 0.1)] : 0),
    memoria_gb: Math.round(navigator.deviceMemory || 0), nucleos: navigator.hardwareConcurrency || 0,
    resolucion: Math.round(Math.min(2, window.devicePixelRatio || 1) * 10), webgl: 0,
  };
}
function cuadro(ahora) {
  const dt = Math.min(0.033, (ahora - antes) / 1000);
  segundo += (ahora - antes) / 1000; cuadros++;
  antes = ahora;
  if (segundo >= 1) { if (jugando && !S.fin) { muestras.push(cuadros / segundo); if (muestras.length > 600) muestras.shift(); } cuadros = 0; segundo = 0; }
  if (jugando) {
    if (!S.fin) paso(dt); else { S.reloj += dt; S.avisoT = Math.max(0, S.avisoT - dt); }
    dibujarMundo();
  } else if (intro.classList.contains('ver')) {
    ovejaIntro += dt;
    dibujarIntro(ovejaIntro);
  }
  requestAnimationFrame(cuadro);
}
requestAnimationFrame(cuadro);
nivelActual();
if (cargados >= totalImg) avanceCarga();
app.enviar({ tipo: 'listo' });
// Para probar desde afuera (consola o pruebas automáticas).
window.oviPrueba = { S, saltar, soltarSalto, mostrarIntro, nivel: (n) => { nivelJugador = n; }, cosas: () => cosas, tramos: () => tramos };

}
requestAnimationFrame(() => setTimeout(main, 30));
