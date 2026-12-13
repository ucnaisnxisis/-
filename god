// ==UserScript==
// @name         Imagine transparentă pe tot ecranul
// @namespace    local
// @version      1.2
// @description  Afișează o imagine discretă peste paginile web, cu listă de excluderi
// @match        *://*/*
// @run-at       document-end
// @grant        none
// ==/UserScript==

(() => {
  'use strict';

  const IMAGE_URL =
    'https://ia600706.us.archive.org/32/items/its-time-to-stop_20261124/Maria%20%26%20Jesus%20Christ%20-%20anime%20version.png';

  // Scrie doar domeniile, fără https:// sau cale.
  // Exemple: 'example.com', 'youtube.com'
  // Un domeniu din listă exclude și subdomeniile sale.
  const EXCLUDED_SITES = [
    // 'example.com',
  ];

  const host = location.hostname.toLowerCase();
  const isExcluded = EXCLUDED_SITES.some(site => {
    const domain = site.trim().toLowerCase();
    return domain && (host === domain || host.endsWith(`.${domain}`));
  });

  if (isExcluded) return;

  const overlay = document.createElement('div');
  overlay.id = 'tm-fullscreen-image-overlay';

  Object.assign(overlay.style, {
    position: 'fixed',
    inset: '0',
    width: '100vw',
    height: '100vh',
    height: '100dvh',
    zIndex: '2147483647',
    overflow: 'hidden',
    pointerEvents: 'none'
  });

  const image = document.createElement('img');
  image.src = IMAGE_URL;
  image.alt = '';
  image.draggable = false;

  Object.assign(image.style, {
    position: 'absolute',
    inset: '0',
    width: '100%',
    height: '100%',
    objectFit: 'contain',
    objectPosition: 'center',
    opacity: '0.15',
    pointerEvents: 'none',
    userSelect: 'none'
  });

  overlay.appendChild(image);

  function addOverlay() {
    if (!document.getElementById(overlay.id)) {
      (document.body || document.documentElement).appendChild(overlay);
    }
  }

  addOverlay();

  new MutationObserver(addOverlay).observe(document.documentElement, {
    childList: true
  });
})();
