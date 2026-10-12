// The overview spread: the root wheel as a dark rift torn into the parchment, the core on the
// spine. Rings of nodes, seams on the sector borders, the turning ring with its lenses, the
// Ancients' sealed sockets on the rift's rim, the branch names in ink round it.
'use strict';

const WHEEL = {ring: 14, radii: [31, 48, 65], glyph: 79, seals: 93, node: 3};
const WHEEL_ROTATION = 30;   // no branch axis on the spine
const RIFT = {r: 93, jag: 4, points: 90, rim: ['inkSoft', 'ink', 'burn'], bg: [16, 19, 32]};
const RIFT_CRACK = {every: 5, spread: 12, min: 6, more: 10};   // short cracks running out into the paper
const WEDGE_LIFT = 9;        // a lens sector: lifted from the rift's dark
const SEAL_START = 180 / D.ancients.length;   // half a step: no socket on the spine's vertical
const SEAL_R = 5;
const CORE_RIM = 2;          // roots leave the core this far outside the ring
const LABEL_OUT = 9;         // branch names this far outside the rift
const LABEL_SIDE = 20;       // an axis this close to the horizontal gets its name beside the rift
const INFO_DROP = 10;        // core and points lines below the side names
const NODE_HIT = 5, LABEL_PAD = 2;
const LABEL_RISE = 9, LABEL_MID = 3;   // a name above its anchor, or centred on it beside the rift
const MARGIN = 4;            // ink texts this far inside the card edge
const HOVER_GAP = 4;         // the hovered thing's lines below the core line
const RUNE_NAME = 9;         // letters of an unrevealed name that fit the margin

function wheelRadius(ring) {   // a fractional ring lies between two rings
  const low = Math.floor(ring), r = WHEEL.radii;
  return r[low - 1] + (r[Math.min(low, r.length - 1)] - r[low - 1]) * (ring - low);
}

function drawOverview(s, state, view) {
  const st = style(state.element), hits = [];
  const cx = P.w, cy = P.h >> 1, n = D.tree.branches.length, sector = 360 / n;
  const nodes = Object.values(D.tree.nodes);
  const at = node => polar(cx, cy, wheelRadius(node.ring), WHEEL_ROTATION + node.angle);
  const start = (node, parent) => parent === Rules.CORE
    ? polar(cx, cy, WHEEL.ring + CORE_RIM, WHEEL_ROTATION + node.branch * sector) : at(D.tree.nodes[parent]);

  // the rift: a jagged dark disc with a scorched rim, short cracks running out into the paper
  const jag = k => (noise(k, 0, 1) - 0.5) * RIFT.jag;
  const outline = grow => Array.from({length: RIFT.points}, (_, k) => polar(cx, cy, RIFT.r + grow + jag(k), k * 360 / RIFT.points));
  for (let k = 0; k < RIFT.points; k += RIFT_CRACK.every) {
    const a = k * 360 / RIFT.points + noise(k, 1, 1) * RIFT_CRACK.spread;
    const reach = RIFT_CRACK.min + Math.floor(noise(k, 2, 1) * RIFT_CRACK.more);
    for (const [x, y] of crackPath(polar(cx, cy, RIFT.r, a), polar(cx, cy, RIFT.r + reach, a + 3), k)) s.px(x, y, C.inkTeal);
  }
  RIFT.rim.forEach((name, k) => s.polygon(outline(RIFT.rim.length - k), C[name]));
  s.polygon(outline(0), RIFT.bg);

  // the sectors the ring's lenses point at, guides
  const turn = ringTurn(state, view), reach = WHEEL.glyph + ICON_HALF + 2;
  const lenses = Rules.core(state).lenses;
  const lensAngles = D.tree.lenses.slice(0, lenses).map(seat => WHEEL_ROTATION + (seat + turn) * sector);
  const wedge = lift(RIFT.bg, WEDGE_LIFT), guide = lift(RIFT.bg, GUIDE_LIFT);
  for (let y = cy - reach; y <= cy + reach; y++) for (let x = cx - reach; x <= cx + reach; x++) {
    const r = Math.hypot(x - cx, y - cy);
    if (r > reach + 0.5 || r <= WHEEL.ring + 1) continue;
    const angle = (Math.atan2(x - cx, cy - y) * 180 / Math.PI + 360) % 360;
    if (lensAngles.some(a => Math.abs(((angle - a) % 360 + 540) % 360 - 180) <= sector / 2)) s.px(x, y, r > reach - 0.5 ? st.shadow : wedge);
  }
  for (const r of WHEEL.radii) {
    const dots = Math.floor(2 * Math.PI * r / DOT_STEP);
    for (let k = 0; k < dots; k++) { const [x, y] = polar(cx, cy, r, k * 360 / dots); s.px(x, y, guide); }
  }
  for (let bi = 0; bi < n; bi++) {
    const border = WHEEL_ROTATION + (bi + 0.5) * sector;
    s.dotted(polar(cx, cy, WHEEL.ring + 2 * CORE_RIM, border), polar(cx, cy, reach, border), guide, DOT_STEP);
  }

  drawEdges(s, nodes.flatMap(node => node.from.map(parent => [node, parent])), start, at, state, st, view, false);

  for (const node of nodes) {
    const [x, y] = at(node);
    drawPip(s, x, y, node, state, st, view);
    hits.push({kind: 'node', id: node.id, x, y, r: NODE_HIT});
  }
  const lit = Rules.lensBranches(state);
  D.tree.branches.forEach((branch, bi) => {
    const [gx, gy] = polar(cx, cy, WHEEL.glyph, WHEEL_ROTATION + bi * sector), half = ICON_HALF;
    s.stamp(gx - half, gy - half, branch.glyph, {X: isHover(view, 'branch', 'branch', bi) ? C.text : lit.includes(bi) ? st.base : C.dim});
    hits.push({kind: 'branch', branch: bi, x0: gx - half - 1, y0: gy - half - 1, x1: gx + half + 1, y1: gy + half + 1});
  });
  drawRingAndCore(s, cx, cy, WHEEL.ring, WHEEL_ROTATION, turn, lenses, st);
  for (const dir of [-1, 1]) hits.push({kind: 'ring', dir, test: (x, y) => {
    const r = Math.hypot(x - cx, y - cy);
    return r <= WHEEL.ring + 3 && r > WHEEL.ring - 4 && (x - cx) * dir > 0;
  }});
  drawSeals(s, cx, cy, state, hits);
  drawRiftLabels(s, cx, cy, state, view, st, hits);
  return hits;
}

// A node on the wheel: square, keystone (larger, cut corners) or seam (diamond).
function drawPip(s, x, y, node, state, st, view) {
  const ns = Rules.nodeState(state, node.id), taken = ns === Rules.TAKEN, h = WHEEL.node;
  const edge = taken ? st.base : ns === Rules.OPEN ? st.shadow : ns === Rules.SEALED ? C.bronzeDark : C.border;
  const fill = fresh(node, view) ? st.hot : taken ? st.base : C.outline;
  const body = () => {
    if (node.kind === 'seam') { s.diamond(x, y, h + 1, edge); s.diamond(x, y, h, fill); }
    else if (node.kind === 'keystone') {
      const k = h + 1;
      s.rect(x - k, y - k, x + k, y + k, edge); s.rect(x - k + 1, y - k + 1, x + k - 1, y + k - 1, fill);
      for (const sx of [-1, 1]) for (const sy of [-1, 1]) s.px(x + sx * k, y + sy * k, RIFT.bg);
    } else { s.rect(x - h, y - h, x + h, y + h, edge); s.rect(x - h + 1, y - h + 1, x + h - 1, y + h - 1, fill); }
    if (taken || ns === Rules.OPEN) s.px(x, y, taken ? st.hot : st.shadow);
  };
  if (taken) s.lit(body); else body();
  if (isHover(view, 'node', 'id', node.id)) brackets(s, x, y, h, C.text);
}

// Eight sealed resonance sockets on the rim; an open bond shows its force, celestial ones stay unknown.
function drawSeals(s, cx, cy, state, hits) {
  D.ancients.forEach((ancient, k) => {
    const [x, y] = polar(cx, cy, WHEEL.seals, SEAL_START + k * 360 / D.ancients.length);
    const bond = state.bondsOpen.includes(ancient.element), shadow = Colour.ramp(D.elements[ancient.element])[2];
    s.disc(x, y, SEAL_R, C.outline); s.circle(x, y, SEAL_R, bond ? shadow : C.bronzeDark);
    if (bond || !D.celestial.includes(ancient.element)) {
      elementIcon(s, x - ICON_HALF, y - ICON_HALF, ancient.element, bond ? shadow : C.border, bond ? D.elements[ancient.element] : C.border);
    } else s.px(x, y, C.border);
    hits.push({kind: 'seal', ancient: k, x, y, r: SEAL_R + 1});
  });
}

// Branch names in ink round the rift; the core and the free points beside it; the hovered thing's name.
function drawRiftLabels(s, cx, cy, state, view, st, hits) {
  const sector = 360 / D.tree.branches.length;
  D.tree.branches.forEach((branch, bi) => {
    const [x, y] = polar(cx, cy, RIFT.r + LABEL_OUT, WHEEL_ROTATION + bi * sector), name = T(branch.name, view);
    const right = x > cx, low = y > cy, side = Math.abs(y - cy) < LABEL_SIDE, w = Font.width(name);
    const tx = right ? x + 2 : x - 2 - w, ty = side ? y - LABEL_MID : low ? y + 1 : y - LABEL_RISE;
    Font.draw(s, tx, ty, name, isHover(view, 'branch', 'branch', bi) ? st.shadow : C.ink);
    hits.push({kind: 'branch', branch: bi, x0: tx - LABEL_PAD, y0: ty - LABEL_PAD, x1: tx + w + LABEL_PAD, y1: ty + D.font.height + LABEL_PAD});
  });
  const left = P.card[0] + MARGIN, rightEdge = SPREAD_W - P.card[0] - MARGIN, y = cy + INFO_DROP;
  Font.draw(s, left, y, ui('CORE_RANK', view, {element: T(D.elementNames[state.element], view), rank: ROMAN[Rules.coreRank(state) - 1]}), C.inkSoft);
  const right = [ui('FREE', view, {free: state.free}),
                 ui('KNOWLEDGE', view, {have: Rules.knowledge(state), all: Object.keys(D.tree.nodes).length})];
  right.forEach((line, k) => Font.draw(s, rightEdge - Font.width(line), y + k * P.line, line, C.inkSoft));
  const runes = isHover(view, 'node', 'id', view.hover && view.hover.id) && !Rules.revealed(state, view.hover.id);
  hoverLines(state, view).forEach((line, k) => Font.draw(s, left, y + (k + 1) * P.line + HOVER_GAP, line, k ? C.inkSoft : st.shadow, runes && k === 0));
}

// Name and state of what the pointer is on, wrapped to the left margin.
function hoverLines(state, view) {
  const hover = view.hover, width = P.w - RIFT.r - P.card[0] - 2 * MARGIN;
  if (!hover) return [];
  if (hover.kind === 'node') {
    const node = D.tree.nodes[hover.id];   // a node no root reaches yet: its name stays in runes, on one line
    if (!Rules.revealed(state, node.id)) return [T(node.name, view).slice(0, RUNE_NAME), '?'];
    return Font.wrap(T(node.name, view), width).concat([`${Rules.rank(state, node.id)} / ${node.stages.length}`]);
  }
  if (hover.kind === 'seal') {
    const ancient = D.ancients[hover.ancient], bond = state.bondsOpen.includes(ancient.element);
    return [ui('SEAL', view), D.celestial.includes(ancient.element) && !bond ? '???' : T(D.elementNames[ancient.element], view),
            ui(bond ? 'BOND_OPEN' : 'SEALED', view)];
  }
  if (hover.kind === 'ring') return Font.wrap(ui('RING', view), width);
  return [];
}
