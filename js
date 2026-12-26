// ==UserScript==
// @name         Mobile DOM Inspector
// @namespace    local.mobile-devtool
// @version      1.5
// @description  Inspector DOM cu suport pentru Shadow DOM deschis
// @match        *://*/*
// @run-at       document-idle
// @grant        GM_setClipboard
// ==/UserScript==

(() => {
  'use strict';

  const ID = 'mobile-dom-inspector';
  const STYLE_ID = 'mobile-dom-inspector-style';

  document.getElementById(ID)?.remove();
  document.getElementById(STYLE_ID)?.remove();

  const style = document.createElement('style');
  style.id = STYLE_ID;
  style.textContent = `
    #${ID} {
      position: fixed;
      z-index: 2147483647;
      top: 12px;
      right: 10px;
      width: min(300px, calc(100vw - 20px));
      padding: 10px;
      background: #17191d;
      color: #f4f4f4;
      border: 1px solid #777;
      border-radius: 10px;
      font: 13px/1.4 sans-serif;
      box-shadow: 0 3px 14px #0008;
      touch-action: manipulation;
    }

    #${ID} button {
      margin: 3px;
      padding: 8px;
      color: white;
      background: #343941;
      border: 1px solid #777;
      border-radius: 6px;
    }

    #${ID} pre {
      max-height: 150px;
      overflow: auto;
      white-space: pre-wrap;
      overflow-wrap: anywhere;
      margin: 6px 0;
    }
  `;

  document.documentElement.appendChild(style);

  const panel = document.createElement('div');
  panel.id = ID;
  panel.innerHTML = `
    <div><strong>Mobile DOM Inspector</strong></div>
    <button type="button" data-action="select">Alege element</button>
    <button type="button" data-action="next">Următorul sub atingere</button>
    <button type="button" data-action="copy-html">Copiază HTML</button>
    <button type="button" data-action="copy-text">Copiază text</button>
    <button type="button" data-action="close">Închide</button>
    <pre data-info>Atinge „Alege element”, apoi atinge zona dorită din pagină.</pre>
  `;

  document.documentElement.appendChild(panel);

  const info = panel.querySelector('[data-info]');

  let selecting = false;
  let selected = null;
  let candidates = [];
  let candidateIndex = 0;
  let previousHighlight = null;

  function isInspectorElement(el) {
    return el === panel || panel.contains(el);
  }

  function isSelectable(el) {
    return el instanceof Element &&
      el !== document.documentElement &&
      el !== document.body &&
      !isInspectorElement(el);
  }

  function getPath(el) {
    const parts = [];
    let current = el;

    while (current instanceof Element) {
      let part = current.localName;

      if (current.id) {
        part += `#${CSS.escape(current.id)}`;
      } else if (current.parentElement) {
        const siblings = [...current.parentElement.children]
          .filter(item => item.localName === current.localName);

        if (siblings.length > 1) {
          part += `:nth-of-type(${siblings.indexOf(current) + 1})`;
        }
      }

      parts.unshift(part);

      const root = current.getRootNode();

      if (root instanceof ShadowRoot) {
        parts.unshift('::shadow');
        current = root.host;
      } else {
        current = current.parentElement;
      }
    }

    return parts.join(' > ');
  }

  function setHighlight(el) {
    if (previousHighlight) {
      for (const [property, value, priority] of previousHighlight.styles) {
        if (value) {
          previousHighlight.el.style.setProperty(property, value, priority);
        } else {
          previousHighlight.el.style.removeProperty(property);
        }
      }
    }

    const properties = ['outline', 'outline-offset'];
    const styles = properties.map(property => [
      property,
      el.style.getPropertyValue(property),
      el.style.getPropertyPriority(property)
    ]);

    el.style.setProperty('outline', '3px solid #ff3b30', 'important');
    el.style.setProperty('outline-offset', '2px', 'important');

    previousHighlight = { el, styles };
  }

  function inspect(el) {
    if (!isSelectable(el)) return;

    selected = el;
    setHighlight(el);

    const computed = getComputedStyle(el);
    const rect = el.getBoundingClientRect();

    const visible =
      computed.display !== 'none' &&
      computed.visibility !== 'hidden' &&
      Number(computed.opacity) > 0 &&
      rect.width > 0 &&
      rect.height > 0;

    info.textContent =
      `Tag: <${el.localName}>` +
      (el.id ? `\nID: ${el.id}` : '') +
      `\nSelector: ${getPath(el)}` +
      `\nVizibil în pagină: ${visible ? 'da' : 'nu'}` +
      `\nHTML: ${el.outerHTML.slice(0, 700)}`;
  }

  // Caută elementul de la coordonata atinsă, apoi coboară în shadowRoot-uri deschise.
  function getDeepestHit(root, x, y, depth = 0) {
    if (!root || depth > 15) return null;

    let hit = null;

    try {
      if (typeof root.elementFromPoint === 'function') {
        hit = root.elementFromPoint(x, y);
      } else if (typeof root.elementsFromPoint === 'function') {
        hit = root.elementsFromPoint(x, y)[0] || null;
      }
    } catch (error) {
      return null;
    }

    if (!(hit instanceof Element) || isInspectorElement(hit)) return null;

    if (hit.shadowRoot) {
      const deeperHit = getDeepestHit(hit.shadowRoot, x, y, depth + 1);
      if (deeperHit) return deeperHit;
    }

    return hit;
  }

  function buildCandidates(x, y) {
    const result = [];
    const deepest = getDeepestHit(document, x, y);

    // Adaugă mai întâi elementul cel mai adânc, apoi părinții și host-urile.
    let current = deepest;

    while (current instanceof Element) {
      if (isSelectable(current) && !result.includes(current)) {
        result.push(current);
      }

      const root = current.getRootNode();

      if (root instanceof ShadowRoot) {
        current = root.host;
      } else {
        current = current.parentElement;
      }
    }

    // Fallback dacă browserul nu permite elementFromPoint pe ShadowRoot.
    if (!result.length) {
      try {
        for (const el of document.elementsFromPoint(x, y)) {
          if (isSelectable(el) && !result.includes(el)) {
            result.push(el);
          }
        }
      } catch (error) {
        // Nu este disponibilă o metodă alternativă în acest browser.
      }
    }

    return result;
  }

  function selectCandidate(index) {
    if (!candidates.length) {
      info.textContent =
        'Nu am găsit un element selectabil. Este posibil ca zona să fie într-un Shadow DOM închis.';
      return;
    }

    candidateIndex = (index + candidates.length) % candidates.length;
    inspect(candidates[candidateIndex]);

    info.textContent +=
      `\nElement ${candidateIndex + 1} din ${candidates.length} sub atingere.`;
  }

  function getTextIncludingOpenShadowDOM(rootElement) {
    const pieces = [];

    function walk(node) {
      if (!node) return;

      if (node.nodeType === Node.TEXT_NODE) {
        const value = node.nodeValue;
        if (value && value.trim()) pieces.push(value.trim());
        return;
      }

      if (
        node.nodeType === Node.ELEMENT_NODE &&
        ['SCRIPT', 'STYLE', 'NOSCRIPT'].includes(node.tagName)
      ) {
        return;
      }

      if (node.shadowRoot) {
        walk(node.shadowRoot);
      }

      for (const child of node.childNodes || []) {
        walk(child);
      }
    }

    walk(rootElement);

    return pieces
      .join(' ')
      .replace(/[ \t]{2,}/g, ' ')
      .trim();
  }

  function copyToClipboard(text, message) {
    try {
      GM_setClipboard(text, 'text');
      info.textContent = message;
    } catch (error) {
      info.textContent = 'Copierea nu a reușit. Încearcă din nou.';
    }
  }

  document.addEventListener('click', event => {
    if (!selecting || isInspectorElement(event.target)) return;

    event.preventDefault();
    event.stopPropagation();
    event.stopImmediatePropagation();

    selecting = false;
    candidates = buildCandidates(event.clientX, event.clientY);
    candidateIndex = 0;

    selectCandidate(0);
  }, true);

  panel.addEventListener('click', event => {
    const button = event.target.closest('button[data-action]');
    if (!button) return;

    const action = button.dataset.action;

    if (action === 'select') {
      selecting = true;
      info.textContent = 'Selecție activă — atinge zona dorită din pagină.';
    }

    if (action === 'next') {
      selectCandidate(candidateIndex + 1);
    }

    if (action === 'copy-html') {
      if (!selected) {
        info.textContent = 'Selectează mai întâi un element.';
        return;
      }

      copyToClipboard(selected.outerHTML, 'HTML-ul elementului a fost copiat.');
    }

    if (action === 'copy-text') {
      if (!selected) {
        info.textContent = 'Selectează mai întâi un element.';
        return;
      }

      const text = getTextIncludingOpenShadowDOM(selected);

      if (!text) {
        info.textContent =
          'Nu am găsit text accesibil în elementul selectat.';
        return;
      }

      copyToClipboard(text, 'Textul elementului a fost copiat.');
    }

    if (action === 'close') {
      if (previousHighlight) {
        for (const [property, value, priority] of previousHighlight.styles) {
          if (value) {
            previousHighlight.el.style.setProperty(property, value, priority);
          } else {
            previousHighlight.el.style.removeProperty(property);
          }
        }
      }

      panel.remove();
      style.remove();
    }
  });

  document.addEventListener('keydown', event => {
    if (event.key === 'Escape') {
      selecting = false;
      info.textContent = 'Selecție oprită.';
    }
  });
})();
