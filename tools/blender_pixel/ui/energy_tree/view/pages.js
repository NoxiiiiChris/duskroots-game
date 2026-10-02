// Shared page drawing of the energy tree: texts, the element style, the codex card (a port of
// page_kit.card_frame / title), roots as cracks, node tiles with their painted icons.
// A page function draws into a spread surface (two pages side by side) and returns the hit
// areas of what it drew; `view` carries the presentation state (language, tick, hover, …).
'use strict';

const P = D.page, C = D.colours;
const SPREAD_W = 2 * P.w;
const DOT_STEP = 3;          // dotted leads and guides: one pixel every DOT_STEP
const CRACK_WANDER = 2;      // largest sideways step of a crack's middle (px)
const GROW_TICKS = 4;        // a new root grows over this many ticks
const FLASH_TICKS = 2;       // a freshly taken node stays white-hot this long
const PULSE_GAP = 14;        // dark stretch between two energy pulses on a root (px)
const TILE = 13;             // half size of a node tile (27 px), its icon D.icon.size
const KEYSTONE_GROW = 2;     // bronze frame round a keystone
const SEAM_HALF = 15;        // a seam's diamond
const SEAM_ICON = 11;        // icon pixels inside the diamond: |dx| + |dy| <= SEAM_ICON
const PIP = {w: 3, h: 2, gap: 1};
const BRACKET = {gap: 3, arm: 4};
const AURA = 0.45;           // a taken tile's background: this far from the dark track to the element's deep tone
const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];
const ICON_HALF = D.page.icon >> 1;   // an element mark or branch glyph round its middle

const T = (value, view) => value[view.lang];
const ui = (key, view, fields = {}) => T(D.tree.strings[key], view).replace(/\{(\w+)\}/g, (_, k) => fields[k]);
const lift = (c, by) => c.map(v => Math.min(255, v + by));

// Colours of the tree for the player's element (tones of its C+ ramp).
function style(element) {
  const [line, deep, shadow, base, light] = Colour.ramp(D.elements[element]);
  return {element, line, deep, shadow, base, light, hot: Colour.mix(light, [255, 255, 255], D.icon.hotMix)};
}

// Tone -> colour of an icon for a node state: the state's tone table (icon_kit.state_tones)
// over the element's ramp and the neutral ramp (icon_kit.tone_colours).
function iconColours(st, state) {
  const colour = {};
  [st.line, st.deep, st.shadow, st.base, st.light, st.hot].forEach((c, k) => { colour[D.icon.energyTones[k]] = c; });
  D.icon.neutral.forEach((c, k) => { colour[D.icon.neutralTones[k]] = c; });
  return Object.fromEntries(Object.entries(D.icon.stateTones[state]).map(([tone, shown]) => [tone, colour[shown]]));
}

function cardFrame(s, ox) {
  const [x0, y0, x1, y1] = [P.card[0] + ox, P.card[1], P.card[2] + ox, P.card[3]];
  s.rect(x0 + 1, y0, x1 - 2, y1 - 1, C.outline); s.rect(x0, y0 + 1, x1 - 1, y1 - 2, C.outline);
  s.rect(x0 + 1, y0 + 1, x1 - 2, y1 - 2, C.border);
  s.line([x0 + 2, y0 + 1], [x1 - 3, y0 + 1], C.bevel); s.line([x0 + 1, y0 + 2], [x0 + 1, y1 - 3], C.bevel);
  s.rect(x0 + 3, y0 + 3, x1 - 4, y1 - 4, C.inner);
}

// Title bar with the element mark; returns the first free row.
function cardTitle(s, ox, text, element) {
  const x0 = P.card[0] + ox, x1 = P.card[2] + ox, ty = P.card[1] + P.inset;
  s.rect(x0 + P.inset, ty, x1 - P.inset - 1, ty + P.titleH - 1, C.border);
  label(s, x0 + P.inset + 4, ty + 1, text, C.text);
  elementIcon(s, x1 - P.inset - 10, ty + 4, element, D.elements[element], lift(D.elements[element], P.iconLift));
  return ty + P.titleH + 2;
}

function label(s, x, y, text, c) { Font.draw(s, x, y + P.textDy, text, c); }

function elementIcon(s, x, y, element, colour, light) { s.stamp(x, y, D.elementIcons[element], {X: colour, o: light}); }

// The pixels of a root from a to b: its middle wanders sideways (stable per salt).
function crackPath(a, b, salt) {
  const len = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
  const step = (noise(a[0] + b[0], a[1] + b[1], salt) - 0.5) * 2 * Math.min(CRACK_WANDER, len / 8);
  const mid = [Math.round((a[0] + b[0]) / 2 - (b[1] - a[1]) / len * step), Math.round((a[1] + b[1]) / 2 + (b[0] - a[0]) / len * step)];
  return Surface.path(a, mid).concat(Surface.path(mid, b).slice(1));
}

// A grown root: glowing, optionally with a dark rim (three pixels wide), growing while its
// node is fresh, with an energy pulse running outward.
function drawRoot(s, a, b, node, st, view, wide) {
  const path = crackPath(a, b, firstBranch(node));
  const age = view.tick - (view.growth[node.id] ?? -GROW_TICKS);
  const shown = path.slice(0, Math.ceil(path.length * Math.min(1, (age + 1) / GROW_TICKS)));
  if (wide) for (const [x, y] of shown) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) s.px(x + dx, y + dy, st.deep);
  s.lit(() => {
    for (const [x, y] of shown) s.px(x, y, wide ? st.light : st.base);
    const pulse = (view.tick + Math.floor(noise(a[0], b[1], 7) * PULSE_GAP)) % (path.length + PULSE_GAP);
    if (pulse < shown.length) s.px(shown[pulse][0], shown[pulse][1], st.hot);
  });
}

// Colour of a lead (no root yet): the element's where the next point can follow it.
function leadColour(state, node, parent, st) {
  return Rules.nodeState(state, node.id) === Rules.OPEN && Rules.rank(state, parent) ? st.shadow : C.lead;
}

// Every node's connections to its parents: dotted leads first, the grown roots over them.
// from(node, parent) and at(node) give the two ends on the page.
function drawEdges(s, edges, from, at, state, st, view, wide) {
  for (const [node, parent] of edges) if (!Rules.grown(state, node.id, parent)) s.dotted(from(node, parent), at(node), leadColour(state, node, parent, st), DOT_STEP);
  for (const [node, parent] of edges) if (Rules.grown(state, node.id, parent)) drawRoot(s, from(node, parent), at(node), node, st, view, wide);
}

function firstBranch(node) { return node.kind === 'seam' ? node.branches[0] : node.branch; }
function isHover(view, kind, key, value) { return view.hover !== null && view.hover.kind === kind && view.hover[key] === value; }

function fresh(node, view) { return view.tick - (view.growth[node.id] ?? -FLASH_TICKS) < FLASH_TICKS; }

function pipsWidth(node) { return node.ranks * PIP.w + (node.ranks - 1) * PIP.gap; }

function rankPips(s, cx, y, node, state, st) {
  let x = cx - (pipsWidth(node) >> 1);
  for (let k = 0; k < node.ranks; k++, x += PIP.w + PIP.gap) s.rect(x, y, x + PIP.w - 1, y + PIP.h - 1, k < Rules.rank(state, node.id) ? st.base : C.border);
}

function brackets(s, cx, cy, half, c) {
  const h = half + BRACKET.gap;
  for (const sx of [-1, 1]) for (const sy of [-1, 1]) {
    s.line([cx + sx * h, cy + sy * h], [cx + sx * (h - BRACKET.arm), cy + sy * h], c);
    s.line([cx + sx * h, cy + sy * h], [cx + sx * h, cy + sy * (h - BRACKET.arm)], c);
  }
}

function tileHalf(node) { return node.kind === 'seam' ? SEAM_HALF : TILE + (node.kind === 'keystone' ? KEYSTONE_GROW : 0); }

// A node as a framed painted icon: square, keystone (bronze frame) or seam (diamond).
function drawTile(s, cx, cy, node, state, st, view) {
  const ns = Rules.nodeState(state, node.id), taken = ns === Rules.TAKEN;
  const frame = taken ? st.base : ns === Rules.OPEN ? st.shadow : C.border;
  const bevel = taken ? st.light : ns === Rules.OPEN ? st.base : C.bevel;
  const back = taken ? Colour.mix(C.track, st.deep, AURA) : C.track;
  const icon = D.icons[node.id], colours = iconColours(st, ns), size = D.icon.size, half = size >> 1;
  if (fresh(node, view)) for (const t of '456') colours[t] = st.hot;
  if (node.kind === 'seam') {
    s.diamond(cx, cy, SEAM_HALF, C.outline);
    if (taken) s.lit(() => s.diamond(cx, cy, SEAM_HALF - 1, frame)); else s.diamond(cx, cy, SEAM_HALF - 1, frame);
    s.line([cx - SEAM_HALF + 2, cy - 1], [cx - 1, cy - SEAM_HALF + 2], bevel);
    s.diamond(cx, cy, SEAM_HALF - 3, back);
  } else {
    if (node.kind === 'keystone') {
      const k = TILE + KEYSTONE_GROW;
      s.rect(cx - k, cy - k, cx + k, cy + k, C.outline);
      s.frame(cx - k + 1, cy - k + 1, cx + k - 1, cy + k - 1, C.bronze);
      for (const sx of [-1, 1]) for (const sy of [-1, 1]) s.rect(cx + sx * (k - 1) - (sx > 0 ? 2 : 0), cy + sy * (k - 1) - (sy > 0 ? 2 : 0),
        cx + sx * (k - 1) + (sx < 0 ? 2 : 0), cy + sy * (k - 1) + (sy < 0 ? 2 : 0), C.bronzeLight);
    }
    s.rect(cx - TILE, cy - TILE, cx + TILE, cy + TILE, C.outline);
    if (taken) s.lit(() => s.frame(cx - TILE + 1, cy - TILE + 1, cx + TILE - 1, cy + TILE - 1, frame));
    else s.frame(cx - TILE + 1, cy - TILE + 1, cx + TILE - 1, cy + TILE - 1, frame);
    s.line([cx - TILE + 1, cy - TILE + 1], [cx + TILE - 2, cy - TILE + 1], bevel);
    s.line([cx - TILE + 1, cy - TILE + 1], [cx - TILE + 1, cy + TILE - 2], bevel);
    s.rect(cx - TILE + 2, cy - TILE + 2, cx + TILE - 2, cy + TILE - 2, back);
  }
  if (!icon) Font.draw(s, cx - 2, cy - 3, '?', C.dim);
  else icon.forEach((row, j) => {
    for (let i = 0; i < size; i++) {
      const tone = row[i];
      if (tone === '.' || (node.kind === 'seam' && Math.abs(i - half) + Math.abs(j - half) > SEAM_ICON)) continue;
      s.glowing = taken && (tone === '5' || tone === '6');
      s.px(cx - half + i, cy - half + j, colours[tone]);
    }
    s.glowing = false;
  });
}

// The ring round the core with its lens studs, and the core with the element's mark.
// turn: ring position in branch steps (fractional while the ring turns).
function drawRingAndCore(s, cx, cy, ring, rotation, turn, st) {
  const n = D.tree.branches.length, sector = 360 / n;
  s.disc(cx, cy, ring + 1, C.bronzeDark); s.disc(cx, cy, ring, C.bronze); s.disc(cx, cy, ring - 2, C.bronzeDark);
  s.disc(cx, cy, ring - 3, C.outline); s.circle(cx, cy, ring - 3, st.deep);
  for (let k = 0; k < n; k++) { const [x, y] = polar(cx, cy, ring - 1, rotation + (k + turn + 0.5) * sector); s.px(x, y, C.bronzeDark); }
  D.tree.lenses.forEach(lens => {
    const [x, y] = polar(cx, cy, ring + 1, rotation + ((lens === null ? D.tree.lensGap : lens) + turn) * sector);
    s.disc(x, y, 2, lens === null ? C.bronzeDark : C.bronzeLight);
    if (lens === null) s.disc(x, y, 1, C.outline); else s.lit(() => s.disc(x, y, 1, st.hot));
  });
  s.lit(() => elementIcon(s, cx - ICON_HALF, cy - ICON_HALF, st.element, st.base, st.hot));
}

// Angle in degrees, clockwise from straight up.
function polar(cx, cy, r, angle) {
  const a = angle * Math.PI / 180;
  return [Math.round(cx + r * Math.sin(a)), Math.round(cy - r * Math.cos(a))];
}

function ringTurn(state, view) {
  if (!view.ringAnim) return state.ringTurn;
  const t = Math.min(1, (view.tick - view.ringAnim.t0 + 1) / view.ringAnim.ticks);
  return view.ringAnim.from + (view.ringAnim.to - view.ringAnim.from) * t;
}
