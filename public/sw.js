self.addEventListener('install', event => { event.waitUntil(self.skipWaiting()); });
self.addEventListener('activate', event => { event.waitUntil(self.clients.claim()); });
self.addEventListener('push', event => {
  let data = {};
  try { data = event.data ? event.data.json() : {}; } catch (_) {}
  const title = data.title || 'رسالة جديدة على MEDO';
  const isCall = data.type === 'incoming_call';
  const options = {
    body: data.body || 'لديك رسالة جديدة',
    icon: '/icon.svg',
    badge: '/icon.svg',
    data: { url: data.url || '/', type: data.type || 'message' },
    tag: data.tag || (isCall ? 'medo-incoming-call' : 'medo-message'),
    renotify: true,
    ...(isCall ? { vibrate: [300, 120, 300, 120, 500], requireInteraction: true, actions: [{ action: 'answer', title: 'فتح والرد' }] } : {})
  };
  event.waitUntil(self.registration.showNotification(title, options));
});
self.addEventListener('notificationclick', event => {
  event.notification.close();
  const target = new URL(event.notification.data?.url || '/', self.location.origin).href;
  event.waitUntil((async () => {
    const windows = await clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const client of windows) {
      if ('focus' in client) { await client.focus(); if ('navigate' in client) await client.navigate(target); return; }
    }
    if (clients.openWindow) await clients.openWindow(target);
  })());
});