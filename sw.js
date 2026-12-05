/* MuslimLifestyle service worker — safer offline + cache policy */
'use strict';

const CACHE_VERSION = 'ml-v4';
const PRECACHE = [
  './',
  './index.html',
  './manifest.webmanifest',
  './icon-192.png',
  './icon-512.png',
  './privacy.html',
  './assets/img/embedded-144b46520734.png',
  './assets/img/embedded-161db8933827.jpg',
  './assets/img/embedded-17042bbb8e80.png',
  './assets/img/embedded-179f47bf6b0a.webp',
  './assets/img/embedded-17d20e3be4d8.png',
  './assets/img/embedded-1ae66d42d44d.webp',
  './assets/img/embedded-218973b6498d.jpg',
  './assets/img/embedded-2425558a9bcd.png',
  './assets/img/embedded-2d49af18ad39.png',
  './assets/img/embedded-3ff90a4dec2f.png',
  './assets/img/embedded-469f983e2eb1.png',
  './assets/img/embedded-4dc45c00059e.png',
  './assets/img/embedded-51eaf097960f.webp',
  './assets/img/embedded-51f174d1a383.png',
  './assets/img/embedded-552fc10d4452.png',
  './assets/img/embedded-569915a640c6.png',
  './assets/img/embedded-5856617f3f9d.png',
  './assets/img/embedded-5d9884982325.png',
  './assets/img/embedded-65f3bb88a16f.png',
  './assets/img/embedded-67854d7fd06f.webp',
  './assets/img/embedded-6e56c874b783.webp',
  './assets/img/embedded-6fb735979f48.webp',
  './assets/img/embedded-85318ec21247.png',
  './assets/img/embedded-872d68688295.png',
  './assets/img/embedded-a0c6a4bf15ad.png',
  './assets/img/embedded-a583dffd2f96.webp',
  './assets/img/embedded-ac4b3e7106ce.webp',
  './assets/img/embedded-b85ba29d559c.png',
  './assets/img/embedded-c07a76040483.webp',
  './assets/img/embedded-d7fe5c6e48f9.png',
  './assets/img/embedded-dbafc64bdd00.webp',
  './assets/img/embedded-e11b65e6d30d.webp',
  './assets/img/embedded-e45b83840529.webp',
  './assets/img/embedded-f250340b414a.png',
  './assets/js/block-01.js',
  './assets/js/block-02.js',
  './assets/js/block-03.js',
  './assets/js/block-04.js',
  './assets/js/block-05.js',
  './assets/js/block-06.js',
  './assets/js/block-07.js'
];

self.addEventListener('install', event => {
  event.waitUntil(
    caches.open(CACHE_VERSION)
      .then(cache => cache.addAll(PRECACHE))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(
        keys.filter(key => key.startsWith('ml-') && key !== CACHE_VERSION)
          .map(key => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

function isStaticAsset(request, url) {
  if (request.destination === 'image' || request.destination === 'font' ||
      request.destination === 'style' || request.destination === 'script') return true;
  return /\.(?:png|jpe?g|webp|avif|svg|ico|woff2?|ttf|css|js)$/i.test(url.pathname);
}

async function networkFirst(request) {
  const cache = await caches.open(CACHE_VERSION);
  try {
    const response = await fetch(request);
    if (response && response.ok && response.type === 'basic') {
      await cache.put(request, response.clone());
    }
    return response;
  } catch (error) {
    const cached = await caches.match(request);
    if (cached) return cached;
    const fallback = await caches.match('./index.html');
    if (fallback) return fallback;
    throw error;
  }
}

async function cacheFirst(request) {
  const cached = await caches.match(request);
  if (cached) return cached;
  const response = await fetch(request);
  if (response && response.ok && response.type === 'basic') {
    const cache = await caches.open(CACHE_VERSION);
    await cache.put(request, response.clone());
  }
  return response;
}

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  // HTML/navigation must be fresh online, but remain available offline.
  if (request.mode === 'navigate' || request.destination === 'document') {
    event.respondWith(networkFirst(request));
    return;
  }

  // Cache only versionable static resources. Do not cache API/data responses.
  if (isStaticAsset(request, url)) {
    event.respondWith(cacheFirst(request));
  }
});
