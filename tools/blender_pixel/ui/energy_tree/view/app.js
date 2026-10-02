// The prototype: the tree's pages mapped into the open Dämmerkodex (every book pixel takes
// its page texel through the frame's UV map and tone, as review.py's composite() does), the
// book's idle and page-turn clips, pointer and key input, the side panel.
'use strict';

const TICK_MS = 100;            // presentation tick: root growth, pulses, the ring, page turns
const RING_TICKS = 3;           // the ring turns one step over this many ticks
const TURN = {fwd: 'turn_fwd', back: 'turn_back'}, REST = 'idle';
const ZOOMS = [2, 3], POINT_GIFT = 3;
const LOADERS = 4;
const ALPHA_MIN = 128;          // a page texel below this alpha leaves the book's own pixel
const SLOT_MASK = (1 << D.book.slotBits) - 1;
const FRAME_LAYERS = ['frame', 'uv', 'tabs', 'glow'];
const OLD = {left_old: 0, right_old: P.w}, NEW = {left_new: 0, right_new: P.w}, OPEN_PAGES = {left: 0, right: P.w};

const state = Rules.start(D.tree.progress, D.playerElement);
const view = {lang: D.languages[0], tick: 0, spread: 0, turn: null, hover: null, selected: {}, growth: {}, ringAnim: null,
              zoom: ZOOMS[0], glow: true};
const frames = {};              // clip -> [{frame, uv, tabs, glow}] as ImageData
const canvas = document.getElementById('view'), glowCanvas = document.getElementById('glow');
let shown = null;               // what the last draw put on screen: {clip, index, hits}

function loadImage(url) {
  return new Promise((ok, bad) => {
    const im = new Image();
    im.onload = () => { const c = document.createElement('canvas'); c.width = im.width; c.height = im.height;
      const x = c.getContext('2d'); x.drawImage(im, 0, 0); ok(x.getImageData(0, 0, im.width, im.height)); };
    im.onerror = () => bad(url); im.src = url;
  });
}

// A few images at a time: the review server (python http.server) drops a burst of connections.
async function preload() {
  const jobs = [];
  for (const [clip, meta] of Object.entries(D.book.clips)) {
    frames[clip] = [];
    for (let i = 0; i < meta.frames; i++) {
      frames[clip][i] = {};
      for (const kind of FRAME_LAYERS) jobs.push([`frames/${clip}/${kind}_${String(i).padStart(3, '0')}.png`, frames[clip][i], kind]);
    }
  }
  const worker = async () => { for (let job; (job = jobs.pop()); ) job[1][job[2]] = await loadImage(job[0]); };
  await Promise.all(Array.from({length: LOADERS}, worker));
}

// Spread 0 is the overview, spread 1 + k the branch k.
const SPREADS = 1 + D.tree.branches.length;
function drawSpread(spread) {
  const s = new Surface(SPREAD_W, P.h);
  return {surface: s, hits: spread === 0 ? drawOverview(s, state, view) : drawBranch(s, spread - 1, state, view)};
}

// A chapter tab shows on one side only: the left block for the chapters up to the tree's.
function tabHidden(value) {
  const tab = value - 1, n = D.book.chapters;
  return tab >= 0 && !(tab >= n ? tab - n < D.book.tabsLeft : tab >= D.book.tabsLeft);
}

// pages: slot role -> {surface, ox} (the page a role shows and its left edge on the spread surface)
function composite(clip, index, pages) {
  const f = frames[clip][index], uv = f.uv.data, tabs = f.tabs.data, roles = D.book.clips[clip].slot_roles;
  const out = new ImageData(new Uint8ClampedArray(f.frame.data), f.frame.width, f.frame.height);
  const glow = new ImageData(new Uint8ClampedArray(f.glow.data), f.glow.width, f.glow.height);
  const o = out.data, g = glow.data;
  for (let p = 0; p < uv.length; p += 4) {
    if (tabHidden(tabs[p])) { o[p + 3] = 0; g[p] = g[p + 1] = g[p + 2] = 0; }
    if (!uv[p + 3]) continue;
    const page = pages[roles[uv[p + 2] & SLOT_MASK]];
    if (!page) continue;
    const t = uv[p + 1] * page.surface.w + page.ox + uv[p], k = t * 4, px = page.surface.rgba;
    if (px[k + 3] < ALPHA_MIN) continue;
    const c = Colour.ramp([px[k], px[k + 1], px[k + 2]])[uv[p + 2] >> D.book.slotBits];   // tone index + 1 = ramp index
    o[p] = c[0]; o[p + 1] = c[1]; o[p + 2] = c[2]; o[p + 3] = 255;
    if (page.surface.glow[t]) { g[p] = c[0]; g[p + 1] = c[1]; g[p + 2] = c[2]; } else g[p] = g[p + 1] = g[p + 2] = 0;
  }
  return {out, glow};
}

function draw() {
  let clip, index, pages = {}, hits = [];
  if (view.turn) {
    clip = view.turn.clip; index = view.turn.frame;
    const from = drawSpread(view.spread).surface, to = drawSpread(view.turn.to).surface;
    for (const [role, ox] of Object.entries(OLD)) pages[role] = {surface: from, ox};
    for (const [role, ox] of Object.entries(NEW)) pages[role] = {surface: to, ox};
  } else {
    clip = REST;
    const durations = D.book.clips[REST].durations_ms, loop = durations.reduce((a, b) => a + b, 0);
    let t = (view.tick * TICK_MS) % loop; index = 0;
    while (t >= durations[index]) t -= durations[index++];
    const spread = drawSpread(view.spread);
    hits = spread.hits;
    for (const [role, ox] of Object.entries(OPEN_PAGES)) pages[role] = {surface: spread.surface, ox};
  }
  const {out, glow} = composite(clip, index, pages);
  for (const [c, data] of [[canvas, out], [glowCanvas, glow]]) {
    if (c.width !== out.width || c.height !== out.height) { c.width = out.width; c.height = out.height; }
    c.getContext('2d').putImageData(data, 0, 0);
    c.style.width = out.width * view.zoom + 'px'; c.style.height = out.height * view.zoom + 'px';
  }
  shown = {clip, index, hits};
  status();
}

function tick() {
  view.tick++;
  if (view.ringAnim && view.tick - view.ringAnim.t0 >= view.ringAnim.ticks) view.ringAnim = null;
  if (view.turn && ++view.turn.frame >= D.book.clips[view.turn.clip].frames) {
    view.spread = view.turn.to; view.turn = null; view.hover = null;
    panel();
  }
  draw();
}

// ---- intents -------------------------------------------------------------------------------------

function goTo(spread) {
  spread = (spread % SPREADS + SPREADS) % SPREADS;
  if (view.turn || spread === view.spread) return;
  view.turn = {clip: spread > view.spread ? TURN.fwd : TURN.back, frame: 0, to: spread};
  view.hover = null;
  draw();   // the turn's first frame shows at once, whatever started it
}
function take(id) {
  if (Rules.take(state, id) && Rules.rank(state, id) === 1) view.growth[id] = view.tick;
}
function turnRing(dir) {
  if (view.ringAnim) return;
  view.ringAnim = {from: state.ringTurn, to: state.ringTurn + dir, t0: view.tick, ticks: RING_TICKS};
  Rules.turnRing(state, dir);
}
// On a branch page a click picks a node; a click on the picked one spends a point.
function select(id) {
  const bi = view.spread - 1;
  if (selectedNode(bi, view).id === id) return take(id);
  const node = D.tree.nodes[id];
  for (const b of node.kind === 'seam' ? node.branches : [bi]) view.selected[b] = id;
}
function reset() {
  Object.assign(state, Rules.start(D.tree.progress, state.element));
  view.growth = {}; view.ringAnim = null;
}
function act(hit, alt) {
  if (hit.kind === 'node') return alt ? Rules.refund(state, hit.id) : view.spread === 0 ? take(hit.id) : select(hit.id);
  if (hit.kind === 'take') return alt ? Rules.refund(state, hit.id) : take(hit.id);
  if (hit.kind === 'branch') return goTo(1 + hit.branch);
  if (hit.kind === 'overview') return goTo(0);
  if (hit.kind === 'ring') return turnRing(hit.dir);
}

// ---- input ---------------------------------------------------------------------------------------

// The thing under a pointer event: canvas pixel -> page texel through the shown frame's UV map.
// A hit is a disc (x, y, r), a box (x0..y1) or has its own test(x, y).
function hitAt(event) {
  if (!shown || view.turn) return null;
  const box = canvas.getBoundingClientRect(), f = frames[shown.clip][shown.index].uv;
  const x = Math.floor((event.clientX - box.left) / view.zoom), y = Math.floor((event.clientY - box.top) / view.zoom);
  if (x < 0 || y < 0 || x >= f.width || y >= f.height) return null;
  const p = (y * f.width + x) * 4, ox = OPEN_PAGES[D.book.clips[shown.clip].slot_roles[f.data[p + 2] & SLOT_MASK]];
  if (!f.data[p + 3] || ox === undefined) return null;
  const sx = ox + f.data[p], sy = f.data[p + 1];
  return shown.hits.find(h => h.test ? h.test(sx, sy) : h.r !== undefined ? Math.hypot(sx - h.x, sy - h.y) <= h.r
    : sx >= h.x0 && sx <= h.x1 && sy >= h.y0 && sy <= h.y1) || null;
}
// What a hit stands for, whatever its shape (a branch has a glyph and a name).
const hitKey = h => h ? [h.kind, h.id, h.branch, h.dir, h.ancient].join('/') : '';
canvas.addEventListener('mousemove', e => {
  const hit = hitAt(e);
  canvas.style.cursor = hit ? 'pointer' : 'default';
  if (hitKey(hit) !== hitKey(view.hover)) { view.hover = hit; draw(); }
});
canvas.addEventListener('mouseleave', () => { view.hover = null; });
canvas.addEventListener('click', e => { const hit = hitAt(e); if (hit) { act(hit, e.shiftKey); draw(); } });
canvas.addEventListener('contextmenu', e => { e.preventDefault(); const hit = hitAt(e); if (hit) { act(hit, true); draw(); } });
const KEYS = {arrowright: () => goTo(view.spread + 1), arrowleft: () => goTo(view.spread - 1), escape: () => goTo(0),
              q: () => turnRing(-1), e: () => turnRing(1)};
document.addEventListener('keydown', e => {
  if (e.metaKey || e.ctrlKey || e.altKey) return;
  const key = e.key.toLowerCase();
  if (KEYS[key]) { e.preventDefault(); KEYS[key](); }
  else if (/^\d$/.test(key) && Number(key) < SPREADS) goTo(Number(key));
});

// ---- side panel ----------------------------------------------------------------------------------

function button(parent, text, on, active) {
  const b = document.createElement('button');
  b.textContent = text; b.onclick = () => { on(); panel(); draw(); };
  if (active) b.classList.add('on');
  document.getElementById(parent).appendChild(b);
}
function panel() {
  for (const id of ['elements', 'langs', 'pages', 'tools', 'zoom']) document.getElementById(id).innerHTML = '';
  for (const element of Object.keys(D.elements)) button('elements', D.elementNames[element][view.lang], () => Rules.setElement(state, element), state.element === element);
  for (const lang of D.languages) button('langs', lang.toUpperCase(), () => { view.lang = lang; }, view.lang === lang);
  button('pages', '0 ' + D.tree.title[view.lang], () => goTo(0), view.spread === 0);
  D.tree.branches.forEach((b, k) => button('pages', `${k + 1} ${b.name[view.lang]}`, () => goTo(1 + k), view.spread === 1 + k));
  button('tools', `+${POINT_GIFT}`, () => Rules.grant(state, POINT_GIFT));
  button('tools', 'Reset', reset);
  button('tools', 'Glow', () => { view.glow = !view.glow; document.getElementById('wrap').classList.toggle('glow', view.glow); }, view.glow);
  for (const z of ZOOMS) button('zoom', z + '×', () => { view.zoom = z; }, view.zoom === z);
}
function status() {
  const lenses = Rules.lensBranches(state).map(b => D.tree.branches[b].name[view.lang]).join(', ');
  document.getElementById('status').textContent =
    `${D.elementNames[state.element][view.lang]} · ${state.free} / ${state.free + Rules.spent(state)} · ${lenses}`;
}

const loading = document.getElementById('load');
preload().then(() => {
  loading.remove();
  document.getElementById('wrap').classList.toggle('glow', view.glow);
  panel(); draw(); setInterval(tick, TICK_MS);
}).catch(url => { loading.textContent = loading.dataset.missing + url; });
