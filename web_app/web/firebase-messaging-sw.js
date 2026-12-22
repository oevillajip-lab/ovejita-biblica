// Avisos de Ovi con el juego cerrado (web app; ver web_app/LEEME.md).
// Firebase muestra la notificación que manda el servidor; al tocarla se abre
// (o se trae al frente) el juego.
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const url = new URL('index.html', self.registration.scope).href;
  e.waitUntil((async () => {
    const abiertas = await clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const c of abiertas) {
      if (c.url.startsWith(self.registration.scope) && 'focus' in c) return c.focus();
    }
    return clients.openWindow(url);
  })());
});

importScripts('https://www.gstatic.com/firebasejs/13.3.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/13.3.0/firebase-messaging-compat.js');

// Configuración pública de la app web de Firebase (no es secreta: está
// hecha para ir en la página).
firebase.initializeApp({
  apiKey: 'AIzaSyD5nrYpzNZBz4K-Cb7dItiCicvlQk0_VdU',
  authDomain: 'ovi-notificaciones-f34ba.firebaseapp.com',
  projectId: 'ovi-notificaciones-f34ba',
  storageBucket: 'ovi-notificaciones-f34ba.firebasestorage.app',
  messagingSenderId: '361341157021',
  appId: '1:361341157021:web:23fa3c2db2703124a91e74',
});
firebase.messaging();
