"use strict";
// What each item in the band does: left places, right breaks; holding and
// dragging repeats it along the cells passed, at the height it started.

const ITEMS = [
  { id: "earth", kind: "block", mat: "earth", label: "Erde" },
  { id: "stone", kind: "block", mat: "stone", label: "Stein" },
  { id: "stone_brick", kind: "block", mat: "stone_brick", label: "Steinziegel" },
  { id: "planks", kind: "block", mat: "planks", label: "Bretter" },
  { id: "glass", kind: "block", mat: "glass", label: "Glas" },
  { id: "half", kind: "shape", shape: "half", label: "Halbblock" },
  { id: "stair", kind: "shape", shape: "stair", label: "Stufe" },
  { id: "slope", kind: "shape", shape: "slope", label: "Schräge" },
  { id: "wall", kind: "piece", piece: "wall", label: "Wand" },
  { id: "door", kind: "piece", piece: "door", label: "Tür" },
  { id: "window", kind: "piece", piece: "window", label: "Fenster" },
  { id: "floor", kind: "piece", piece: "floor", label: "Boden" },
  { id: "stairs", kind: "piece", piece: "stairs", label: "Treppe" },
  { id: "lamp", kind: "piece", piece: "lamp", label: "Lampe" },
  { id: "hammer", kind: "hammer", label: "Hammer" },
  { id: "dig", kind: "dig", label: "Graben" },
];
const item = () => ITEMS[S.item];
const blockMat = () => item().kind === "block" ? item().mat : S.material;

// ---------------------------------------------------------------- blocks

function blockTarget(aim) {
  if (aim.type === "top") return { c: cell(aim.x, aim.z), y0: aim.level };
  if (aim.type === "side") return { c: cell(aim.x + aim.nx, aim.z + aim.nz), y0: aim.band };
  return null;
}

function placeBlock(aim) {
  const t = blockTarget(aim);
  if (!t || !t.c) return { refuse: "kein Platz" };
  const it = item(), h = it.shape === "half" ? 1 : BLOCK;
  const y0 = t.y0, y1 = y0 + h, c = t.c;
  if (!free(c, y0, y1)) return { refuse: "belegt" };
  const b = { id: S.ids++, b: y0, t: y1, mat: blockMat() };
  if (it.shape === "stair" || it.shape === "slope") Object.assign(b, { shape: it.shape, dir: facing(c.x, c.z) });
  return { boxes: [{ x: c.x, z: c.z, y0, y1 }], apply: () => c.blocks.push(b) };
}

function breakAt(aim) {
  if (!aim) return null;
  if (aim.type === "piece") {
    const p = S.world.pieces.find(q => q.id === aim.piece);
    if (p) return { pieces: [p], tint: "#e0705a", apply: () => S.world.pieces.splice(S.world.pieces.indexOf(p), 1) };
  }
  if (aim.type !== "top" && aim.type !== "side") return null;
  const c = cell(aim.x, aim.z);
  if (aim.block) {
    const b = c.blocks.find(q => q.id === aim.block);
    if (b.piece) {
      const all = S.world.cells.flatMap(q => q.blocks.filter(k => k.piece === b.piece).map(k => ({ q, k })));
      return { boxes: all.map(({ q, k }) => ({ x: q.x, z: q.z, y0: k.b, y1: k.t })), tint: "#e0705a",
        apply: () => all.forEach(({ q, k }) => q.blocks.splice(q.blocks.indexOf(k), 1)) };
    }
    return { boxes: [{ x: c.x, z: c.z, y0: b.b, y1: b.t }], tint: "#e0705a", apply: () => c.blocks.splice(c.blocks.indexOf(b), 1) };
  }
  if (aim.type === "top") {
    if (aim.under) {
      const f = c.hollow.f;
      if (f < BLOCK) return { refuse: "Grund" };
      return { boxes: [{ x: c.x, z: c.z, y0: f - BLOCK, y1: f }], tint: "#e0705a", apply: () => { c.hollow.f = f - BLOCK; } };
    }
    const y1 = c.h, y0 = Math.max(0, y1 - BLOCK);
    return { boxes: [{ x: c.x, z: c.z, y0, y1 }], tint: "#e0705a", apply: () => {
      c.h = y0;
      if (c.hollow && c.h < c.hollow.c + BLOCK) { c.h = c.hollow.f; c.hollow = null; }
    } };
  }
  // A side face: the top block lowers the column, a block further down leaves a niche.
  const y0 = aim.band, y1 = y0 + BLOCK;
  if (y1 >= aim.top) return { boxes: [{ x: c.x, z: c.z, y0, y1: aim.top }], tint: "#e0705a", apply: () => { c.h = y0; } };
  if (c.hollow) return { refuse: "hier schon ein Hohlraum" };
  return { boxes: [{ x: c.x, z: c.z, y0, y1 }], tint: "#e0705a", apply: () => { c.hollow = { f: y0, c: y1 }; } };
}

// ---------------------------------------------------------------- pieces

function gridEdge(aim) {
  const gx = Math.floor(aim.px / GRID) * GRID, gz = Math.floor(aim.pz / GRID) * GRID;
  const u = aim.px - gx, v = aim.pz - gz;
  const d = [[v, "x", gx, gz], [GRID - v, "x", gx, gz + GRID], [u, "z", gx, gz], [GRID - u, "z", gx + GRID, gz]].sort((a, b) => a[0] - b[0])[0];
  return { along: d[1], ex: d[2], ez: d[3], gx, gz };
}

const WALLS = ["wall", "door", "window"];

function enclosure(gx, gz, y) {
  return S.world.pieces.filter(q => WALLS.includes(q.kind) && q.y + STOREY === y && (
    (q.along === "x" && q.ex === gx && (q.ez === gz || q.ez === gz + GRID)) ||
    (q.along === "z" && q.ez === gz && (q.ex === gx || q.ex === gx + GRID)))).length;
}

// A floor aimed at a wall lies on its top, in the grid cell it closes off best.
function floorOnWall(w) {
  const y = w.y + STOREY;
  const sides = w.along === "x" ? [[w.ex, w.ez - GRID], [w.ex, w.ez]] : [[w.ex - GRID, w.ez], [w.ex, w.ez]];
  const [gx, gz] = sides.sort((a, b) => enclosure(b[0], b[1], y) - enclosure(a[0], a[1], y))[0];
  return { type: "top", x: gx, z: gz, level: y, px: gx + 1, pz: gz + 1 };
}

function placePiece(aim) {
  const kind = item().piece;
  if (kind === "floor" && aim.type === "piece") {
    const w = S.world.pieces.find(q => q.id === aim.piece);
    if (w && WALLS.includes(w.kind)) aim = floorOnWall(w);
  }
  if (WALLS.includes(kind) && aim.type === "piece") {
    // A wall aimed at a wall goes on top of it: the next storey.
    const w = S.world.pieces.find(q => q.id === aim.piece);
    if (!w || !WALLS.includes(w.kind)) return { refuse: "auf einen Boden zielen" };
    const y = w.y + STOREY;
    if (S.world.pieces.some(q => WALLS.includes(q.kind) && q.along === w.along && q.ex === w.ex && q.ez === w.ez && q.y === y)) return { refuse: "belegt" };
    const p = { id: S.ids++, kind, along: w.along, ex: w.ex, ez: w.ez, y, tier: 0, ax: w.ax, az: w.az };
    return { pieces: [p], apply: () => S.world.pieces.push(p) };
  }
  if (aim.type !== "top") return { refuse: "auf einen Boden zielen" };
  if (kind === "lamp") {
    if (aim.under && cell(aim.x, aim.z).hollow.c - aim.level < 6) return { refuse: "zu niedrig" };
    const p = { id: S.ids++, kind, ex: aim.x, ez: aim.z, y: aim.level, ax: aim.x, az: aim.z };
    return { pieces: [p], apply: () => S.world.pieces.push(p) };
  }
  if (WALLS.includes(kind)) {
    const e = gridEdge(aim);
    let y = aim.level;
    const taken = yy => S.world.pieces.some(q => WALLS.includes(q.kind) && q.along === e.along && q.ex === e.ex && q.ez === e.ez && q.y === yy);
    if (aim.paint && taken(y)) return null;
    while (taken(y)) y += STOREY;
    if (aim.under && y + STOREY > cell(aim.x, aim.z).hollow.c) return { refuse: "zu niedrig" };
    const ax = e.along === "x" ? Math.min(e.ex + 1, N - 1) : Math.min(e.ex, N - 1), az = e.along === "x" ? Math.min(e.ez, N - 1) : Math.min(e.ez + 1, N - 1);
    const p = { id: S.ids++, kind, along: e.along, ex: e.ex, ez: e.ez, y, tier: 0, ax, az };
    return { pieces: [p], apply: () => S.world.pieces.push(p) };
  }
  if (kind === "floor") {
    const e = gridEdge(aim);
    const around = S.world.pieces.filter(q => WALLS.includes(q.kind) && (
      (q.along === "x" && q.ex === e.gx && (q.ez === e.gz || q.ez === e.gz + GRID)) ||
      (q.along === "z" && q.ez === e.gz && (q.ex === e.gx || q.ex === e.gx + GRID))));
    const tops = around.map(q => q.y + STOREY).filter(t => t > aim.level);
    const y = tops.length ? Math.max(...tops) : aim.level;
    const cells = [[0, 0], [1, 0], [0, 1], [1, 1]].map(([a, b]) => cell(e.gx + a, e.gz + b));
    if (cells.some(c => !free(c, y, y + 1))) return { refuse: "belegt" };
    const pid = S.ids++;
    return { boxes: cells.map(c => ({ x: c.x, z: c.z, y0: y, y1: y + 1 })),
      apply: () => cells.forEach(c => c.blocks.push({ id: S.ids++, b: y, t: y + 1, mat: TIERS[0][0], piece: pid, tier: 0 })) };
  }
  if (kind === "stairs") {
    const e = gridEdge(aim), d = facing(aim.x, aim.z);
    const ex = d.x < 0 ? e.gx + GRID : e.gx, ez = d.z < 0 ? e.gz + GRID : e.gz;
    const p = { id: S.ids++, kind, ex, ez, dir: d, y: aim.level, tier: 0 };
    const bs = pieceBoxes(p);
    const far = bs.reduce((m, b) => (b.x1 + b.z1 > m.x1 + m.z1 ? b : m), bs[0]);
    p.ax = Math.min(N - 1, Math.ceil(far.x1) - 1); p.az = Math.min(N - 1, Math.ceil(far.z1) - 1);
    return { pieces: [p], apply: () => S.world.pieces.push(p) };
  }
  return null;
}

function upgrade(aim) {
  let p = null, blocks = null;
  if (aim.type === "piece") p = S.world.pieces.find(q => q.id === aim.piece);
  else if (aim.block) {
    const b = cell(aim.x, aim.z).blocks.find(q => q.id === aim.block);
    if (b && b.piece) blocks = S.world.cells.flatMap(q => q.blocks.filter(k => k.piece === b.piece));
  }
  if ((!p && !blocks) || (p && p.kind === "lamp")) return { refuse: "nur Bauteile" };
  const tier = p ? (p.tier || 0) : blocks[0].tier;
  if (tier >= TIERS.length - 1) return { refuse: "schon " + TIERS[tier][1] };
  const next = tier + 1;
  const boxes = blocks ? S.world.cells.flatMap(q => q.blocks.filter(k => blocks.includes(k)).map(k => ({ x: q.x, z: q.z, y0: k.b, y1: k.t, colour: TIERS[next][0] }))) : [];
  return { info: TIERS[tier][1] + " → " + TIERS[next][1], tint: colour(TIERS[next][0]), pieces: p ? [p] : [], boxes,
    apply: () => { if (p) p.tier = next; if (blocks) blocks.forEach(k => { k.tier = next; k.mat = TIERS[next][0]; }); } };
}

// ---------------------------------------------------------------- Graben

function lineCells(s, e, width) {
  let dx = e.x - s.x, dz = e.z - s.z;
  const L = Math.hypot(dx, dz);
  if (L < 1e-6) { dx = 1; dz = 0; } else { dx /= L; dz /= L; }
  const out = new Map();
  for (let t = 0; t <= L + 1e-6; t += 0.2) for (let k = 0; k < width; k++) {
    const o = k - (width - 1) / 2;
    const x = Math.floor(s.x + dx * t - dz * o), z = Math.floor(s.z + dz * t + dx * o);
    if (cell(x, z)) out.set(x * 1000 + z, { x, z });
  }
  return [...out.values()];
}

function digPlan(aim, end) {
  if (aim.type !== "side" && aim.type !== "top") return { refuse: "an eine Wand oder auf den Boden zielen" };
  const f = aim.type === "side" ? cell(aim.x + aim.nx, aim.z + aim.nz).h : aim.level - STOREY;
  const s = { x: aim.x + 0.5, z: aim.z + 0.5 };
  const boxes = [], ops = [];
  for (const q of lineCells(s, end || s, 3)) {
    const c = cell(q.x, q.z);
    if (c.hollow || c.h <= f) continue;
    if (c.h >= f + STOREY + BLOCK) { boxes.push({ ...q, y0: f, y1: f + STOREY }); ops.push(() => { c.hollow = { f, c: f + STOREY }; }); }
    else { boxes.push({ ...q, y0: f, y1: c.h }); ops.push(() => { c.h = f; }); }
  }
  return { boxes, tint: "#3fc9b8", apply: () => ops.forEach(o => o()) };
}

function leftPlan(aim, end) {
  if (!aim || aim.type === "cut") return null;
  const it = item();
  if (it.kind === "dig") return digPlan(aim, end);
  if (it.kind === "hammer") return upgrade(aim);
  if (aim.type === "piece" && !(it.kind === "piece" && it.piece !== "lamp")) return { refuse: "rechts abbauen" };
  if (it.kind === "piece") return placePiece(aim);
  return placeBlock(aim);
}
