// Aviso propio para instalar Ovi en la pantalla de inicio (ver web_app/LEEME.md).
// Android/computadora: frena el aviso genérico del navegador y muestra el de
// Ovi con su botón. iPhone/iPad: Apple no deja instalar con un botón, así
// que guía los pasos (Compartir → Agregar a inicio). Abierta desde el acceso
// directo no aparece nunca; con «Ahora no» vuelve recién en unos días.
// Después ofrece «Activa los avisos»: el navegador (sobre todo el iPhone)
// solo deja pedir el permiso con un toque; al darlo avisa al juego con el
// evento «ovi-avisos» (push_service de la web).
(() => {
  const DIAS_SIN_AVISO = 3;
  const ESPERA_MS = 4000;
  const CLAVE_HASTA = 'ovi_instalar_hasta';

  const instalada = () =>
    window.matchMedia('(display-mode: standalone)').matches ||
    window.navigator.standalone === true;
  const CLAVE_AVISOS = 'ovi_avisos_hasta';

  const guardado = (clave) => {
    try { return Number(localStorage.getItem(clave) || 0); } catch (e) { return 0; }
  };
  const posponerClave = (clave) => {
    try { localStorage.setItem(clave, String(Date.now() + DIAS_SIN_AVISO * 864e5)); } catch (e) { /* navegador sin guardado: vuelve a ofrecer la próxima vez */ }
  };
  const posponer = () => posponerClave(CLAVE_HASTA);
  const ofrecerInstalar = !instalada() && guardado(CLAVE_HASTA) <= Date.now();

  const ua = navigator.userAgent;
  const esApple = /iphone|ipad|ipod/i.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
  const esIpad = /ipad/i.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);

  const LOGO = 'assets/assets/branding/logo.png';
  const ICONO_COMPARTIR = '<svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="#2E7CF6" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3v12"/><path d="M7.5 7.5 12 3l4.5 4.5"/><path d="M6 11H5a1 1 0 0 0-1 1v8a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-8a1 1 0 0 0-1-1h-1"/></svg>';
  const ICONO_AGREGAR = '<svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="#2E2A28" stroke-width="2" stroke-linecap="round"><rect x="3.5" y="3.5" width="17" height="17" rx="4"/><path d="M12 8v8M8 12h8"/></svg>';

  function tarjeta(html, alTocarFuera = posponer) {
    const fondo = document.createElement('div');
    fondo.className = 'ovi-instalar';
    fondo.innerHTML = '<div class="ovi-instalar-tarjeta">' + html + '</div>';
    document.body.appendChild(fondo);
    requestAnimationFrame(() => fondo.classList.add('visible'));
    const cerrar = () => {
      fondo.classList.remove('visible');
      setTimeout(() => fondo.remove(), 300);
    };
    fondo.addEventListener('click', (e) => { if (e.target === fondo) { alTocarFuera(); cerrar(); } });
    return { fondo, cerrar };
  }

  function listo() {
    const t = tarjeta(
      '<img class="ovi-instalar-logo" src="' + LOGO + '" alt="Ovi">' +
      '<h2>¡Listo!</h2>' +
      '<p>Ahora puedes entrar a Ovi directo desde tu pantalla de inicio.</p>' +
      '<button class="ovi-boton si">¡Genial!</button>',
      () => {}
    );
    t.fondo.querySelector('.si').onclick = t.cerrar;
  }

  // ---- Android y computadora: botón propio que abre el de instalar ----
  let pedido = null;
  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    pedido = e;
    if (ofrecerInstalar) setTimeout(ofrecer, ESPERA_MS);
  });
  window.addEventListener('appinstalled', () => {
    pedido = null;
    document.querySelectorAll('.ovi-instalar').forEach((n) => n.remove());
    listo();
  });

  function ofrecer() {
    if (!pedido || document.querySelector('.ovi-instalar')) return;
    const t = tarjeta(
      '<img class="ovi-instalar-logo" src="' + LOGO + '" alt="Ovi">' +
      '<h2>Instala Ovi</h2>' +
      '<p>Tenla en tu pantalla de inicio y entra con un toque, como una app.</p>' +
      '<button class="ovi-boton si">Instalar</button>' +
      '<button class="ovi-boton no">Ahora no</button>'
    );
    t.fondo.querySelector('.si').onclick = async () => {
      const p = pedido;
      t.cerrar();
      if (!p) return;
      p.prompt();
      const r = await p.userChoice;
      pedido = null;
      if (r.outcome !== 'accepted') posponer();
    };
    t.fondo.querySelector('.no').onclick = () => { posponer(); t.cerrar(); };
  }

  // ---- iPhone y iPad: guía paso a paso ----
  function guiaApple() {
    if (document.querySelector('.ovi-instalar')) return;
    const donde = esIpad ? 'arriba, a la derecha' : 'abajo, en la barra de Safari';
    const t = tarjeta(
      '<img class="ovi-instalar-logo" src="' + LOGO + '" alt="Ovi">' +
      '<h2>Instala Ovi en tu iPhone</h2>' +
      '<ol class="ovi-pasos">' +
        '<li><span class="ovi-num">1</span><span>Toca <b>Compartir</b> ' + ICONO_COMPARTIR + ' <small>(' + donde + ')</small></span></li>' +
        '<li><span class="ovi-num">2</span><span>Elige <b>Agregar a inicio</b> ' + ICONO_AGREGAR + '</span></li>' +
        '<li><span class="ovi-num">3</span><span>Toca <b>Agregar</b> y entra desde el ícono de Ovi</span></li>' +
      '</ol>' +
      '<button class="ovi-boton si">Entendido</button>' +
      '<button class="ovi-boton no">Ahora no</button>' +
      (esIpad ? '' : '<div class="ovi-flecha">⬇</div>')
    );
    t.fondo.classList.add(esIpad ? 'arriba' : 'abajo');
    t.fondo.querySelector('.si').onclick = () => { posponer(); t.cerrar(); };
    t.fondo.querySelector('.no').onclick = () => { posponer(); t.cerrar(); };
  }

  if (esApple && ofrecerInstalar) setTimeout(guiaApple, ESPERA_MS);

  // ---- Avisos (notificaciones) ----
  // En iPhone solo existen con Ovi instalada en la pantalla de inicio.
  const puedeAvisos = 'Notification' in window && 'serviceWorker' in navigator &&
    (!esApple || instalada());
  function ofrecerAvisos() {
    if (!puedeAvisos || Notification.permission !== 'default') return;
    if (guardado(CLAVE_AVISOS) > Date.now()) return;
    if (document.querySelector('.ovi-instalar')) {
      setTimeout(ofrecerAvisos, 20000);
      return;
    }
    const t = tarjeta(
      '<img class="ovi-instalar-logo" src="' + LOGO + '" alt="Ovi">' +
      '<h2>Activa los avisos</h2>' +
      '<p>Así te enteras cuando te desafían, te toca jugar o te piden amistad.</p>' +
      '<button class="ovi-boton si">Activar avisos</button>' +
      '<button class="ovi-boton no">Ahora no</button>',
      () => posponerClave(CLAVE_AVISOS)
    );
    t.fondo.querySelector('.si').onclick = async () => {
      t.cerrar();
      const r = await Notification.requestPermission();
      if (r === 'granted') window.dispatchEvent(new Event('ovi-avisos'));
      else posponerClave(CLAVE_AVISOS);
    };
    t.fondo.querySelector('.no').onclick = () => { posponerClave(CLAVE_AVISOS); t.cerrar(); };
  }
  if (puedeAvisos) setTimeout(ofrecerAvisos, ESPERA_MS * 2);
})();
