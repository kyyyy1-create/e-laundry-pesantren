const CACHE_NAME = 'e-laundry-ponpes-v1';
const APP_ASSETS = [
  'offline.html',
  'manifest.webmanifest',
  'assets/pwa-icon-192.png',
  'assets/pwa-icon-512.png'
].map(path => new URL(path, self.registration.scope).href);

self.addEventListener('install', event => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then(cache => cache.addAll(APP_ASSETS))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(
        keys
          .filter(key => key.startsWith('e-laundry-ponpes-') && key !== CACHE_NAME)
          .map(key => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', event => {
  const request = event.request;
  const url = new URL(request.url);
  const scopeUrl = new URL(self.registration.scope);
  const manifestUrl = new URL('manifest.webmanifest', scopeUrl);
  const assetsUrl = new URL('assets/', scopeUrl);

  if (request.method !== 'GET' || url.origin !== scopeUrl.origin) {
    return;
  }

  if (request.mode === 'navigate') {
    event.respondWith(
      fetch(request).catch(async () => {
        const offlinePage = await caches.match(new URL('offline.html', scopeUrl).href);
        return offlinePage || Response.error();
      })
    );
    return;
  }

  if (url.pathname === manifestUrl.pathname || url.pathname.startsWith(assetsUrl.pathname)) {
    event.respondWith(
      caches.match(request).then(cached => cached || fetch(request))
    );
  }
});
