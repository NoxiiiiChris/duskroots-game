// Shared page drawing of the Riftweave: texts, the element style, the codex card (a port of
// page_kit.card_frame / title), roots as cracks, framed painted icons, tabs, text blocks and
// buttons. A page function draws into a spread surface (two pages side by side) and returns
// the hit areas of what it drew; `view` carries the presentation state (language, tick, …).
'use strict';

const P = D.page, C = D.colours;
const SPREAD_W = 2 * P.w;
const DOT_STEP = 3;          // dotted leads and guides: one pixel every DOT_STEP
const CRACK_WANDER = 2;      // largest sideways step of a crack's middle (px)
const GROW_TICKS = 4;        // a new root grows over this many ticks
const FLASH_TICKS = 2;       // a freshly taken node stays white-hot this long
const PULSE_GAP = 14;        // dark stretch between two energy pulses on a root (px)
const TILE = 13;             // half size of an icon tile (27 px), its icon D.icon.size
const KEYSTONE_GROW = 2;     // bronze frame round a keystone
const SEAM_HALF = 15;        // a seam's diamond
const SEAM_ICON = 11;        // icon pixels inside the diamond: |dx| + |dy| <= SEAM_ICON
const PIP = {w: 3, h: 2, gap: 1};
const BRACKET = {gap: 3, arm: 4};
const AURA = 0.45;           // a taken tile's background: this far from the dark track to the element's deep tone
const GUIDE_LIFT = 16;       // guide dots: lifted from their background
const TAB = {h: 11, pad: 3, gap: 1};
const BLOCK = {indent: 3, gap: 4};   // a text panel: text inset, space above and below the lines
const BUTTON = {h: 13, pad: 5};
const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];
const ICON_HALF = D.page.icon >> 1;   // an element mark or glyph round its middle

const T = (value, view) => value[view.lang];
const ui = (key, view, fields = {}) => T(D.tree.strings[key], view).replace(/\{(\w+)\}/g, (_, k) => fields[k]);
const lift = (c, by) => c.map(v => Math.min(255, v + by));

// Colours of the tree for the player's element (tones of its C+ ramp).
function style(element) {
  const [line, deep, shadow, base, light] = Colour.ramp(D.elements[element]);
  return {element, line, deep, shadow, base, light, hot: Colour.mix(light, [255, 255, 255], D.icon.hotMix)};
}

// Tone -> colour of an icon for a state: the state's tone table (icon_kit.state_tones) over the
// element's ramp and the neutral ramp; sealed looks like the kit's dormant, and something no
// root reaches yet (dormant) is only a silhouette.
function iconColours(st, state) {
  if (state === Rules.DORMANT) return Object.fromEntries(Object.keys(D.icon.stateTones.dormant).map(tone => [tone, C.border]));
  const colour = {};
  [st.line, st.deep, st.shadow, st.base, st.light, st.hot].forEach((c, k) => { colour[D.icon.energyTones[k]] = c; });
  D.icon.neutral.forEach((c, k) => { colour[D.icon.neutralTones[k]] = c; });
  const tones = D.icon.stateTones[state === Rules.SEALED ? 'dormant' : state];
  return Object.fromEntries(Object.entries(tones).map(([tone, shown]) => [tone, colour[shown]]));
}

function cardFrame(s, ox) {
  const [x0, y0, x1, y1] = [P.card[0] + ox, P.card[1], P.card[2] + ox, P.card[3]];
  s.rect(x0 + 1, y0, x1 - 2, y1 - 1, C.outline); s.rect(x0, y0 + 1, x1 - 1, y1 - 2, C.outline);
  s.rect(x0 + 1, y0 + 1, x1 - 2, y1 - 2, C.border);
  s.line([x0 + 2, y0 + 1], [x1 - 3, y0 + 1], C.bevel); s.line([x0 + 1, y0 + 2], [x0 + 1, y1 - 3], C.bevel);
  s.rect(x0 + 3, y0 + 3, x1 - 4, y1 - 4, C.inner);
}

// The card's content box on a page: [left, right].
function cardBox(ox) { return [P.card[0] + ox + P.inset, P.card[2] + ox - P.inset - 1]; }

// Title bar with the element mark; returns the first free row.
function cardTitle(s, ox, text, element, runes = false) {
  const [x0, x1] = cardBox(ox), ty = P.card[1] + P.inset;
  s.rect(x0, ty, x1, ty + P.titleH - 1, C.border);
  label(s, x0 + 4, ty + 1, text, C.text, runes);
  elementIcon(s, x1 - 9, ty + 4, element, D.elements[element], lift(D.elements[element], P.iconLift));
  return ty + P.titleH + 2;
}

function label(s, x, y, text, c, runes = false) { Font.draw(s, x, y + P.textDy, text, c, runes); }

function elementIcon(s, x, y, element, colour, light) { s.stamp(x, y, D.elementIcons[element], {X: colour, o: light}); }

// A row of tabs; returns its hits (kind 'tab') and draws the active one lit.
function drawTabs(s, x, y, tabs, active, group) {
  const hits = [];
  for (const tab of tabs) {
    const w = Font.width(tab.text) + 2 * TAB.pad, on = tab.id === active;
    s.rect(x, y, x + w - 1, y + TAB.h - 1, on ? C.panel : C.outline);
    if (on) s.line([x, y], [x + w - 1, y], C.bevel);
    Font.draw(s, x + TAB.pad, y + 2, tab.text, on ? C.text : C.dim);
    hits.push({kind: 'tab', group, tab: tab.id, x0: x, y0: y, x1: x + w - 1, y1: y + TAB.h - 1});
    x += w + TAB.gap;
  }
  return hits;
}

// A headed text panel across the card; returns the next free row. opts: accent (colour of a
// left bar), icon (element mark before the head), headColour, runes, lens (stud at the right).
function textBlock(s, ox, y, head, body, st, opts = {}) {
  const [x0, x1] = cardBox(ox), lines = Font.wrap(body, x1 - x0 - 2 * BLOCK.indent - 2, opts.runes);
  if (opts.icon) elementIcon(s, x0 + 2, y + 2, opts.icon, st.base, st.hot);
  label(s, x0 + 2 + (opts.icon ? P.icon + 3 : 0), y, head, opts.headColour || C.dim);
  if (opts.lens) { s.disc(x1 - 3, y + 5, 2, C.bronzeLight); s.lit(() => s.disc(x1 - 3, y + 5, 1, st.hot)); }
  y += P.line + 1;
  const bottom = y + BLOCK.gap + P.line * lines.length;
  s.rect(x0, y, x1, bottom, C.panel);
  if (opts.accent) s.rect(x0, y, x0 + (opts.lens ? 2 : 1), bottom, opts.accent);
  lines.forEach((line, k) => label(s, x0 + 2 + BLOCK.indent, y + 2 + P.line * k, line, opts.runes ? C.dim : C.text, opts.runes));
  return bottom + BLOCK.gap;
}

// The row of buttons at a card's foot.
function buttonRowY() { return P.card[3] - P.inset - BUTTON.h - 1; }

// A button with its right edge at xr; returns its hit. `on` = it would do something.
function drawButton(s, xr, y, text, on, hot, st, hit) {
  const w = Font.width(text) + 2 * BUTTON.pad, x = xr - w;
  s.rect(x, y, xr, y + BUTTON.h, C.outline);
  s.rect(x + 1, y + 1, xr - 1, y + BUTTON.h - 1, on ? (hot ? st.base : st.shadow) : C.border);
  s.line([x + 1, y + 1], [xr - 2, y + 1], on ? st.light : C.bevel);
  label(s, x + BUTTON.pad + 1, y + 1, text, on ? C.text : C.dim);
  return {...hit, x0: x, y0: y, x1: xr, y1: y + BUTTON.h};
}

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
  const path = crackPath(a, b, Rules.branchesOf(node)[0]);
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

function isHover(view, kind, key, value) { return view.hover !== null && view.hover.kind === kind && view.hover[key] === value; }
function fresh(node, view) { return view.tick - (view.growth[node.id] ?? -FLASH_TICKS) < FLASH_TICKS; }

// Pips in a row from x: `lit` of `count` in the element's colour.
function drawPips(s, x, y, count, lit, st) {
  for (let k = 0; k < count; k++, x += PIP.w + PIP.gap) s.rect(x, y, x + PIP.w - 1, y + PIP.h - 1, k < lit ? st.base : C.border);
}
function pipsWidth(count) { return count * PIP.w + (count - 1) * PIP.gap; }

function brackets(s, cx, cy, half, c) {
  const h = half + BRACKET.gap;
  for (const sx of [-1, 1]) for (const sy of [-1, 1]) {
    s.line([cx + sx * h, cy + sy * h], [cx + sx * (h - BRACKET.arm), cy + sy * h], c);
    s.line([cx + sx * h, cy + sy * h], [cx + sx * h, cy + sy * (h - BRACKET.arm)], c);
  }
}

function tileHalf(kind) { return kind === 'seam' ? SEAM_HALF : TILE + (kind === 'keystone' ? KEYSTONE_GROW : 0); }

// A framed painted icon: square, keystone (bronze frame) or seam (diamond), in a state
// (taken, open, sealed, dormant); flash = white-hot energy (a freshly taken node). iconId
// null draws the bare tile; an icon that is not drawn yet shows as "?".
function drawTile(s, cx, cy, iconId, kind, ns, st, flash = false) {
  const taken = ns === Rules.TAKEN;
  const frame = taken ? st.base : ns === Rules.OPEN ? st.shadow : ns === Rules.SEALED ? C.bronzeDark : C.border;
  const bevel = taken ? st.light : ns === Rules.OPEN ? st.base : ns === Rules.SEALED ? C.bronze : C.bevel;
  const back = taken ? Colour.mix(C.track, st.deep, AURA) : C.track;
  const icon = D.icons[iconId], colours = iconColours(st, ns), size = D.icon.size, half = size >> 1;
  const glowing = fn => taken ? s.lit(fn) : fn();
  if (flash) for (const t of '456') colours[t] = st.hot;
  if (kind === 'seam') {
    s.diamond(cx, cy, SEAM_HALF, C.outline);
    glowing(() => s.diamond(cx, cy, SEAM_HALF - 1, frame));
    s.line([cx - SEAM_HALF + 2, cy - 1], [cx - 1, cy - SEAM_HALF + 2], bevel);
    s.diamond(cx, cy, SEAM_HALF - 3, back);
  } else {
    if (kind === 'keystone') {
      const k = TILE + KEYSTONE_GROW;
      s.rect(cx - k, cy - k, cx + k, cy + k, C.outline);
      s.frame(cx - k + 1, cy - k + 1, cx + k - 1, cy + k - 1, C.bronze);
      for (const sx of [-1, 1]) for (const sy of [-1, 1]) s.rect(cx + sx * (k - 1) - (sx > 0 ? 2 : 0), cy + sy * (k - 1) - (sy > 0 ? 2 : 0),
        cx + sx * (k - 1) + (sx < 0 ? 2 : 0), cy + sy * (k - 1) + (sy < 0 ? 2 : 0), C.bronzeLight);
    }
    s.rect(cx - TILE, cy - TILE, cx + TILE, cy + TILE, C.outline);
    glowing(() => s.frame(cx - TILE + 1, cy - TILE + 1, cx + TILE - 1, cy + TILE - 1, frame));
    s.line([cx - TILE + 1, cy - TILE + 1], [cx + TILE - 2, cy - TILE + 1], bevel);
    s.line([cx - TILE + 1, cy - TILE + 1], [cx - TILE + 1, cy + TILE - 2], bevel);
    s.rect(cx - TILE + 2, cy - TILE + 2, cx + TILE - 2, cy + TILE - 2, back);
  }
  if (iconId === null) return;
  if (!icon) Font.draw(s, cx - 2, cy - 3, '?', C.dim);
  else icon.forEach((row, j) => {
    for (let i = 0; i < size; i++) {
      const tone = row[i];
      if (tone === '.' || (kind === 'seam' && Math.abs(i - half) + Math.abs(j - half) > SEAM_ICON)) continue;
      s.glowing = taken && (tone === '5' || tone === '6');
      s.px(cx - half + i, cy - half + j, colours[tone]);
    }
    s.glowing = false;
  });
}

function drawNodeTile(s, cx, cy, node, state, st, view) {
  drawTile(s, cx, cy, node.icon, node.kind, Rules.nodeState(state, node.id), st, fresh(node, view));
}

// A tile at `zoom` (the big icon of a detail page); returns its size on the page.
function drawBigTile(s, x, y, zoom, draw, kind) {
  const half = tileHalf(kind), big = new Surface(2 * half + 1, 2 * half + 1);
  draw(big, half, half);
  s.blit(big, x, y, zoom);
  return big.w * zoom;
}

// The ring round the core with its lens studs (the first `lenses` seats are set), and the
// core with the element's mark. turn: ring position in branch steps (fractional while turning).
function drawRingAndCore(s, cx, cy, ring, rotation, turn, lenses, st) {
  const n = D.tree.branches.length, sector = 360 / n;
  s.disc(cx, cy, ring + 1, C.bronzeDark); s.disc(cx, cy, ring, C.bronze); s.disc(cx, cy, ring - 2, C.bronzeDark);
  s.disc(cx, cy, ring - 3, C.outline); s.circle(cx, cy, ring - 3, st.deep);
  for (let k = 0; k < n; k++) { const [x, y] = polar(cx, cy, ring - 1, rotation + (k + turn + 0.5) * sector); s.px(x, y, C.bronzeDark); }
  D.tree.lenses.forEach((seat, k) => {
    const [x, y] = polar(cx, cy, ring + 1, rotation + (seat + turn) * sector), set = k < lenses;
    s.disc(x, y, 2, set ? C.bronzeLight : C.bronzeDark);
    if (set) s.lit(() => s.disc(x, y, 1, st.hot)); else s.disc(x, y, 1, C.outline);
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
