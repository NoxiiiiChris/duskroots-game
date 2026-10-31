// The concept's page: drawing from the game's parts, the hand, the panel's tabs and the test bench.
let state = emptyState();
let tab = "craft", craftCat = "shapes", shapeMat = "stone";
let crucibles = [null, null];
let hand = null; // {id, n, from, index}
let pressedOn = null;
const $ = (id) => document.getElementById(id);
const OPEN_FRAMES = 3, FRAME_MS = 45;

function atlas(el, name, size = GAME.iconSize) {
  // The atlas holds one row per colour for every row of icons (AbilityIcons).
  const i = GAME.icons[name];
  if (i === undefined) return;
  const tones = GAME.colours.length, cols = GAME.columns;
  const tone = Math.max(0, GAME.colours.indexOf(GAME.bound[name] || "rift"));
  const rows = Math.ceil(Object.keys(GAME.icons).length / cols) * tones;
  el.style.backgroundSize = `${cols * size}px ${rows * size}px`;
  el.style.backgroundPosition = `${-(i % cols) * size}px ${-(Math.floor(i / cols) * tones + tone) * size}px`;
}
function iconName(id) {
  const [kind, a] = id.split(":");
  if (kind === "mat") return "mat_" + a;
  if (kind === "shape") return "shape_" + a;
  return (kind === "piece" ? "bld_" : "furn_") + a;
}
function icon(name, size) {
  const el = document.createElement("div");
  el.className = "icon";
  atlas(el, name, size);
  if (size) { el.style.width = size + "px"; el.style.height = size + "px"; }
  return el;
}
function drawItem(parent, id) {
  parent.append(icon(iconName(id)));
  if (kindOf(id) === "shape") { // a combination: the form with its material
    const badge = document.createElement("div");
    badge.className = "badge";
    atlas(badge, "mat_" + id.split(":")[2], 24);
    parent.append(badge);
  }
}
function amount(parent, n, zero) {
  const c = document.createElement("div");
  c.className = "count" + (zero ? " zero" : "");
  c.textContent = n;
  parent.append(c);
}
function named(el, html) {
  el.addEventListener("pointerenter", () => { $("caption").innerHTML = typeof html === "function" ? html() : html; });
  el.addEventListener("pointerleave", () => { $("caption").innerHTML = ""; });
}
function itemCaption(id) {
  const where = state.onPlot ? `${count(state.bag, id)} + ${count(state.chest, id)} in der Truhe` : `${count(state.bag, id)}`;
  return `<span class="name">${nameOf(id)}</span>${where}`;
}

function compartment(filled) {
  const el = document.createElement("div");
  el.className = "cell" + (filled ? " filled" : "");
  const rim = document.createElement("div");
  rim.className = "rim";
  el.append(rim);
  return el;
}
function cell(item) {
  const el = compartment(Boolean(item));
  if (item) {
    drawItem(el, item.id);
    if (item.n !== 1) amount(el, item.n);
    named(el, () => itemCaption(item.id));
  }
  return el;
}
function bindSlot(el, list, index) {
  el.addEventListener("pointerdown", (e) => { e.preventDefault(); pressedOn = list + ":" + index; onSlot(e, list, index); });
  el.addEventListener("pointerup", (e) => {
    // A release over another slot ends a drag; over the same one the stack stays in the hand (render replaces the element).
    if (hand && pressedOn && pressedOn !== list + ":" + index && e.button === 0) onSlot(e, list, index);
    pressedOn = null;
  });
  el.addEventListener("contextmenu", (e) => e.preventDefault());
}
const listOf = (name) => (name === "bag" ? state.bag : state.chest);

function onSlot(e, name, index) {
  const list = listOf(name), slot = list[index], right = e.button === 2;
  if (e.shiftKey && slot && !hand) { // the other side, when a chest is open
    if (!state.chestOpen || tab !== "chest") return refuse("Keine Truhe offen");
    const rest = add(name === "bag" ? state.chest : state.bag, slot.id, slot.n);
    if (rest === slot.n) return refuse("Kein Platz");
    if (rest === 0) list[index] = null; else slot.n = rest;
    return render();
  }
  if (!hand) {
    if (!slot) return;
    const n = right ? Math.ceil(slot.n / 2) : slot.n;
    hand = { id: slot.id, n, from: name, index };
    slot.n -= n;
    if (slot.n === 0) list[index] = null;
  } else if (!slot) {
    const n = right ? 1 : hand.n;
    list[index] = { id: hand.id, n };
    hand.n -= n;
  } else if (slot.id === hand.id) {
    const room = stackOf(slot.id) - slot.n, n = Math.min(room, right ? 1 : hand.n);
    slot.n += n;
    hand.n -= n;
  } else if (!right) {
    list[index] = { id: hand.id, n: hand.n };
    hand = { id: slot.id, n: slot.n, from: name, index };
  }
  if (hand && hand.n === 0) hand = null;
  render();
}
function returnHand() {
  if (!hand) return;
  const rest = add(listOf(hand.from), hand.id, hand.n);
  if (rest > 0) gain(state, hand.id, rest);
  hand = null;
}

// The hotbar: references on the wheel's chain. A stack dropped here stays in the bag.
function hotbarInto(parent, inPanel) {
  parent.innerHTML = "";
  const chain = document.createElement("div");
  chain.className = "chain";
  let x = 0;
  const link = (at) => { const l = document.createElement("div"); l.className = "link"; l.style.left = at - 4 + "px"; chain.append(l); };
  if (!inPanel) { // the panel shows only the eight that can be laid, under the bag's columns
    const dig = document.createElement("div");
    dig.className = "socket" + (state.active === 0 ? " chosen" : "");
    dig.append(icon("work_dig"));
    dig.addEventListener("pointerdown", (e) => { e.preventDefault(); state.active = 0; render(); });
    chain.append(dig);
    const gap = document.createElement("div");
    gap.className = "gap";
    chain.append(gap);
    x = 70;
  }
  state.hotbar.forEach((id, i) => {
    const total = id ? available(state, id) : 0;
    const el = document.createElement("div");
    el.className = "socket" + (state.active === i + 1 ? " chosen" : "") + (id && total === 0 ? " dim" : "");
    if (id) { drawItem(el, id); amount(el, total, total === 0); named(el, () => itemCaption(id)); }
    const key = document.createElement("div");
    key.className = "key";
    key.textContent = i + 1;
    el.append(key);
    el.dataset.index = i;
    el.addEventListener("pointerdown", (e) => {
      e.preventDefault();
      if (e.button === 2) { state.hotbar[i] = null; return render(); }
      if (hand) { state.hotbar[i] = hand.id; returnHand(); }
      state.active = i + 1;
      render();
    });
    el.addEventListener("pointerup", () => { if (hand && pressedOn) { state.hotbar[i] = hand.id; returnHand(); state.active = i + 1; pressedOn = null; render(); } });
    el.addEventListener("contextmenu", (e) => e.preventDefault());
    chain.append(el);
    if (i > 0) link(x + i * 60);
  });
  parent.append(chain);
}

function refuse(reason, el) {
  if (el) { el.classList.add("refused"); setTimeout(() => el.classList.remove("refused"), 600); }
  toast("✕ " + reason, "refuse");
  log(reason, true);
}
function toast(text, kind = "") {
  const d = document.createElement("div");
  d.textContent = text;
  d.className = kind;
  $("toast").append(d);
  setTimeout(() => d.remove(), 1600);
}
function log(text, bad = false) {
  const li = document.createElement("li");
  li.textContent = text;
  if (bad) li.className = "refuse";
  $("log").prepend(li);
  while ($("log").children.length > 30) $("log").lastChild.remove();
}

// Right side
function costCaption(id) {
  const costs = costOf(id);
  const parts = Object.entries(costs).map(([c, n]) => `<span class="${available(state, c) < n ? "short" : ""}">${n} ${nameOf(c)}</span>`);
  return `<span class="name">${nameOf(id)}</span>${parts.join(" · ")}`;
}
function recipeCell(id, grid) {
  const can = Object.entries(costOf(id)).every(([c, n]) => available(state, c) >= n);
  const el = compartment(true);
  if (!can) el.classList.add("dim");
  drawItem(el, id);
  const have = count(state.bag, id);
  if (have) amount(el, have);
  named(el, () => costCaption(id));
  el.addEventListener("click", (e) => {
    const times = e.shiftKey ? 10 : 1;
    let made = 0, reason = "";
    for (let t = 0; t < times; t++) {
      const result = craft(state, id);
      if (!result.ok) { reason = result.reason; break; }
      made++;
    }
    if (made) { log(`Hergestellt: ${made} × ${nameOf(id)}`); render(); $("caption").innerHTML = costCaption(id); } else refuse(reason, el);
  });
  grid.append(el);
}
function renderCraft(body) {
  const cats = document.createElement("div");
  cats.className = "cats";
  for (const [key, label, name] of [["shapes", "Formen", "shape_stair"], ["pieces", "Teile", "bld_door"], ["furn", "Möbel", "furn_chair"], ["fusion", "Fusion", "layer_material"]]) {
    const b = document.createElement("button");
    b.className = "medal" + (craftCat === key ? " on" : "");
    b.append(icon(name, 24));
    named(b, `<span class="name">${label}</span>`);
    b.onclick = () => { craftCat = key; render(); };
    cats.append(b);
  }
  body.append(cats);
  if (craftCat === "fusion") return renderFusion(body);
  if (craftCat === "shapes") {
    const mats = document.createElement("div");
    mats.className = "row-mats";
    for (const m of GAME.buildable.filter((x) => state.known.has(x))) {
      const chip = document.createElement("button");
      chip.className = "medal" + (m === shapeMat ? " on" : "") + (available(state, matId(m)) ? "" : " off");
      chip.append(icon("mat_" + m, 24));
      named(chip, () => itemCaption(matId(m)));
      chip.onclick = () => { shapeMat = m; render(); };
      mats.append(chip);
    }
    body.append(mats);
  }
  const grid = document.createElement("div");
  grid.className = "grid scroll";
  if (craftCat === "shapes") for (const form of Object.keys(SHAPE_COST)) recipeCell(shapeId(form, shapeMat), grid);
  else if (craftCat === "pieces") for (const p of Object.keys(GAME.pieces)) recipeCell("piece:" + p, grid);
  else for (const f of Object.keys(GAME.furniture)) recipeCell("furn:" + f, grid);
  body.append(grid);
}
function renderFusion(body) {
  const altar = document.createElement("div");
  altar.className = "altar";
  const crucible = (i) => {
    const pick = crucibles[i];
    const el = document.createElement("div");
    el.className = "socket";
    if (pick) el.append(icon(pick.startsWith("element:") ? "element_" + pick.slice(8) : "mat_" + pick));
    el.onclick = () => { crucibles[i] = null; render(); };
    return el;
  };
  const hub = document.createElement("div");
  hub.className = "socket hub";
  const recipe = crucibles[0] && crucibles[1] ? GAME.recipes.find((r) => [...r.pair].sort().join("+") === [crucibles[0], crucibles[1]].sort().join("+")) : null;
  if (recipe && state.learned.has(recipe.id)) hub.append(icon("mat_" + recipe.result));
  named(hub, () => (recipe && state.learned.has(recipe.id) ? `<span class="name">${GAME.names[recipe.result]}</span>Klick verschmilzt` : '<span class="name">Verschmelzen</span>zwei Zutaten verbinden und entdecken'));
  hub.onclick = () => {
    if (!crucibles[0] || !crucibles[1]) return refuse("Zwei Zutaten wählen", hub);
    const result = fuse(state, crucibles[0], crucibles[1]);
    if (!result.ok) return refuse(result.reason, hub);
    log(`Fusion: ${result.n} × ${GAME.names[result.result]}${result.first ? " (neu entdeckt)" : ""}`);
    render();
  };
  altar.append(crucible(0), crucible(1), hub);
  body.append(altar);
  for (const at of [103, 189]) { const l = document.createElement("div"); l.className = "link"; l.style.left = at + "px"; altar.append(l); }
  const tray = document.createElement("div");
  tray.className = "grid scroll";
  tray.style.maxHeight = "108px";
  const chip = (value, name, caption, n) => {
    const el = compartment(true);
    el.append(icon(name));
    if (n) amount(el, n);
    named(el, caption);
    el.onclick = () => { if (!crucibles[0]) crucibles[0] = value; else crucibles[1] = value; render(); };
    tray.append(el);
  };
  for (const e of Object.keys(GAME.elements)) chip("element:" + e, "element_" + e, `<span class="name">${GAME.elements[e]}</span>Element, kostet Riss-Energie`);
  for (const m of GAME.materials.filter((x) => state.known.has(x) && available(state, matId(x)) > 0)) chip(m, "mat_" + m, () => itemCaption(matId(m)), available(state, matId(m)));
  body.append(tray);
}
function renderSpecial(body) {
  if (!state.special.length) {
    const none = document.createElement("div");
    none.className = "txt empty-note";
    none.textContent = "Noch nichts gefunden. Schlüssel und Story-Gegenstände kosten hier keinen Slot und gehen nie verloren.";
    body.append(none);
    return;
  }
  const grid = document.createElement("div");
  grid.className = "grid";
  for (const item of state.special) {
    const el = compartment(true);
    el.append(icon("padlock"));
    named(el, `<span class="name">${item}</span>öffnet eine verschlossene Ruinentür`);
    grid.append(el);
  }
  body.append(grid);
}
function renderChest(body) {
  const grid = document.createElement("div");
  grid.className = "grid";
  grid.style.marginTop = "2px";
  state.chest.forEach((slot, i) => { const el = cell(slot); bindSlot(el, "chest", i); grid.append(el); });
  body.append(grid);
}
function word(text, caption, action) {
  const b = document.createElement("button");
  b.className = "word";
  b.textContent = text;
  named(b, caption);
  b.onclick = action;
  return b;
}

const TAB_ICONS = { craft: "work_shape", special: "padlock", chest: "bld_chest" };
function render() {
  hotbarInto($("hud-hotbar"), false);
  $("hud-hotbar").hidden = !$("panel").hidden;
  hotbarInto($("panel-hotbar"), true);
  const bag = $("bag");
  bag.innerHTML = "";
  state.bag.forEach((slot, i) => { const el = cell(slot); bindSlot(el, "bag", i); bag.append(el); });
  $("chest-tab").hidden = !state.chestOpen;
  document.querySelectorAll("#tabs [data-tab]").forEach((b) => {
    b.classList.toggle("on", b.dataset.tab === tab);
    if (!b.firstChild) b.append(icon(TAB_ICONS[b.dataset.tab], 24));
  });
  $("tab-name").textContent = { craft: "Herstellen", special: "Besonderes", chest: "Truhe" }[tab];
  const tools = $("tab-tools");
  tools.innerHTML = "";
  if (tab === "chest") {
    tools.append(word("Einlagern", '<span class="name">Einlagern</span>legt alles hinein, wovon die Truhe schon einen Stapel hat', () => { const n = storeMatching(state); log(n ? `Eingelagert: ${n} Einheiten` : "Nichts Passendes"); render(); }));
    tools.append(word("Sortieren", '<span class="name">Sortieren</span>die Truhe nach Art und Material', () => { sortList(state.chest); render(); }));
  }
  const body = $("tab-body");
  body.innerHTML = "";
  if (tab === "craft") renderCraft(body);
  else if (tab === "special") renderSpecial(body);
  else renderChest(body);
  drawHand();
  const piles = $("piles");
  piles.innerHTML = "";
  const addTake = (label, source, clear) => {
    const b = document.createElement("button");
    b.textContent = label;
    b.onclick = () => {
      const rest = [];
      for (const p of source) { const left = add(state.bag, p.id, p.n); if (left) rest.push({ id: p.id, n: left }); }
      clear(rest);
      log(rest.length ? `${label}: Rest bleibt liegen` : `${label}: alles aufgenommen`);
      render();
    };
    piles.append(b);
  };
  const sum = (l) => l.reduce((a, p) => a + p.n, 0);
  if (state.piles.length) addTake(`Fundhaufen holen (${sum(state.piles)})`, state.piles, (r) => { state.piles = r; });
  if (state.echo.length) addTake(`Echo holen (${sum(state.echo)})`, state.echo, (r) => { state.echo = r; });
  const note = [];
  if (state.piles.length) note.push(`Fundhaufen: ${sum(state.piles)}`);
  if (state.echo.length) note.push(`Echo: ${sum(state.echo)}`);
  $("world-note").textContent = note.join(" · ");
}
function drawHand() {
  const h = $("hand");
  h.innerHTML = "";
  if (hand) { drawItem(h, hand.id); if (hand.n !== 1) amount(h, hand.n); }
}
function moveHand(e) {
  const r = $("screen").getBoundingClientRect();
  $("hand").style.transform = `translate(${Math.round(e.clientX - r.left - 24)}px,${Math.round(e.clientY - r.top - 24)}px)`;
}

// Opens in hard frames, as the artefact panels do (ArtefactPanel.OPEN_SCALE).
function unfold() {
  const panel = $("panel");
  for (let frame = 0; frame < OPEN_FRAMES; frame++) {
    setTimeout(() => { panel.classList.remove("open-0", "open-1", "open-2"); panel.classList.add("open-" + frame); }, frame * FRAME_MS);
  }
  setTimeout(() => panel.classList.remove("open-0", "open-1", "open-2"), OPEN_FRAMES * FRAME_MS);
}
function setOpen(open, nextTab) {
  const was = isOpen();
  if (!open) { returnHand(); state.chestOpen = false; if (tab === "chest") tab = "craft"; $("caption").innerHTML = ""; }
  $("panel").hidden = !open;
  if (open && !was) unfold();
  if (nextTab) tab = nextTab;
  render();
}
const isOpen = () => !$("panel").hidden;

function placeActive() {
  if (state.active === 0) return log("Graben: Ein Gang öffnet sich, der Rohstoff kommt ins Inventar.");
  const id = state.hotbar[state.active - 1];
  const el = () => document.querySelector(`#hud-hotbar [data-index="${state.active - 1}"]`);
  if (!id) return refuse("Platz ist leer", el());
  const costs = kindOf(id) === "mat" ? { [id]: BLOCK_COST } : { [id]: 1 };
  if (kindOf(id) === "mat" && !GAME.buildable.includes(id.split(":")[1])) return refuse("Nicht baubar", el());
  if (!pay(state, costs)) return refuse(kindOf(id) === "mat" ? "Zu wenig " + nameOf(id) : "Nichts davon, erst herstellen", el());
  log(`Gesetzt: ${nameOf(id)}`);
  render();
}
function received(id, n, label) {
  const rest = gain(state, id, n);
  if (n - rest > 0) toast(`+${n - rest} ${nameOf(id)}`, "gain");
  if (rest) toast(`${rest} ${nameOf(id)} im Fundhaufen`);
  log(`${label}: +${n - rest} ${nameOf(id)}` + (rest ? `, ${rest} in den Fundhaufen` : ""));
  render();
}
function pickBlock(id) {
  const m = id.split(":");
  if (m[0] === "mat" && !state.known.has(m[1])) return refuse("Material unbekannt");
  const existing = state.hotbar.indexOf(id);
  if (existing >= 0) { state.active = existing + 1; log(`Pick-Block: ${nameOf(id)} gewählt`); }
  else {
    const at = state.active === 0 ? 0 : state.active - 1;
    state.hotbar[at] = id;
    state.active = at + 1;
    log(`Pick-Block: ${nameOf(id)} auf Platz ${at + 1}`);
  }
  render();
}
const SIM = {
  place: placeActive,
  stroke: () => { const m = state.hotbar[state.active - 1]; const result = stroke(state, m, 40); if (!result.ok) return refuse(result.reason); log(`Lasso: ${result.n} ${nameOf(m)} verbaut, so viel wie da ist`); render(); },
  "pick-stair": () => pickBlock(shapeId("stair", "stone")),
  "pick-door": () => pickBlock("piece:door"),
  "pick-unknown": () => pickBlock("mat:obsidian"),
  "break-stair": () => received(shapeId("stair", "stone"), 1, "Treppe abgebaut"),
  "break-carved": () => received("mat:stone", 1, "Angeschnittene Treppe, Rest"),
  "break-door": () => received("piece:door", 1, "Tür abgebaut"),
  dig: () => received("mat:earth", 400, "Gegraben"),
  tree: () => received("mat:wood", 12, "Baum"),
  undo: () => received("mat:stone", 30, "Ctrl+Z"),
  loot: () => { state.known.add("copper"); received("mat:copper", 5, "Beute"); },
  fish: () => { state.known.add("fish_bone"); state.known.add("scale_water"); received("mat:fish_bone", 1, "Fisch"); received("mat:scale_water", 1, "Fisch"); },
  key: () => { state.special.push("Ruinenschlüssel"); log("Gefunden: Ruinenschlüssel, unter Besonderes"); toast("Ruinenschlüssel"); setOpen(true, "special"); },
  chest: () => { state.chestOpen = true; setOpen(true, "chest"); },
  death: () => { const lost = die(state); log(`Gestorben: ${lost.reduce((a, p) => a + p.n, 0)} Einheiten aus ${lost.length} Stapeln im Echo`); toast("Du erwachst am Kern"); render(); },
  day: () => { const gone = state.piles.length + (state.echo.length ? 1 : 0); state.piles = []; state.echo = []; log(gone ? "Ein Spieltag später: Fundhaufen und Echo sind zerfallen" : "Ein Spieltag später: nichts lag herum"); render(); },
};

// Wiring
document.querySelectorAll("[data-sim]").forEach((b) => { b.onclick = () => SIM[b.dataset.sim](); });
document.querySelectorAll("#tabs [data-tab]").forEach((b) => {
  b.onclick = () => { tab = b.dataset.tab; render(); };
  named(b, `<span class="name">${b.dataset.name}</span>`);
});
document.querySelectorAll("[data-set]").forEach((b) => {
  b.onclick = () => {
    document.body.dataset[b.dataset.set] = b.dataset.value;
    document.querySelectorAll(`[data-set="${b.dataset.set}"]`).forEach((x) => x.classList.toggle("on", x === b));
  };
});
$("opacity").oninput = (e) => {
  document.documentElement.style.setProperty("--glass", e.target.value / 100);
  $("opacity-value").textContent = e.target.value + " %";
};
$("open-inv").onclick = () => setOpen(!isOpen());
$("sort").onclick = () => { sortList(state.bag); render(); };
named($("sort"), '<span class="name">Sortieren</span>das Inventar nach Art und Material');
$("reset").onclick = () => { state = emptyState(); hand = null; crucibles = [null, null]; tab = "craft"; $("on-plot").checked = true; $("log").innerHTML = ""; setOpen(false); };
$("on-plot").onchange = (e) => { state.onPlot = e.target.checked; render(); };
document.addEventListener("pointerup", () => { pressedOn = null; });
$("screen").addEventListener("pointermove", moveHand);
$("screen").addEventListener("contextmenu", (e) => e.preventDefault());
document.addEventListener("keydown", (e) => {
  if (e.key === "i" || e.key === "I") setOpen(!isOpen());
  else if (e.key === "Escape") setOpen(false);
  else if (/^[1-8]$/.test(e.key)) { state.active = Number(e.key); render(); }
  else if (e.key === "e" || e.key === "E") SIM.chest();
});
$("screen").addEventListener("wheel", (e) => {
  if (isOpen()) return;
  e.preventDefault();
  state.active = (state.active + (e.deltaY > 0 ? 1 : -1) + HOTBAR_SIZE + 1) % (HOTBAR_SIZE + 1);
  render();
}, { passive: false });
render();
log("Tipp: Inventar öffnen (I), Truhe öffnen (E), dann 400 Erde graben und sterben.");
