/* Service worker: menyimpan aplikasi di perangkat agar bisa dibuka tanpa internet.
   Naikkan VERSI setiap kali file HTML diperbarui supaya perangkat guru mengambil versi terbaru. */
const VERSI = "raport-v10";
const BERKAS = ["./Raport%20Digital.html", "./manifest.webmanifest", "./logo-ptq.png", "./icon-192.png", "./icon-512.png", "./icon-admin-192.png", "./favicon.png", "./favicon-admin.png"];

self.addEventListener("install", e => {
  e.waitUntil(caches.open(VERSI).then(c => c.addAll(BERKAS)).then(() => self.skipWaiting()));
});
self.addEventListener("activate", e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== VERSI).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
/* Jaringan dulu, salinan tersimpan bila offline. Data Supabase tidak pernah di-cache. */
self.addEventListener("fetch", e => {
  if (e.request.method !== "GET") return;
  if (new URL(e.request.url).origin !== self.location.origin) return;
  e.respondWith(
    fetch(e.request).then(r => { const copy = r.clone(); caches.open(VERSI).then(c => c.put(e.request, copy)); return r; })
      .catch(() => caches.match(e.request, { ignoreSearch: true }))
  );
});
