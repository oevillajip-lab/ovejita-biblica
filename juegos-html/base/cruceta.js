// =====================================================================
// Cruceta Ovi: controles cartoon y medio transparentes para los juegos HTML
// (no tapan el juego): ← y → a la izquierda, B y A a la derecha. Cada botón
// se maneja por su lado (moverse y saltar a la vez). Cada juego dice qué
// hace cada botón:
//   Cruceta.armar({ izq, der, arriba, abajo, a, b, aTexto, bTexto }) // fn(apretado)
// Con ▲ ▼ las cuatro flechas van en rombo, abajo al centro.
//   Cruceta.ver(true/false)
// Con separados: true, ◀ queda en la esquina de abajo a la izquierda y ▶ en la
// de abajo a la derecha, un poco más grandes: cada pulgar tiene su botón.
// Un botón sin función no se muestra.
// Teclado: flechas ← →, X o espacio = A, Z = B.
// =====================================================================
const Cruceta = (() => {
  const css = `
#cruceta { position: fixed; inset: 0; pointer-events: none; display: none; z-index: 20;
  -webkit-user-select: none; user-select: none; touch-action: none; }
#cruceta.ver { display: block; }
#cruceta .bot { pointer-events: auto; position: absolute; touch-action: none; --b: min(78px, 18vmin); width: var(--b); height: var(--b); border-radius: 50%;
  border: 4px solid rgba(46,42,40,0.85); display: flex; align-items: center; justify-content: center; opacity: 0.6;
  font: 900 calc(var(--b) * 0.46) 'Fredoka', system-ui, sans-serif; color: #fff;
  text-shadow: 0 3px 0 rgba(0,0,0,0.3); box-shadow: 0 6px 0 #2E2A28, inset 0 -7px 0 rgba(0,0,0,0.22);
  transition: transform 0.05s; }
#cruceta .bot::before { content: ''; position: absolute; left: 20%; top: 12%; width: 34%; height: 22%;
  border-radius: 50%; background: rgba(255,255,255,0.55); transform: rotate(-20deg); }
#cruceta .bot.apretado { opacity: 0.9; transform: translateY(5px); box-shadow: 0 1px 0 #2E2A28, inset 0 -3px 0 rgba(0,0,0,0.22); }
#cruceta .bot span { position: absolute; bottom: calc(var(--b) * -0.42); font-size: calc(var(--b) * 0.2);
  color: #fff; text-shadow: 0 2px 0 #2E2A28, 0 0 4px #2E2A28; white-space: nowrap; }
#cruceta .bot-izq, #cruceta .bot-der { background: #4F6D8F; font-size: calc(var(--b) * 0.5);
  bottom: calc(max(12px, env(safe-area-inset-bottom)) + var(--b) * 0.2); }
#cruceta .bot-izq { left: max(16px, env(safe-area-inset-left)); }
#cruceta .bot-der { left: calc(max(16px, env(safe-area-inset-left)) + var(--b) * 1.25); }
/* Con ▲ ▼ (juegos de cuatro direcciones): las cuatro flechas en rombo, abajo al centro. */
#cruceta .bot-arriba, #cruceta .bot-abajo { background: #4F6D8F; font-size: calc(var(--b) * 0.5); }
#cruceta.rombo .bot-izq, #cruceta.rombo .bot-der, #cruceta.rombo .bot-arriba, #cruceta.rombo .bot-abajo {
  left: 50%; bottom: calc(max(12px, env(safe-area-inset-bottom)) + var(--b) * 0.95); }
#cruceta.rombo .bot-izq { margin-left: calc(var(--b) * -1.62); }
#cruceta.rombo .bot-der { margin-left: calc(var(--b) * 0.62); }
#cruceta.rombo .bot-arriba { margin-left: calc(var(--b) * -0.5); bottom: calc(max(12px, env(safe-area-inset-bottom)) + var(--b) * 1.95); }
#cruceta.rombo .bot-abajo { margin-left: calc(var(--b) * -0.5); bottom: max(12px, env(safe-area-inset-bottom)); }
#cruceta .bot-a { background: #E53935; right: max(16px, env(safe-area-inset-right));
  bottom: calc(max(12px, env(safe-area-inset-bottom)) + var(--b) * 1.0); }
#cruceta .bot-b { background: #FFB300; right: calc(max(16px, env(safe-area-inset-right)) + var(--b) * 1.2);
  bottom: calc(max(12px, env(safe-area-inset-bottom)) + var(--b) * 0.45); }
/* Separados: ◀ a la izquierda y ▶ a la derecha (un pulgar para cada uno). */
#cruceta.separados .bot-izq, #cruceta.separados .bot-der { --b: min(92px, 21vmin); }
#cruceta.separados .bot-der { left: auto; right: max(16px, env(safe-area-inset-right)); }
#cruceta .oculto { display: none; }
/* Con el dibujo del juego (iconos/boton-*.png) el botón es solo la imagen. */
#cruceta .bot.dib { background-color: transparent; background-size: 100% 100%; background-repeat: no-repeat; border: 0; box-shadow: none;
  font-size: 0; opacity: 0.78; filter: drop-shadow(0 5px 0 rgba(46,42,40,0.55)); }
#cruceta .bot.dib::before { display: none; }
#cruceta .bot.dib.apretado { opacity: 0.95; filter: brightness(0.85) drop-shadow(0 1px 0 rgba(46,42,40,0.55)); }
`;

  const BOTONES = ['izq', 'der', 'arriba', 'abajo', 'b', 'a'];
  const ROTULO = { izq: '◀', der: '▶', arriba: '▲', abajo: '▼', b: 'B', a: 'A' };
  const fn = {};
  let raiz = null;
  const llamar = (k, si) => { if (fn[k]) fn[k](si); };

  function crear() {
    const est = document.createElement('style');
    est.textContent = css;
    document.head.appendChild(est);
    raiz = document.createElement('div');
    raiz.id = 'cruceta';
    // Los dibujos del juego vienen en #recursos (R.img): el mismo botón en todos los juegos.
    let img = {};
    try { img = JSON.parse(document.getElementById('recursos').textContent).img || {}; } catch (err) { console.warn('cruceta sin dibujos:', err.message); }
    const dibujo = (k) => img['assets/iconos/boton-' + k + '.png'];
    raiz.innerHTML = BOTONES.map((k) => {
      const d = dibujo(k);
      return `<div class="bot bot-${k}${d ? ' dib' : ''}"${d ? ` style="background-image:url('${d}')"` : ''}>${ROTULO[k]}<span></span></div>`;
    }).join('');
    document.body.appendChild(raiz);
    for (const k of BOTONES) armarBoton(raiz.querySelector('.bot-' + k), k);
    armarTeclado();
  }

  function armarBoton(el, k) {
    el.addEventListener('pointerdown', (e) => {
      e.preventDefault(); el.classList.add('apretado'); llamar(k, true);
      // Que el dedo siga «apretando» aunque se corra un poco del botón.
      try { el.setPointerCapture(e.pointerId); } catch (err) { console.warn('captura del dedo:', err.message); }
    });
    const fin = (e) => {
      e.preventDefault();
      if (!el.classList.contains('apretado')) return;
      el.classList.remove('apretado'); llamar(k, false);
    };
    el.addEventListener('pointerup', fin);
    el.addEventListener('pointercancel', fin);
  }

  function armarTeclado() {
    const teclas = { ArrowLeft: 'izq', ArrowRight: 'der', ArrowUp: 'arriba', ArrowDown: 'abajo', x: 'a', X: 'a', ' ': 'a', z: 'b', Z: 'b' };
    addEventListener('keydown', (e) => { const k = teclas[e.key]; if (!k || e.repeat) return; e.preventDefault(); llamar(k, true); });
    addEventListener('keyup', (e) => { const k = teclas[e.key]; if (k) llamar(k, false); });
  }

  function armar(o) {
    if (!raiz) crear();
    for (const k of BOTONES) {
      fn[k] = typeof o[k] === 'function' ? o[k] : null;
      raiz.querySelector('.bot-' + k).classList.toggle('oculto', !fn[k]);
    }
    for (const k of ['a', 'b']) raiz.querySelector('.bot-' + k + ' span').textContent = o[k + 'Texto'] || '';
    raiz.classList.toggle('rombo', !!(fn.arriba || fn.abajo));
    raiz.classList.toggle('separados', !!o.separados);
  }
  function ver(si) {
    if (!raiz) crear();
    raiz.classList.toggle('ver', !!si);
    if (!si) {
      for (const k of BOTONES) {
        const el = raiz.querySelector('.bot-' + k);
        if (el.classList.contains('apretado')) { el.classList.remove('apretado'); llamar(k, false); }
      }
    }
  }
  return { armar, ver };
})();
