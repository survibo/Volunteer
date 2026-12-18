/// <reference types="vite/client" />
/// <reference lib="webworker" />

import { cleanupOutdatedCaches, precacheAndRoute } from 'workbox-precaching'
import { registerRoute } from 'workbox-routing'
import { StaleWhileRevalidate } from 'workbox-strategies'
import { ExpirationPlugin } from 'workbox-expiration'

precacheAndRoute(self.__WB_MANIFEST)
cleanupOutdatedCaches()

registerRoute(
  ({ url }) =>
    url.hostname.includes('supabase.co') &&
    url.pathname.includes('/storage/v1/object/public/'),
  new StaleWhileRevalidate({
    cacheName: 'cache-v1-storage',
    plugins: [
      new ExpirationPlugin({
        maxEntries: 200,
        maxAgeSeconds: 7 * 24 * 60 * 60,
      }),
    ],
  }),
)

self.addEventListener('activate', (event) => {
  const current = ['cache-v1-storage']
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((k) => k.startsWith('cache-v') && !current.includes(k))
          .map((k) => caches.delete(k)),
      ),
    ),
  )
})

self.addEventListener('push', (event) => {
  if (!event.data) return

  let data
  try {
    data = event.data.json()
  } catch {
    data = { title: event.data.text() }
  }

  const options = {
    tag: data.notification_id ?? undefined,
    body: data.body ?? '',
    icon: '/pwa-192x192.png',
    badge: '/pwa-192x192.png',
    data: {
      url: data.url ?? '/',
      notificationId: data.notification_id,
    },
    requireInteraction: true,
    vibrate: [200, 100, 200],
  }

  event.waitUntil(
    self.registration.showNotification(data.title ?? '새 알림', options),
  )
})

self.addEventListener('notificationclick', (event) => {
  event.notification.close()

  const urlToOpen = new URL(event.notification.data?.url ?? '/', self.location.origin).href

  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((windowClients) => {
      // 이미 열려 있는 앱 창이 있으면 새 창을 띄우지 않고 그 창을 해당 화면으로 옮긴다.
      const client =
        windowClients.find((c) => c.url === urlToOpen) ?? windowClients[0]
      if (!client) return self.clients.openWindow(urlToOpen)
      if (client.url === urlToOpen) return client.focus()
      return client
        .navigate(urlToOpen)
        .then((navigated) => (navigated ?? client).focus())
        .catch(() => self.clients.openWindow(urlToOpen))
    }),
  )
})
