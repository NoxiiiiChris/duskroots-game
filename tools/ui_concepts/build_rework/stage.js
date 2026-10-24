"use strict";
// Build rework concept v2: an iso stage of 0.5 m columns in 0.25 m steps.
// Blocks are 0.5 m cubes (two steps); house pieces snap to a 1 m grid.
// Picking walks the drawn polygons front to back, so a face is aimed only
// where it is really seen (as the game's ray does).

const N = 26, TW = 40, TH = 20, HS = 9, BLOCK = 2, GRID = 2, STOREY = 10;
const STEP_M = 0.25;
const COLOURS = {
  grass: "#5f7d3c", earth: "#7e583a", stone: "#8a8e96", rock: "#6d707a", cut: "#34333f",
  stone_brick: "#7e828c", planks: "#925f36", glass: "#96dce6", wood: "#8c5c34", iron: "#5c5a60",
};
const TIERS = [["planks", "Holz"], ["stone_brick", "Stein"], ["iron", "Eisen"]];
const S = {
  scene: "surface", world: null, undo: [], item: 0, material: "stone_brick",
  aim: null, drag: null, plan: null, polys: [], ghost: false, ids: 1, figure: { x: 16.5, z: 23.5 },
};

const canvas = () => document.getElementById("stage");
const origin = () => ({ x: canvas().width / 2, y: 262 });
const colour = id => COLOURS[id] || id;

function project(x, z, y) {
  const o = origin();
  return { x: o.x + (x - z) * TW / 2, y: o.y + (x + z) * TH / 2 - y * HS };
}

function onPlane(sx, sy, level) {
  const o = origin();
  const a = (sx - o.x) / (TW / 2), b = (sy - o.y + level * HS) / (TH / 2);
  return { x: (a + b) / 2, z: (b - a) / 2 };
}

// ---------------------------------------------------------------- world

function makeWorld(scene) {
  const w = { cells: [], pieces: [], cut: null };
  for (let x = 0; x < N; x++) for (let z = 0; z < N; z++) {
    const c = { x, z, h: 8, top: "grass", side: "earth", mat: null, hollow: null, blocks: [] };
    if (scene === "surface") {
      if (x < 8 || z < 6) Object.assign(c, { h: 20, top: "stone", side: "rock" });
      if (x >= 18 && x <= 21 && z >= 19 && z <= 22) c.h = 10;
    } else {
      if ((x < 14 && z < 23) || z < 10) Object.assign(c, { h: 28, top: "stone", side: "rock" });
      const corridor = x >= 4 && x <= 13 && z >= 15 && z <= 17;
      const chamber = x >= 2 && x <= 8 && z >= 11 && z <= 20;
      if (corridor || chamber) c.hollow = { f: 8, c: 18 };
    }
    w.cells.push(c);
  }
  // The game's tunnel view hides what stands more than 1.5 m over the floor
  // round the figure; the concept cuts lower so the floor reads.
  if (scene === "tunnel") w.cut = { x0: 0, x1: 13, z0: 10, z1: 22, y: 10 };
  return w;
}

const cell = (x, z) => (x >= 0 && z >= 0 && x < N && z < N) ? S.world.cells[x * N + z] : null;
const underRoof = (c, level) => !!(c && c.hollow && level >= c.hollow.f && level < c.hollow.c);

// The occupied spans of a column, bottom up: ground (around a hollow) and blocks.
function spans(c) {
  const out = [];
  if (c.hollow) { out.push([0, c.hollow.f]); if (c.h > c.hollow.c) out.push([c.hollow.c, c.h]); } else out.push([0, c.h]);
  for (const b of c.blocks) out.push([b.b, b.t]);
  return out.sort((a, b) => a[0] - b[0]);
}
const free = (c, y0, y1) => !!c && y0 >= 0 && spans(c).every(([a, b]) => b <= y0 || a >= y1) &&
  !(c.hollow && y1 > c.hollow.c && y0 < c.hollow.c);

function solids(c) {
  const out = [];
  const g = (y0, y1) => out.push({ y0, y1, top: c.mat || c.top, side: c.mat || c.side });
  if (c.hollow) { g(0, c.hollow.f); if (c.h > c.hollow.c) g(c.hollow.c, c.h); } else g(0, c.h);
  for (const b of c.blocks) out.push({ y0: b.b, y1: b.t, top: b.mat, side: b.mat, block: b });
  out.sort((a, b) => a.y0 - b.y0);
  const k = S.world.cut;
  if (k && c.x >= k.x0 && c.x <= k.x1 && c.z >= k.z0 && c.z <= k.z1) {
    for (let i = out.length - 1; i >= 0; i--) {
      const s = out[i];
      if (s.y0 >= k.y) out.splice(i, 1);
      else if (s.y1 > k.y) { s.y1 = k.y; s.cut = true; }
    }
  }
  return out;
}

function snapshot() { S.undo.push(JSON.stringify(S.world)); if (S.undo.length > 60) S.undo.shift(); }
function undo() { if (S.undo.length) S.world = JSON.parse(S.undo.pop()); }

// ---------------------------------------------------------------- drawing

function shade(hex, f) {
  const n = parseInt(colour(hex).slice(1), 16);
  const r = Math.min(255, ((n >> 16) & 255) * f), g = Math.min(255, ((n >> 8) & 255) * f), b = Math.min(255, (n & 255) * f);
  return `rgb(${r | 0},${g | 0},${b | 0})`;
}

function poly(ctx, pts, fill, stroke, meta) {
  ctx.beginPath();
  pts.forEach((p, i) => i ? ctx.lineTo(p.x, p.y) : ctx.moveTo(p.x, p.y));
  ctx.closePath();
  if (fill) { ctx.fillStyle = fill; ctx.fill(); }
  if (stroke) { ctx.strokeStyle = stroke; ctx.stroke(); }
  if (meta !== undefined && !S.ghost) S.polys.push({ pts, meta });
}

function box(ctx, x0, z0, x1, z1, y0, y1, top, side, meta, rim) {
  const P = project, line = rim || "rgba(0,0,0,0.25)";
  poly(ctx, [P(x0, z1, y0), P(x1, z1, y0), P(x1, z1, y1), P(x0, z1, y1)], shade(side, 0.62), line, meta ? { ...meta, face: "pz", y0, y1 } : meta);
  poly(ctx, [P(x1, z0, y0), P(x1, z1, y0), P(x1, z1, y1), P(x1, z0, y1)], shade(side, 0.78), line, meta ? { ...meta, face: "px", y0, y1 } : meta);
  poly(ctx, [P(x0, z0, y1), P(x1, z0, y1), P(x1, z1, y1), P(x0, z1, y1)], top === "cut" ? COLOURS.cut : shade(top, 1), line, meta ? { ...meta, face: "top", y0, y1 } : meta);
}

// Stair steps and slopes rise toward their `dir` (away from the figure when placed).
function drawShape(ctx, c, s, meta) {
  const b = s.block, d = b.dir, parts = b.shape === "stair" ? 2 : 4;
  for (let i = 0; i < parts; i++) {
    const t0 = i / parts, h = s.y0 + (s.y1 - s.y0) * (i + 1) / parts;
    let x0 = c.x, x1 = c.x + 1, z0 = c.z, z1 = c.z + 1;
    if (d.x > 0) x0 = c.x + t0; if (d.x < 0) x1 = c.x + 1 - t0;
    if (d.z > 0) z0 = c.z + t0; if (d.z < 0) z1 = c.z + 1 - t0;
    box(ctx, x0, z0, x1, z1, s.y0, h, s.top, s.side, meta);
  }
}

function render() {
  const cv = canvas(), ctx = cv.getContext("2d");
  ctx.clearRect(0, 0, cv.width, cv.height);
  ctx.lineWidth = 1;
  S.polys = [];
  const order = [...S.world.cells].sort((a, b) => (a.x + a.z) - (b.x + b.z) || a.x - b.x);
  for (const c of order) {
    for (const s of solids(c)) {
      const meta = { x: c.x, z: c.z, cut: !!s.cut, block: s.block ? s.block.id : null, piece: s.block && s.block.piece || null };
      if (s.block && s.block.shape && !s.cut) drawShape(ctx, c, s, meta);
      else box(ctx, c.x, c.z, c.x + 1, c.z + 1, s.y0, s.y1, s.cut ? "cut" : s.top, s.side, meta);
    }
    for (const p of S.world.pieces) if (p.ax === c.x && p.az === c.z) drawPiece(ctx, p);
    if (S.scene === "surface" && Math.floor(S.figure.x) === c.x && Math.floor(S.figure.z) === c.z) drawFigure(ctx);
  }
  drawPlan(ctx);
  drawAim(ctx);
}

function drawFigure(ctx) {
  const f = S.figure, c = cell(Math.floor(f.x), Math.floor(f.z)), p = project(f.x, f.z, c.h);
  ctx.fillStyle = "rgba(0,0,0,0.35)"; ctx.beginPath(); ctx.ellipse(p.x, p.y, 10, 5, 0, 0, Math.PI * 2); ctx.fill();
  ctx.fillStyle = "#2c3a4a"; ctx.fillRect(p.x - 6, p.y - 40, 12, 26);
  ctx.fillStyle = "#3fc9b8"; ctx.fillRect(p.x - 6, p.y - 30, 12, 3);
  ctx.fillStyle = "#d8b894"; ctx.fillRect(p.x - 5, p.y - 52, 10, 11);
  ctx.fillStyle = "#3a2a20"; ctx.fillRect(p.x - 6, p.y - 54, 12, 5);
  ctx.fillStyle = "#2c3a4a"; ctx.fillRect(p.x - 6, p.y - 14, 5, 14); ctx.fillRect(p.x + 1, p.y - 14, 5, 14);
}

// A piece's boxes: walls on 1 m grid edges, stairs over 1 x 2 m, a lamp on a column.
function pieceBoxes(p) {
  const t = TIERS[p.tier || 0][0], out = [];
  const add = (x0, z0, x1, z1, y0, y1, c) => out.push({ x0, z0, x1, z1, y0, y1, c: c || t });
  const W = (a0, a1, y0, y1, c) => p.along === "x" ? add(p.ex + a0, p.ez - 0.12, p.ex + a1, p.ez + 0.12, y0, y1, c)
    : add(p.ex - 0.12, p.ez + a0, p.ex + 0.12, p.ez + a1, y0, y1, c);
  const y = p.y;
  if (p.kind === "wall") W(0, GRID, y, y + STOREY);
  if (p.kind === "door") { W(0, 0.45, y, y + STOREY); W(1.55, GRID, y, y + STOREY); W(0.45, 1.55, y + 8, y + STOREY); W(0.5, 1.5, y, y + 7.6, "#5a3a22"); }
  if (p.kind === "window") { W(0, GRID, y, y + 4); W(0, GRID, y + 8, y + STOREY); W(0, 0.4, y + 4, y + 8); W(1.6, GRID, y + 4, y + 8); W(0.4, 1.6, y + 4, y + 8, "#96dce6"); }
  if (p.kind === "stairs") {
    const d = p.dir;
    for (let i = 0; i < 5; i++) {
      const a = i * 0.8, b = a + 0.8, h = y + (i + 1) * 2;
      if (d.x) { const xa = d.x > 0 ? p.ex + a : p.ex - b, xb = d.x > 0 ? p.ex + b : p.ex - a; add(xa, p.ez, xb, p.ez + GRID, h - 0.7, h); }
      else { const za = d.z > 0 ? p.ez + a : p.ez - b, zb = d.z > 0 ? p.ez + b : p.ez - a; add(p.ex, za, p.ex + GRID, zb, h - 0.7, h); }
    }
  }
  if (p.kind === "lamp") { add(p.ex + 0.42, p.ez + 0.42, p.ex + 0.58, p.ez + 0.58, y, y + 5, "#3a2a1c"); add(p.ex + 0.34, p.ez + 0.34, p.ex + 0.66, p.ez + 0.66, y + 5, y + 6, "#ffd27a"); }
  return out;
}

function drawPiece(ctx, p, tint, rim) {
  for (const b of pieceBoxes(p)) box(ctx, b.x0, b.z0, b.x1, b.z1, b.y0, b.y1, tint || b.c, tint || b.c, tint ? null : { piece: p.id }, rim);
  if (p.kind === "lamp" && !tint) {
    const c = project(p.ex + 0.5, p.ez + 0.5, p.y + 5.5);
    const g = ctx.createRadialGradient(c.x, c.y, 2, c.x, c.y, 46);
    g.addColorStop(0, "rgba(255,200,120,0.5)"); g.addColorStop(1, "rgba(255,200,120,0)");
    ctx.fillStyle = g; ctx.fillRect(c.x - 46, c.y - 46, 92, 92);
  }
}

function drawPlan(ctx) {
  const plan = S.plan;
  if (!plan) return;
  S.ghost = true;
  const tint = plan.refuse ? "#e0705a" : (plan.tint || "#3fc9b8");
  ctx.globalAlpha = 0.5;
  for (const b of plan.boxes || []) box(ctx, b.x, b.z, b.x + 1, b.z + 1, b.y0, b.y1, b.colour || tint, b.colour || tint, null, "#e1c682");
  for (const p of plan.pieces || []) drawPiece(ctx, p, tint, "#e1c682");
  ctx.globalAlpha = 1;
  S.ghost = false;
}

function drawAim(ctx) {
  const a = S.aim;
  if (!a || !a.poly) return;
  ctx.lineWidth = 2; poly(ctx, a.poly, null, "#e1c682"); ctx.lineWidth = 1;
}

// ---------------------------------------------------------------- picking

function inside(pts, x, y) {
  let r = false;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const a = pts[i], b = pts[j];
    if ((a.y > y) !== (b.y > y) && x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x) r = !r;
  }
  return r;
}

function aimAt(sx, sy) {
  let hit = null;
  for (let i = S.polys.length - 1; i >= 0; i--) {
    const p = S.polys[i];
    if (p.meta !== null && inside(p.pts, sx, sy)) { hit = p; break; }
  }
  if (!hit) return null;
  const m = hit.meta;
  if (m.piece && m.x === undefined) return { type: "piece", piece: m.piece, poly: hit.pts };
  if (m.cut && m.face === "top") return { type: "cut", poly: hit.pts };
  const c = cell(m.x, m.z);
  if (m.face === "top") {
    const p = onPlane(sx, sy, m.y1);
    return { type: "top", x: m.x, z: m.z, level: m.y1, px: p.x, pz: p.z, under: underRoof(c, m.y1), block: m.block, poly: hit.pts };
  }
  const nx = m.face === "px" ? 1 : 0, nz = m.face === "pz" ? 1 : 0;
  if (!cell(m.x + nx, m.z + nz)) return null;
  const o = origin();
  let y;
  if (nx) { const zz = (m.x + 1) - (sx - o.x) / (TW / 2); y = (o.y + ((m.x + 1) + zz) * TH / 2 - sy) / HS; }
  else { const xx = (m.z + 1) + (sx - o.x) / (TW / 2); y = (o.y + (xx + m.z + 1) * TH / 2 - sy) / HS; }
  const band = Math.max(m.y0, Math.min(m.y1 - BLOCK, Math.floor((y - m.y0) / BLOCK) * BLOCK + m.y0));
  return { type: "side", x: m.x, z: m.z, nx, nz, band, top: m.y1, block: m.block, poly: hit.pts };
}

// The figure's facing toward a column: the dominant axis of the way there.
function facing(x, z) {
  const dx = x + 0.5 - S.figure.x, dz = z + 0.5 - S.figure.z;
  return Math.abs(dx) >= Math.abs(dz) ? { x: Math.sign(dx) || 1, z: 0 } : { x: 0, z: Math.sign(dz) || 1 };
}
