// Juegos web dentro de la web app de Ovi (ver web_app/LEEME.md).
//
// En el teléfono, la app arma una carpeta con los archivos del juego. En el
// navegador no hay carpeta: este ayudante atiende juegos/<id>/<archivo> y
// entrega cada archivo desde su dirección del servidor (la lista se la pasa
// la app: clave -> dirección). A index.html le suma el puente OviApp.
const CACHE = 'ovi-juegos-mapa';
let mapa = null;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

self.addEventListener('message', (e) => {
  if (!e.data || !e.data.mapa) return;
  mapa = Object.assign(mapa || {}, e.data.mapa);
  const listo = caches.open(CACHE)
    .then((c) => c.put('mapa', new Response(JSON.stringify(mapa))))
    .then(() => { if (e.ports[0]) e.ports[0].postMessage('ok'); });
  e.waitUntil(listo);
});

async function elMapa() {
  if (mapa) return mapa;
  const r = await (await caches.open(CACHE)).match('mapa');
  mapa = r ? await r.json() : {};
  return mapa;
}

// Lo que el juego le manda a la app va a la página de afuera.
const PUENTE = '<script>window.OviApp={postMessage:function(m){parent.postMessage({oviApp:m},"*")}};</script>';

const TIPOS = {
  html: 'text/html; charset=utf-8', js: 'text/javascript; charset=utf-8',
  json: 'application/json', css: 'text/css', webp: 'image/webp',
  png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', svg: 'image/svg+xml',
  mp3: 'audio/mpeg', ogg: 'audio/ogg', wav: 'audio/wav',
};

function tipo(url, original) {
  const ruta = new URL(url).pathname;
  const ext = ruta.slice(ruta.lastIndexOf('.') + 1).toLowerCase();
  return TIPOS[ext] || original || 'application/octet-stream';
}

self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url);
  const base = new URL(self.registration.scope).pathname;
  if (!u.pathname.startsWith(base)) return;
  const resto = u.pathname.slice(base.length);
  const corte = resto.indexOf('/');
  if (corte < 0) return;
  e.respondWith(entregar(resto.slice(0, corte), decodeURIComponent(resto.slice(corte + 1))));
});

async function entregar(id, rel) {
  const m = await elMapa();
  const clave = rel.startsWith('app/') ? rel.slice(4) : `assets/juegos_web/${id}/${rel}`;
  const url = m[clave];
  if (!url) return new Response('Falta ' + clave, { status: 404 });
  const r = await fetch(url);
  if (rel === 'index.html') {
    const texto = (await r.text()).replace(/<head[^>]*>/i, (h) => h + PUENTE);
    return new Response(texto, { headers: { 'content-type': TIPOS.html } });
  }
  return new Response(r.body, {
    status: r.status,
    headers: { 'content-type': tipo(url, r.headers.get('content-type')) },
  });
}
