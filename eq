// ==UserScript==
// @name         Web Audio Mixer — EQ & Presets
// @namespace    local.web-audio-mixer
// @version      0.5.0
// @description  Mixer audio cu sticker mutabil, panou izolat și preseturi
// @match        *://*/*
// @grant        GM_getValue
// @grant        GM_setValue
// @run-at       document-idle
// ==/UserScript==

(() => {
  "use strict";

  const STORE_KEY = "wam-settings-v1";

  const defaults = {
    enabled: true,
    volume: 100,
    bass: 0,
    mids: 0,
    treble: 0,
    preset: "Gaming",
    x: 12,
    y: 62,
    stickerX: 12,
    stickerY: 12,
    presets: {
      "Gaming":     { bass: 2,  mids: 1,  treble: 2 },
      "Dubstep":    { bass: 5,  mids: -1, treble: 2 },
      "Trap":       { bass: 4,  mids: 0,  treble: 1 },
      "Rap":        { bass: 2,  mids: 2,  treble: 1 },
      "Pop":        { bass: 1,  mids: 1,  treble: 2 },
      "Metal":      { bass: 2,  mids: 1,  treble: 3 },
      "Anime":      { bass: 1,  mids: 2,  treble: 2 },
      "Filme":      { bass: 2,  mids: 1,  treble: 1 },
      "Discursuri": { bass: -1, mids: 3,  treble: 1 },
      "EDM":        { bass: 4,  mids: 0,  treble: 2 },
      "Jazz":       { bass: 1,  mids: 2,  treble: 1 },
      "Reggae":     { bass: 3,  mids: 1,  treble: 0 }
    }
  };

  let settings;
  try {
    const stored = GM_getValue(STORE_KEY, {});
    settings = {
      ...defaults,
      ...stored,
      presets: { ...defaults.presets, ...(stored.presets || {}) }
    };
  } catch {
    settings = JSON.parse(JSON.stringify(defaults));
  }

  const save = () => {
    try {
      GM_setValue(STORE_KEY, settings);
    } catch (error) {
      console.warn("[Web Audio Mixer] Salvarea setărilor a eșuat.", error);
    }
  };

  const processed = new WeakMap();
  const contexts = new Set();

  function makeElement(tag, attrs = {}, text = "") {
    const node = document.createElement(tag);
    for (const [key, value] of Object.entries(attrs)) {
      if (key === "text") node.textContent = value;
      else node.setAttribute(key, value);
    }
    if (text) node.textContent = text;
    return node;
  }

  function connectMedia(media) {
    if (processed.has(media)) return;

    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;

      const context = new AC();
      const source = context.createMediaElementSource(media);

      const bass = context.createBiquadFilter();
      bass.type = "lowshelf";
      bass.frequency.value = 180;

      const mids = context.createBiquadFilter();
      mids.type = "peaking";
      mids.frequency.value = 1000;
      mids.Q.value = 0.8;

      const treble = context.createBiquadFilter();
      treble.type = "highshelf";
      treble.frequency.value = 4500;

      const gain = context.createGain();

      source.connect(bass);
      bass.connect(mids);
      mids.connect(treble);
      treble.connect(gain);
      gain.connect(context.destination);

      processed.set(media, { context, bass, mids, treble, gain });
      contexts.add(context);
      applyMedia(media);
    } catch (error) {
      console.debug("[Web Audio Mixer] Element neprocesat:", error);
    }
  }

  function applyMedia(media) {
    const chain = processed.get(media);
    if (!chain) return;

    chain.bass.gain.value = Number(settings.bass);
    chain.mids.gain.value = Number(settings.mids);
    chain.treble.gain.value = Number(settings.treble);
    chain.gain.gain.value = settings.enabled
      ? Number(settings.volume) / 100
      : 1;
  }

  function scanMedia() {
    document.querySelectorAll("audio, video").forEach(media => {
      connectMedia(media);
      applyMedia(media);
    });
  }

  function setPreset(name) {
    const preset = settings.presets[name];
    if (!preset) return;

    settings.preset = name;
    settings.bass = preset.bass;
    settings.mids = preset.mids;
    settings.treble = preset.treble;

    updateControls();
    save();
    scanMedia();
  }

  // Interfața este pusă într-un Shadow DOM, separat de CSS-ul site-ului.
  const host = document.createElement("div");
  host.id = "wam-shadow-host";

  // Stiluri minimale inline, ca regulile paginii să nu poată micșora host-ul.
  host.style.setProperty("all", "initial", "important");
  host.style.setProperty("position", "fixed", "important");
  host.style.setProperty("inset", "0", "important");
  host.style.setProperty("z-index", "2147483647", "important");
  host.style.setProperty("pointer-events", "none", "important");
  host.style.setProperty("width", "0", "important");
  host.style.setProperty("height", "0", "important");

  (document.documentElement || document.body).appendChild(host);
  const root = host.attachShadow({ mode: "open" });

  const css = makeElement("style");
  css.textContent = `
    :host { all: initial; }

    * {
      box-sizing: border-box;
      font-family: system-ui, sans-serif;
    }

    #sticker {
      position: fixed;
      left: ${settings.stickerX}px;
      top: ${settings.stickerY}px;
      width: 46px;
      height: 46px;
      padding: 0;
      border: 1px solid #777;
      border-radius: 50%;
      color: #fff;
      background: #202024;
      font-size: 21px;
      line-height: 1;
      cursor: grab;
      touch-action: none;
      user-select: none;
      pointer-events: auto;
      box-shadow: 0 3px 12px #0008;
    }

    #sticker:active { cursor: grabbing; }

    #panel {
      display: none;
      position: fixed;
      left: ${settings.x}px;
      top: ${settings.y}px;
      width: min(340px, calc(100vw - 16px));
      height: min(430px, calc(100vh - 16px));
      min-width: 270px;
      min-height: 230px;
      max-width: calc(100vw - 16px);
      max-height: calc(100vh - 16px);
      overflow: auto;
      resize: both;
      overscroll-behavior: contain;
      pointer-events: auto;
      padding: 10px;
      color: #f5f5f5;
      background: rgba(25, 25, 28, .98);
      border: 1px solid #777;
      border-radius: 10px;
      box-shadow: 0 4px 18px #0008;
      font-size: 13px;
      line-height: 1.4;
    }

    #head {
      position: sticky;
      top: -10px;
      z-index: 2;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      margin: -10px -10px 9px;
      padding: 10px;
      background: #19191c;
      border-radius: 10px 10px 0 0;
      cursor: move;
      user-select: none;
      touch-action: none;
    }

    #panel button, #panel select {
      max-width: 100%;
      padding: 6px 8px;
      color: #fff;
      background: #38383d;
      border: 1px solid #666;
      border-radius: 5px;
      font-size: 13px;
    }

    #panel select {
      width: 100%;
      margin-bottom: 8px;
    }

    .row {
      display: grid;
      grid-template-columns: 62px minmax(55px, 1fr) 55px;
      gap: 7px;
      align-items: center;
      margin: 9px 0;
    }

    .row input { width: 100%; min-width: 0; }
    .row output { text-align: right; white-space: nowrap; }

    #actions {
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
      margin-top: 10px;
    }

    #note {
      margin-top: 10px;
      color: #bbb;
      font-size: 11px;
    }
  `;

  const sticker = makeElement("button", {
    id: "sticker",
    type: "button",
    title: "Apasă pentru meniu; trage pentru a muta",
    "aria-label": "Deschide mixerul audio"
  }, "🔊");

  const panel = makeElement("section", { id: "panel" });
  const head = makeElement("div", { id: "head" });
  const title = makeElement("strong", {}, "Web Audio Mixer");

  const toggle = makeElement("button", {
    type: "button",
    id: "toggle"
  }, settings.enabled ? "On" : "Off");

  head.append(title, toggle);

  const presetSelect = makeElement("select", {
    "aria-label": "Preset audio"
  });

  const controls = makeElement("div");

  function makeSlider(label, key, min, max) {
    const row = makeElement("label", { class: "row" });
    const caption = makeElement("span", {}, label);
    const input = makeElement("input", {
      type: "range",
      min: String(min),
      max: String(max),
      step: "1",
      "data-key": key
    });
    const output = makeElement("output");

    input.addEventListener("input", () => {
      settings[key] = Number(input.value);
      output.value = key === "volume"
        ? `${input.value}%`
        : `${input.value} dB`;
      save();
      scanMedia();
    });

    row.append(caption, input, output);
    return row;
  }

  controls.append(
    makeSlider("Volum", "volume", 0, 500),
    makeSlider("Bass", "bass", -120, 120),
    makeSlider("Medii", "mids", -120, 120),
    makeSlider("Înalte", "treble", -120, 120)
  );

  const actions = makeElement("div", { id: "actions" });

  const addPreset = makeElement("button", {
    type: "button"
  }, "Salvează preset");

  const deletePreset = makeElement("button", {
    type: "button"
  }, "Șterge preset");

  const note = makeElement(
    "div",
    { id: "note" },
    "EQ: ±120 dB. Pitch fără schimbarea vitezei nu este inclus."
  );

  panel.append(head, presetSelect, controls, actions, note);
  actions.append(addPreset, deletePreset);
  root.append(css, panel, sticker);

  function updateControls() {
    for (const input of root.querySelectorAll("input[data-key]")) {
      const key = input.dataset.key;
      input.value = settings[key];

      const output = input.parentElement.querySelector("output");
      output.value = key === "volume"
        ? `${settings[key]}%`
        : `${settings[key]} dB`;
    }

    toggle.textContent = settings.enabled ? "On" : "Off";

    presetSelect.replaceChildren();
    for (const name of Object.keys(settings.presets)) {
      presetSelect.append(makeElement("option", { value: name }, name));
    }

    if (!settings.presets[settings.preset]) {
      settings.preset = Object.keys(settings.presets)[0] || "Gaming";
    }

    presetSelect.value = settings.preset;
  }

  toggle.addEventListener("click", () => {
    settings.enabled = !settings.enabled;
    toggle.textContent = settings.enabled ? "On" : "Off";
    save();
    scanMedia();
  });

  presetSelect.addEventListener("change", () => {
    setPreset(presetSelect.value);
  });

  addPreset.addEventListener("click", () => {
    const name = prompt("Numele noului preset:");
    if (!name || !name.trim()) return;

    const cleanName = name.trim();
    settings.presets[cleanName] = {
      bass: Number(settings.bass),
      mids: Number(settings.mids),
      treble: Number(settings.treble)
    };
    settings.preset = cleanName;
    save();
    updateControls();
  });

  deletePreset.addEventListener("click", () => {
    const names = Object.keys(settings.presets);

    if (names.length <= 1) {
      alert("Trebuie să rămână cel puțin un preset.");
      return;
    }

    delete settings.presets[presetSelect.value];
    settings.preset = Object.keys(settings.presets)[0];
    save();
    setPreset(settings.preset);
  });

  // Panoul este afișat printr-o clasă, nu prin interpretarea stilului paginii.
  sticker.addEventListener("click", () => {
    const isOpen = panel.style.display === "block";
    panel.style.display = isOpen ? "none" : "block";
  });

  // Sticker mutabil, cu apăsare simplă pentru deschiderea panoului.
  let stickerDrag = null;
  let movedSticker = false;
  let suppressClick = false;

  sticker.addEventListener("pointerdown", event => {
    event.preventDefault();
    movedSticker = false;
    stickerDrag = {
      id: event.pointerId,
      startX: event.clientX,
      startY: event.clientY,
      offsetX: event.clientX - sticker.getBoundingClientRect().left,
      offsetY: event.clientY - sticker.getBoundingClientRect().top
    };
    sticker.setPointerCapture(event.pointerId);
  });

  sticker.addEventListener("pointermove", event => {
    if (!stickerDrag || event.pointerId !== stickerDrag.id) return;

    if (
      Math.abs(event.clientX - stickerDrag.startX) > 5 ||
      Math.abs(event.clientY - stickerDrag.startY) > 5
    ) {
      movedSticker = true;
    }

    const x = Math.max(
      0,
      Math.min(
        innerWidth - sticker.offsetWidth,
        event.clientX - stickerDrag.offsetX
      )
    );

    const y = Math.max(
      0,
      Math.min(
        innerHeight - sticker.offsetHeight,
        event.clientY - stickerDrag.offsetY
      )
    );

    sticker.style.left = `${x}px`;
    sticker.style.top = `${y}px`;
  });

  sticker.addEventListener("pointerup", event => {
    if (!stickerDrag || event.pointerId !== stickerDrag.id) return;

    stickerDrag = null;
    settings.stickerX = sticker.offsetLeft;
    settings.stickerY = sticker.offsetTop;
    save();

    if (movedSticker) {
      suppressClick = true;
      setTimeout(() => { suppressClick = false; }, 0);
    }
  });

  sticker.addEventListener("click", event => {
    if (suppressClick) {
      event.preventDefault();
      event.stopImmediatePropagation();
    }
  }, true);

  // Mutarea panoului din bara de titlu.
  let panelDrag = null;

  head.addEventListener("pointerdown", event => {
    if (event.target === toggle) return;

    panelDrag = {
      id: event.pointerId,
      offsetX: event.clientX - panel.getBoundingClientRect().left,
      offsetY: event.clientY - panel.getBoundingClientRect().top
    };

    head.setPointerCapture(event.pointerId);
  });

  head.addEventListener("pointermove", event => {
    if (!panelDrag || event.pointerId !== panelDrag.id) return;

    const x = Math.max(
      0,
      Math.min(
        innerWidth - panel.offsetWidth,
        event.clientX - panelDrag.offsetX
      )
    );

    const y = Math.max(
      0,
      Math.min(
        innerHeight - panel.offsetHeight,
        event.clientY - panelDrag.offsetY
      )
    );

    panel.style.left = `${x}px`;
    panel.style.top = `${y}px`;
  });

  head.addEventListener("pointerup", event => {
    if (!panelDrag || event.pointerId !== panelDrag.id) return;

    panelDrag = null;
    settings.x = panel.offsetLeft;
    settings.y = panel.offsetTop;
    save();
  });

  if ("ResizeObserver" in window) {
    new ResizeObserver(() => {
      settings.width = panel.offsetWidth;
      save();
    }).observe(panel);
  }

  window.addEventListener("resize", () => {
    const maxStickerX = Math.max(0, innerWidth - sticker.offsetWidth);
    const maxStickerY = Math.max(0, innerHeight - sticker.offsetHeight);

    settings.stickerX = Math.min(sticker.offsetLeft, maxStickerX);
    settings.stickerY = Math.min(sticker.offsetTop, maxStickerY);
    sticker.style.left = `${settings.stickerX}px`;
    sticker.style.top = `${settings.stickerY}px`;

    if (panel.style.display === "block") {
      const maxPanelX = Math.max(0, innerWidth - panel.offsetWidth);
      const maxPanelY = Math.max(0, innerHeight - panel.offsetHeight);
      panel.style.left = `${Math.min(panel.offsetLeft, maxPanelX)}px`;
      panel.style.top = `${Math.min(panel.offsetTop, maxPanelY)}px`;
    }

    save();
  });

  updateControls();
  scanMedia();

  const observer = new MutationObserver(scanMedia);
  observer.observe(document.documentElement, {
    childList: true,
    subtree: true
  });

  document.addEventListener("play", event => {
    if (!(event.target instanceof HTMLMediaElement)) return;

    connectMedia(event.target);
    processed.get(event.target)?.context.resume().catch(() => {});
  }, true);

  document.addEventListener("pointerdown", () => {
    contexts.forEach(context => context.resume().catch(() => {}));
  }, { once: true, capture: true });
})();
