// Firebase Cloud Messaging service worker for KICK OFF AND WINS.
// Keep this file at the web root so Chrome can receive background messages.
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyDy75ggyAbrsCjXGlqahRjxqfA8TUwhDJs',
  authDomain: 'kickoff-wins.firebaseapp.com',
  projectId: 'kickoff-wins',
  storageBucket: 'kickoff-wins.firebasestorage.app',
  messagingSenderId: '269534824496',
  appId: '1:269534824496:web:ff1fc62402282b02f885f5',
  measurementId: 'G-MRBDC8P3YB'
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const notification = payload.notification || payload.data || {};
  const title = notification.title || 'KICK OFF AND WINS';
  const options = {
    body: notification.body || 'Una taarifa mpya kwenye KICK OFF AND WINS.',
    icon: new URL('icons/Icon-192.png', self.registration.scope).href,
    badge: new URL('icons/Icon-192.png', self.registration.scope).href,
    // Android/Chrome may vibrate for background notifications. The Web
    // Notifications API does not expose custom notification sounds.
    vibrate: [180, 80, 180, 80, 260],
    renotify: true,
    tag: payload.messageId || 'kickoff-' + Date.now(),
    data: payload.data || {}
  };
  self.registration.showNotification(title, options);
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const target = event.notification.data && event.notification.data.url
    ? event.notification.data.url
    : './';
  event.waitUntil((async () => {
    const windows = await clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const client of windows) {
      if ('focus' in client) {
        await client.focus();
        if ('navigate' in client) await client.navigate(target);
        return;
      }
    }
    if (clients.openWindow) await clients.openWindow(target);
  })());
});
