// Lightweight PWA service worker for Fidecard Pagos.
// Enables home-screen installation while always passing payment requests directly to the network.
self.addEventListener("install", () => {
  self.skipWaiting()
})

self.addEventListener("activate", (event) => {
  event.waitUntil(self.clients.claim())
})
