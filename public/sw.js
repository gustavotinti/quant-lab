// QuantLab service worker — network-first with cache fallback (offline shell).
// Bump CACHE on every change to this file: activate() purges older caches.
const CACHE = 'quantlab-v31';
const SHELL = ['/', '/styles.css', '/app.js', '/manifest.json'];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL)));
  self.skipWaiting();
});

self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((keys) =>
    Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)))));
  self.clients.claim();
});

self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;
  // Never intercept the Flutter web build (it manages its own assets) or
  // large downloads such as the APK zip — straight to the network, no copy.
  if (url.pathname === '/app' || url.pathname.startsWith('/app/')) return;
  if (url.pathname.endsWith('.zip')) return;
  if (req.headers.has('range')) return; // 206 partial responses are not cacheable

  // Runtime config (may carry deploy-injected values): always ask the network
  // first, bypassing the HTTP cache; the cached copy is only an offline fallback.
  const net = url.pathname === '/config.js'
    ? fetch(req, { cache: 'no-store' })
    : fetch(req);

  e.respondWith(
    net
      .then((res) => {
        // Only keep complete, same-origin successes (no 404/500, no opaque).
        if (res.ok && res.type === 'basic') {
          const copy = res.clone();
          e.waitUntil(
            caches.open(CACHE).then((c) => c.put(req, copy)).catch(() => {}));
        }
        return res;
      })
      .catch(() => caches.match(req).then((hit) => hit || Response.error())),
  );
});
