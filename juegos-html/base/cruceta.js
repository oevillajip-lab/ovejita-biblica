// =====================================================================
// Cruceta Ovi: control estilo NES con dibujo cartoon, para los juegos HTML.
// Cruz (arriba, abajo, izquierda, derecha) a la izquierda y botones B y A
// a la derecha. La cruz lee hacia dónde apunta el dedo: se puede deslizar
// de una dirección a otra sin levantarlo. Cada botón se maneja por su lado
// (correr y saltar a la vez). Se arma una vez y cada juego dice qué hace
// cada botón:
//   Cruceta.armar({ izq, der, arriba, abajo, a, b }) // fn(apretado)
//   Cruceta.ver(true/false)
// Un botón sin función no se muestra (la cruz se ve siempre entera).
// Teclado: flechas, X o espacio = A, Z = B.
// =====================================================================
const Cruceta = (() => {
  const css = `
#cruceta { position: fixed; inset: 0; pointer-events: none; display: none; z-index: 20;
  -webkit-user-select: none; user-select: none; touch-action: none; }
#cruceta.ver { display: block; }
#cruceta .cruz, #cruceta .bot { pointer-events: auto; position: absolute; touch-action: none; }
#cruceta .cruz { --t: min(150px, 34vmin); width: var(--t); height: var(--t);
  left: max(14px, env(safe-area-inset-left)); bottom: max(12px, env(safe-area-inset-bottom)); }
#cruceta .brazo { position: absolute; background: #3A3F4A; border: 4px solid #2E2A28;
  box-shadow: inset 0 4px 0 rgba(255,255,255,0.18), inset 0 -5px 0 rgba(0,0,0,0.28); }
#cruceta .vert { left: 33%; width: 34%; top: 0; height: 100%; border-radius: 16px; }
#cruceta .hori { top: 33%; height: 34%; left: 0; width: 100%; border-radius: 16px; }
#cruceta .tapa { position: absolute; left: 35%; top: 35%; width: 30%; height: 30%; background: #3A3F4A; }
#cruceta .tapa::after { content: ''; position: absolute; inset: 26%; border-radius: 50%;
  background: #2B2F37; box-shadow: inset 0 3px 3px rgba(0,0,0,0.45); }
#cruceta .flecha { position: absolute; width: 0; height: 0; border: calc(var(--t) * 0.06) solid transparent; opacity: 0.85; }
#cruceta .f-arriba { left: 50%; top: 7%; transform: translateX(-50%); border-bottom-color: #DDE3EE; border-top-width: 0; }
#cruceta .f-abajo { left: 50%; bottom: 7%; transform: translateX(-50%); border-top-color: #DDE3EE; border-bottom-width: 0; }
#cruceta .f-izq { top: 50%; left: 7%; transform: translateY(-50%); border-right-color: #DDE3EE; border-left-width: 0; }
#cruceta .f-der { top: 50%; right: 7%; transform: translateY(-50%); border-left-color: #DDE3EE; border-right-width: 0; }
#cruceta .flecha.on { border-bottom-color: #FFD54F; }
#cruceta .f-abajo.on { border-top-color: #FFD54F; }
#cruceta .f-izq.on { border-right-color: #FFD54F; border-bottom-color: transparent; }
#cruceta .f-der.on { border-left-color: #FFD54F; border-bottom-color: transparent; }
#cruceta .cruz.d-arriba { transform: perspective(300px) rotateX(9deg); }
#cruceta .cruz.d-abajo { transform: perspective(300px) rotateX(-9deg); }
#cruceta .cruz.d-izq { transform: perspective(300px) rotateY(-9deg); }
#cruceta .cruz.d-der { transform: perspective(300px) rotateY(9deg); }
#cruceta .bot { --b: min(78px, 18vmin); width: var(--b); height: var(--b); border-radius: 50%;
  border: 4px solid #2E2A28; display: flex; align-items: center; justify-content: center;
  font: 900 calc(var(--b) * 0.46) 'Fredoka', system-ui, sans-serif; color: #fff;
  text-shadow: 0 3px 0 rgba(0,0,0,0.3); box-shadow: 0 6px 0 #2E2A28, inset 0 -7px 0 rgba(0,0,0,0.22);
  transition: transform 0.05s; }
#cruceta .bot::before { content: ''; position: absolute; left: 20%; top: 12%; width: 34%; height: 22%;
  border-radius: 50%; background: rgba(255,255,255,0.55); transform: rotate(-20deg); }
#cruceta .bot.apretado { transform: translateY(5px); box-shadow: 0 1px 0 #2E2A28, inset 0 -3px 0 rgba(0,0,0,0.22); }
#cruceta .bot span { position: absolute; bottom: calc(var(--b) * -0.42); font-size: calc(var(--b) * 0.2);
  color: #fff; text-shadow: 0 2px 0 #2E2A28, 0 0 4px #2E2A28; white-space: nowrap; }
#cruceta .bot-a { background: #E53935; right: max(16px, env(safe-area-inset-right));
  bottom: calc(max(12px, env(safe-area-inset-bottom)) + var(--b) * 1.0); }
#cruceta .bot-b { background: #FFB300; right: calc(max(16px, env(safe-area-inset-right)) + var(--b) * 1.2);
  bottom: calc(max(12px, env(safe-area-inset-bottom)) + var(--b) * 0.45); }
#cruceta .oculto { display: none; }
`;
  const fn = {};
  let raiz = null, cruz = null, dir = null;
  const llamar = (k, si) => { if (fn[k]) fn[k](si); };

  function crear() {
    const est = document.createElement('style');
    est.textContent = css;
    document.head.appendChild(est);
    raiz = document.createElement('div');
    raiz.id = 'cruceta';
    raiz.innerHTML = `
      <div class="cruz"><div class="brazo vert"></div><div class="brazo hori"></div><div class="tapa"></div>
        <div class="flecha f-arriba"></div><div class="flecha f-abajo"></div>
        <div class="flecha f-izq"></div><div class="flecha f-der"></div></div>
      <div class="bot bot-b">B<span></span></div>
      <div class="bot bot-a">A<span></span></div>`;
    document.body.appendChild(raiz);
    cruz = raiz.querySelector('.cruz');
    armarCruz();
    armarBoton(raiz.querySelector('.bot-a'), 'a');
    armarBoton(raiz.querySelector('.bot-b'), 'b');
    armarTeclado();
  }

  function cambiar(nueva) {
    if (nueva === dir) return;
    if (dir) llamar(dir, false);
    if (cruz) {
      cruz.classList.remove('d-' + dir);
      const f = dir && cruz.querySelector('.f-' + dir);
      if (f) f.classList.remove('on');
    }
    dir = nueva;
    if (dir) {
      cruz.classList.add('d-' + dir);
      cruz.querySelector('.f-' + dir).classList.add('on');
      llamar(dir, true);
    }
  }

  function armarCruz() {
    let dedo = null;
    const leer = (e) => {
      const r = cruz.getBoundingClientRect();
      const dx = e.clientX - (r.left + r.width / 2), dy = e.clientY - (r.top + r.height / 2);
      if (Math.hypot(dx, dy) < r.width * 0.12) return null; // el centro no apunta a nada
      if (Math.abs(dx) > Math.abs(dy)) return dx < 0 ? 'izq' : 'der';
      return dy < 0 ? 'arriba' : 'abajo';
    };
    cruz.addEventListener('pointerdown', (e) => {
      e.preventDefault(); dedo = e.pointerId; cambiar(leer(e));
      try { cruz.setPointerCapture(e.pointerId); } catch (err) { console.warn('captura del dedo:', err.message); }
    });
    cruz.addEventListener('pointermove', (e) => { if (e.pointerId === dedo) cambiar(leer(e)); });
    const fin = (e) => { if (e.pointerId !== dedo) return; e.preventDefault(); dedo = null; cambiar(null); };
    cruz.addEventListener('pointerup', fin);
    cruz.addEventListener('pointercancel', fin);
  }

  function armarBoton(el, k) {
    el.addEventListener('pointerdown', (e) => {
      e.preventDefault(); el.classList.add('apretado'); llamar(k, true);
      try { el.setPointerCapture(e.pointerId); } catch (err) { console.warn('captura del dedo:', err.message); }
    });
    const fin = (e) => { e.preventDefault(); if (!el.classList.contains('apretado')) return; el.classList.remove('apretado'); llamar(k, false); };
    el.addEventListener('pointerup', fin);
    el.addEventListener('pointercancel', fin);
  }

  function armarTeclado() {
    const teclas = { ArrowLeft: 'izq', ArrowRight: 'der', ArrowUp: 'arriba', ArrowDown: 'abajo', x: 'a', X: 'a', ' ': 'a', z: 'b', Z: 'b' };
    addEventListener('keydown', (e) => { const k = teclas[e.key]; if (!k || e.repeat) return; e.preventDefault(); llamar(k, true); });
    addEventListener('keyup', (e) => { const k = teclas[e.key]; if (k) llamar(k, false); });
  }

  // o: { izq, der, arriba, abajo, a, b } (fn(apretado)); aTexto/bTexto: rótulo chico debajo.
  function armar(o) {
    if (!raiz) crear();
    for (const k of ['izq', 'der', 'arriba', 'abajo', 'a', 'b']) fn[k] = o[k] || null;
    for (const k of ['a', 'b']) {
      const el = raiz.querySelector('.bot-' + k);
      el.classList.toggle('oculto', !fn[k]);
      el.querySelector('span').textContent = o[k + 'Texto'] || '';
    }
  }
  function ver(si) {
    if (!raiz) crear();
    raiz.classList.toggle('ver', !!si);
    if (!si) {
      cambiar(null);
      for (const el of raiz.querySelectorAll('.bot.apretado')) { el.classList.remove('apretado'); }
      for (const k of ['a', 'b']) llamar(k, false);
    }
  }
  return { armar, ver };
})();
