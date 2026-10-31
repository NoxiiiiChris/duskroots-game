// The concept's rules, apart from the page: every decision of the question rounds lives here.
const BAG_SIZE = 24, CHEST_SIZE = 24, HOTBAR_SIZE = 8;
const STACK = { mat: 999, shape: 99, piece: 20, furn: 20 };
const SHAPE_COST = { half: 1, stair: 2, slope: 2 };
const SHAPE_NAMES = { half: "Halber Block", stair: "Treppe", slope: "Schräge" };
const BLOCK_COST = 2, ECHO_SHARE = 0.1, GRAVE_DAYS = 1;

const kindOf = (id) => id.split(":")[0];
const stackOf = (id) => STACK[kindOf(id)];
const matId = (m) => "mat:" + m;
const shapeId = (form, m) => `shape:${form}:${m}`;

function nameOf(id) {
  const [kind, a, b] = id.split(":");
  if (kind === "mat") return GAME.names[a] || a;
  if (kind === "shape") return `${GAME.names[b] || b} · ${SHAPE_NAMES[a]}`;
  if (kind === "piece") return GAME.pieceNames[a] || a;
  return GAME.furnNames[a] || a;
}

function emptyState() {
  const s = {
    bag: new Array(BAG_SIZE).fill(null), chest: new Array(CHEST_SIZE).fill(null),
    hotbar: new Array(HOTBAR_SIZE).fill(null), active: 1, special: [], piles: [], echo: [],
    onPlot: true, chestOpen: false, known: new Set(), learned: new Set(),
  };
  // A start for clicking; "active" 0 is the fixed Graben place before the eight.
  for (const [id, n] of [["mat:stone", 240], ["mat:earth", 120], ["mat:wood", 80], ["mat:planks", 64], ["mat:glass", 22], ["mat:essence", 12], ["mat:fibre", 18], ["mat:sand", 45], [shapeId("stair", "stone"), 12], ["piece:door", 2], ["furn:chair", 3]]) add(s.bag, id, n);
  for (const [id, n] of [["mat:stone", 400], ["mat:clay", 30], ["piece:window", 4]]) add(s.chest, id, n);
  for (const m of ["earth", "stone", "sand", "wood", "water", "planks", "glass", "clay", "essence", "fibre", "brick"]) s.known.add(m);
  s.learned = new Set(["planks", "glass", "brick"]);
  s.hotbar = ["mat:stone", shapeId("stair", "stone"), "piece:door", null, null, null, null, null];
  return s;
}

// Adds to a slot list, filling stacks first; returns what did not fit.
function add(list, id, n) {
  const limit = stackOf(id);
  for (let i = 0; i < list.length && n > 0; i++) {
    const slot = list[i];
    if (slot && slot.id === id && slot.n < limit) { const take = Math.min(limit - slot.n, n); slot.n += take; n -= take; }
  }
  for (let i = 0; i < list.length && n > 0; i++) {
    if (!list[i]) { const take = Math.min(limit, n); list[i] = { id, n: take }; n -= take; }
  }
  return n;
}
const count = (list, id) => list.reduce((sum, slot) => sum + (slot && slot.id === id ? slot.n : 0), 0);
function take(list, id, n) {
  for (let i = list.length - 1; i >= 0 && n > 0; i--) {
    const slot = list[i];
    if (slot && slot.id === id) { const t = Math.min(slot.n, n); slot.n -= t; n -= t; if (slot.n === 0) list[i] = null; }
  }
  return n;
}
// The hotbar's number and every payment: the bag first, then the plot's chest.
const available = (s, id) => count(s.bag, id) + (s.onPlot ? count(s.chest, id) : 0);
function pay(s, costs) {
  for (const [id, n] of Object.entries(costs)) if (available(s, id) < n) return false;
  for (const [id, n] of Object.entries(costs)) { const rest = take(s.bag, id, n); if (rest > 0) take(s.chest, id, rest); }
  return true;
}
// A lasso stroke builds raw material only, as much as there is.
function stroke(s, id, want) {
  if (!id || kindOf(id) !== "mat") return { ok: false, reason: "Lasso braucht einen Rohstoff" };
  if (!GAME.buildable.includes(id.split(":")[1])) return { ok: false, reason: "Nicht baubar" };
  const n = Math.min(want, available(s, id));
  if (!n) return { ok: false, reason: "Zu wenig " + nameOf(id) };
  pay(s, { [id]: n });
  return { ok: true, n };
}
// Whatever does not fit goes to the pile at the spot.
function gain(s, id, n) {
  const rest = add(s.bag, id, n);
  if (rest > 0) { const pile = s.piles.find((p) => p.id === id); if (pile) pile.n += rest; else s.piles.push({ id, n: rest }); }
  return rest;
}

function costOf(id) {
  const [kind, a, b] = id.split(":");
  if (kind === "shape") return { [matId(b)]: SHAPE_COST[a] };
  const table = kind === "piece" ? GAME.pieces[a] : GAME.furniture[a];
  return Object.fromEntries(Object.entries(table).map(([m, n]) => [matId(m), n]));
}
// All or nothing on copies: a refused craft changes nothing.
function craft(s, id) {
  const costs = costOf(id);
  for (const [cost, n] of Object.entries(costs)) if (available(s, cost) < n) return { ok: false, reason: "Es fehlt " + nameOf(cost) };
  const bag = s.bag.map((slot) => (slot ? { ...slot } : null)), chest = s.chest.map((slot) => (slot ? { ...slot } : null));
  const trial = { ...s, bag, chest };
  pay(trial, costs);
  if (add(bag, id, 1) > 0) return { ok: false, reason: "Kein Platz im Inventar" };
  s.bag = bag; s.chest = chest;
  return { ok: true };
}

function fuse(s, a, b) {
  const pair = [a, b].sort().join("+");
  const recipe = GAME.recipes.find((r) => [...r.pair].sort().join("+") === pair);
  if (!recipe) return { ok: false, reason: "Daraus entsteht nichts" };
  const costs = Object.fromEntries(Object.entries(recipe.amounts).map(([m, n]) => [matId(m), n]));
  for (const [cost, n] of Object.entries(costs)) if (available(s, cost) < n) return { ok: false, reason: "Es fehlt " + nameOf(cost) };
  const bag = s.bag.map((slot) => (slot ? { ...slot } : null)), chest = s.chest.map((slot) => (slot ? { ...slot } : null));
  pay({ ...s, bag, chest }, costs);
  if (add(bag, matId(recipe.result), recipe.yield) > 0) return { ok: false, reason: "Kein Platz im Inventar" };
  s.bag = bag; s.chest = chest; s.known.add(recipe.result);
  const first = !s.learned.has(recipe.id);
  s.learned.add(recipe.id);
  return { ok: true, result: recipe.result, n: recipe.yield, first };
}

// 10 % of every stack, rounded down, stays as the echo; the hotbar and the special items stay.
function die(s) {
  const lost = [];
  s.bag.forEach((slot, i) => {
    if (!slot) return;
    const n = Math.floor(slot.n * ECHO_SHARE);
    if (n > 0) { lost.push({ id: slot.id, n }); slot.n -= n; }
    if (slot.n === 0) s.bag[i] = null;
  });
  s.echo = lost;
  return lost;
}

const ORDER = { mat: 0, shape: 1, piece: 2, furn: 3 };
function sortList(list) {
  const all = {};
  for (const slot of list) if (slot) all[slot.id] = (all[slot.id] || 0) + slot.n;
  const ids = Object.keys(all).sort((x, y) => ORDER[kindOf(x)] - ORDER[kindOf(y)] || nameOf(x).localeCompare(nameOf(y), "de"));
  list.fill(null);
  for (const id of ids) add(list, id, all[id]);
}
// Moves what the chest already holds a stack of; the rest of the bag stays.
function storeMatching(s) {
  let moved = 0;
  for (let i = 0; i < s.bag.length; i++) {
    const slot = s.bag[i];
    if (!slot || !s.chest.some((c) => c && c.id === slot.id)) continue;
    const rest = add(s.chest, slot.id, slot.n);
    moved += slot.n - rest;
    if (rest === 0) s.bag[i] = null; else slot.n = rest;
  }
  return moved;
}
