"use strict";
// Build rework concept: an iso stage of 0.5 m columns in 0.25 m steps.
// Picking walks the drawn polygons front to back, so a face is aimed only
// where it is really seen (as the game's ray does).

const N = 26, TW = 40, TH = 20, HS = 9;
const COL_M = 0.5, STEP_M = 0.25;
const COLOURS = {
  grass: "#5f7d3c", earth: "#7e583a", stone: "#8a8e96", rock: "#6d707a", cut: "#34333f",
  stone_brick: "#7e828c", planks: "#925f36", cobblestone: "#767a84", glass: "#96dce6",
  copper_sheet: "#c8743a", wood: "#8c5c34",
};
const S = {
  scene: "surface", world: null, undo: [], work: "shape_free", mat: "stone_brick",
  width: {}, height: {}, slope: {}, rot: 0, snap: false,
  aim: null, drag: null, hover: null, plan: null, polys: [],
};

const canvas = () => document.getElementById("stage");
const origin = () => ({ x: canvas().width / 2, y: 262 });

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
    const c = { x, z, h: 8, top: "grass", side: "earth", built: false, mat: null, hollow: null, plates: [] };
    if (scene === "surface") {
      if (x < 8 || z < 6) Object.assign(c, { h: 20, top: "stone", side: "rock" });
      if (x >= 18 && x <= 21 && z >= 19 && z <= 22) c.h = 10;
      if (z === 15 && x >= 13 && x <= 19) Object.assign(c, { h: 16, built: true, mat: "stone_brick" });
    } else {
      if ((x < 14 && z < 23) || z < 10) Object.assign(c, { h: 28, top: "stone", side: "rock" });
      const corridor = x >= 4 && x <= 13 && z >= 15 && z <= 17;
      const chamber = x >= 2 && x <= 8 && z >= 11 && z <= 20;
      if (corridor || chamber) c.hollow = { f: 8, c: 18 };
    }
    w.cells.push(c);
  }
  // The tunnel view of the game hides what stands more than 1.5 m over the
  // floor round the figure; the concept cuts lower so the floor reads.
  if (scene === "tunnel") w.cut = { x0: 0, x1: 13, z0: 10, z1: 22, y: 10 };
  return w;
}

const cell = (x, z) => (x >= 0 && z >= 0 && x < N && z < N) ? S.world.cells[x * N + z] : null;
const underRoof = (c, level) => !!(c && c.hollow && level >= c.hollow.f && level < c.hollow.c);
const plateTop = (c, level) => c.plates.find(p => p.t === level);

// The walkable floor a body stands on at a column, near a level.
function floorAt(c, level) {
  if (!c) return null;
  if (c.hollow && level < c.hollow.c) {
    const p = c.plates.filter(p => p.b >= c.hollow.f && p.t <= level).sort((a, b) => b.t - a.t)[0];
    return p ? p.t : c.hollow.f;
  }
  const p = c.plates.filter(p => p.t <= level + 1 && p.b >= c.h).sort((a, b) => b.t - a.t)[0];
  return p ? p.t : c.h;
}

function solids(c) {
  const out = [];
  const g = (y0, y1) => out.push({ y0, y1, top: c.built ? c.mat : c.top, side: c.built ? c.mat : c.side, ground: true });
  if (c.hollow) { g(0, c.hollow.f); if (c.h > c.hollow.c) g(c.hollow.c, c.h); }
  else g(0, c.h);
  for (const p of c.plates) out.push({ y0: p.b, y1: p.t, top: p.mat, side: p.mat, plate: true });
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

function snapshot() { S.undo.push(JSON.stringify(S.world)); if (S.undo.length > 40) S.undo.shift(); }
function undo() { if (S.undo.length) { S.world = JSON.parse(S.undo.pop()); render(); } }

// ---------------------------------------------------------------- drawing

function shade(hex, f) {
  const n = parseInt(hex.slice(1), 16);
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

function box(ctx, x0, z0, x1, z1, y0, y1, top, side, meta, alpha, rim) {
  ctx.globalAlpha = alpha ?? 1;
  const P = (x, z, y) => project(x, z, y);
  const line = rim ? null : "rgba(0,0,0,0.25)";
  poly(ctx, [P(x0, z1, y0), P(x1, z1, y0), P(x1, z1, y1), P(x0, z1, y1)], shade(side, 0.62), line,
    meta ? { ...meta, face: "pz", y0, y1 } : meta);
  poly(ctx, [P(x1, z0, y0), P(x1, z1, y0), P(x1, z1, y1), P(x1, z0, y1)], shade(side, 0.78), line,
    meta ? { ...meta, face: "px", y0, y1 } : meta);
  poly(ctx, [P(x0, z0, y1), P(x1, z0, y1), P(x1, z1, y1), P(x0, z1, y1)], top === "cut" ? COLOURS.cut : shade(top, 1), rim || line,
    meta ? { ...meta, face: "top", y0, y1 } : meta);
  ctx.globalAlpha = 1;
}

const colour = id => COLOURS[id] || id;

function render() {
  const cv = canvas(), ctx = cv.getContext("2d");
  ctx.clearRect(0, 0, cv.width, cv.height);
  ctx.lineWidth = 1;
  S.polys = [];
  const order = [...S.world.cells].sort((a, b) => (a.x + a.z) - (b.x + b.z) || a.x - b.x);
  for (const c of order) {
    for (const s of solids(c)) {
      const meta = { x: c.x, z: c.z, cut: !!s.cut, plate: !!s.plate, built: !!(s.plate || c.built) };
      box(ctx, c.x, c.z, c.x + 1, c.z + 1, s.y0, s.y1, s.cut && !s.plate ? "cut" : colour(s.top), colour(s.side), meta);
    }
    for (const p of S.world.pieces) if (p.x === c.x && p.z === c.z) drawPiece(ctx, p, 1);
  }
  drawPlan(ctx);
  drawAim(ctx);
}

function facePoint(x, z, nx, nz, u, y) {
  // A point on the camera-facing face of column (x, z): u runs 0..1 along it.
  return nx ? project(x + 1, z + u, y) : project(x + u, z + 1, y);
}

function drawPiece(ctx, p, alpha, tint) {
  ctx.globalAlpha = alpha;
  const wood = tint || COLOURS.planks;
  if (p.kind === "door") {
    for (const q of p.cells) {
      if (p.along === "x") box(ctx, q.x, q.z + 0.4, q.x + 1, q.z + 0.6, p.y, p.y + 8, wood, shade(wood, 0.8), { piece: p.id }, alpha);
      else box(ctx, q.x + 0.4, q.z, q.x + 0.6, q.z + 1, p.y, p.y + 8, wood, shade(wood, 0.8), { piece: p.id }, alpha);
    }
  } else if (p.kind === "window") {
    const a = facePoint(p.x, p.z, p.nx, p.nz, 0.1, p.y), b = facePoint(p.x, p.z, p.nx, p.nz, 0.9, p.y),
      c = facePoint(p.x, p.z, p.nx, p.nz, 0.9, p.y + 4), d = facePoint(p.x, p.z, p.nx, p.nz, 0.1, p.y + 4);
    poly(ctx, [a, b, c, d], tint || "rgba(150,220,230,0.85)", "#4a3020", { piece: p.id });
  } else if (p.kind === "fence") {
    box(ctx, p.x + 0.42, p.z + 0.42, p.x + 0.58, p.z + 0.58, p.y, p.y + 4, wood, wood, { piece: p.id }, alpha);
    box(ctx, p.x, p.z + 0.46, p.x + 1, p.z + 0.54, p.y + 2.6, p.y + 3.1, wood, wood, null, alpha);
  } else if (p.kind === "ladder") {
    ctx.strokeStyle = tint || "#c9a46a"; ctx.lineWidth = 2;
    for (const u of [0.2, 0.8]) { const a = facePoint(p.x, p.z, p.nx, p.nz, u, p.y0), b = facePoint(p.x, p.z, p.nx, p.nz, u, p.y1);
      ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke(); }
    for (let y = p.y0 + 1; y < p.y1; y += 2) { const a = facePoint(p.x, p.z, p.nx, p.nz, 0.2, y), b = facePoint(p.x, p.z, p.nx, p.nz, 0.8, y);
      ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke(); }
    ctx.lineWidth = 1;
    if (!S.ghost) S.polys.push({ pts: [facePoint(p.x, p.z, p.nx, p.nz, 0.1, p.y0), facePoint(p.x, p.z, p.nx, p.nz, 0.9, p.y0),
      facePoint(p.x, p.z, p.nx, p.nz, 0.9, p.y1), facePoint(p.x, p.z, p.nx, p.nz, 0.1, p.y1)], meta: { piece: p.id } });
  } else if (p.kind === "stair") {
    box(ctx, p.x, p.z, p.x + 1, p.z + 1, p.y - 0.6, p.y, wood, shade(wood, 0.6), { piece: p.id }, alpha);
  } else if (p.kind === "lamp") {
    box(ctx, p.x + 0.44, p.z + 0.44, p.x + 0.56, p.z + 0.56, p.y, p.y + 5, "#3a2a1c", "#3a2a1c", { piece: p.id }, alpha);
    const c = project(p.x + 0.5, p.z + 0.5, p.y + 5.6);
    const g = ctx.createRadialGradient(c.x, c.y, 2, c.x, c.y, 40);
    g.addColorStop(0, "rgba(255,200,120,0.55)"); g.addColorStop(1, "rgba(255,200,120,0)");
    ctx.fillStyle = g; ctx.fillRect(c.x - 40, c.y - 40, 80, 80);
    ctx.fillStyle = tint || "#ffd27a"; ctx.fillRect(c.x - 4, c.y - 5, 8, 8);
  } else if (p.kind === "picture") {
    const a = facePoint(p.x, p.z, p.nx, p.nz, 0.15, p.y), b = facePoint(p.x, p.z, p.nx, p.nz, 0.85, p.y),
      c = facePoint(p.x, p.z, p.nx, p.nz, 0.85, p.y + 2.4), d = facePoint(p.x, p.z, p.nx, p.nz, 0.15, p.y + 2.4);
    poly(ctx, [a, b, c, d], tint || "#3f6d7a", "#c9a46a", { piece: p.id });
  }
  ctx.globalAlpha = 1;
}

function drawPlan(ctx) {
  const plan = S.plan;
  if (!plan) return;
  S.ghost = true;
  for (const b of plan.boxes || []) {
    const fill = plan.refuse ? "#e0705a" : (b.colour || "#3fc9b8");
    box(ctx, b.x, b.z, b.x + 1, b.z + 1, b.y0, b.y1, fill, fill, null, 0.45, "#e1c682");
  }
  for (const p of plan.pieces || []) drawPiece(ctx, p, 0.6, plan.refuse ? "#e0705a" : "#3fc9b8");
  S.ghost = false;
  if (plan.track) {
    ctx.strokeStyle = "#e1c682"; ctx.setLineDash([5, 4]); ctx.beginPath();
    plan.track.forEach((q, i) => { const s = project(q.x, q.z, q.y); i ? ctx.lineTo(s.x, s.y) : ctx.moveTo(s.x, s.y); });
    ctx.stroke(); ctx.setLineDash([]);
  }
}

function drawAim(ctx) {
  const a = S.drag ? S.drag.aim : S.aim;
  if (!a || a.type === "cut" || a.type === "piece") return;
  // the hovered face in gold
  const f = S.polys.find(p => p.meta && p.meta.x === a.x && p.meta.z === a.z && p.meta.face === a.face && p.meta.y1 === a.y1);
  if (f) { ctx.lineWidth = 2; poly(ctx, f.pts, null, "#e1c682"); ctx.lineWidth = 1; }
  // the crystal: on a wall it sits on the face, turned into it; on a top it hangs over the cell
  let c;
  if (a.type === "wall") c = facePoint(a.x, a.z, a.nx, a.nz, a.u, a.level);
  else c = project(a.x + 0.5, a.z + 0.5, a.level + 3);
  const off = a.type === "wall" ? (a.nx ? { x: 9, y: 4 } : { x: -9, y: 4 }) : { x: 0, y: 0 };
  const cx = c.x + off.x, cy = c.y + off.y;
  const g = ctx.createRadialGradient(cx, cy, 1, cx, cy, 22);
  g.addColorStop(0, "rgba(63,201,184,0.6)"); g.addColorStop(1, "rgba(63,201,184,0)");
  ctx.fillStyle = g; ctx.fillRect(cx - 22, cy - 22, 44, 44);
  ctx.fillStyle = "#7ff0e0"; ctx.strokeStyle = "#1c6f66";
  ctx.beginPath(); ctx.moveTo(cx, cy - 8); ctx.lineTo(cx + 5, cy); ctx.lineTo(cx, cy + 8); ctx.lineTo(cx - 5, cy); ctx.closePath();
  ctx.fill(); ctx.stroke();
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

function pick(sx, sy) {
  for (let i = S.polys.length - 1; i >= 0; i--) {
    const p = S.polys[i];
    if (p.meta !== null && inside(p.pts, sx, sy)) return p.meta;
  }
  return null;
}

function aimAt(sx, sy) {
  const m = pick(sx, sy);
  if (!m) return null;
  if (m.piece !== undefined) return { type: "piece", piece: m.piece, x: -1, z: -1 };
  if (m.cut && m.face === "top") return { type: "cut", x: m.x, z: m.z, face: m.face, y1: m.y1 };
  const c = cell(m.x, m.z);
  if (m.face === "top") {
    const surf = m.plate ? "Plattenoberseite" : (c.hollow && m.y1 === c.hollow.f ? "Tunnelboden" : (c.built ? "Mauerkrone" : "Boden"));
    return { type: "top", x: m.x, z: m.z, face: "top", y1: m.y1, level: m.y1, surface: surf, under: underRoof(c, m.y1) };
  }
  const nx = m.face === "px" ? 1 : 0, nz = m.face === "pz" ? 1 : 0;
  const o = origin();
  let u, y;
  if (nx) { const zz = (m.x + 1) - (sx - o.x) / (TW / 2); u = zz - m.z; y = (o.y + ((m.x + 1) + zz) * TH / 2 - sy) / HS; }
  else { const xx = (m.z + 1) + (sx - o.x) / (TW / 2); u = xx - m.x; y = (o.y + (xx + m.z + 1) * TH / 2 - sy) / HS; }
  const level = Math.max(m.y0, Math.min(m.y1, Math.round(y)));
  const front = cell(m.x + nx, m.z + nz);
  if (!front) return null;
  const floor = floorAt(front, level);
  const tunnel = !!(c.hollow || (front && front.hollow));
  const surf = m.plate ? "Plattenkante" : (c.built ? "Mauerfläche" : (tunnel ? "Tunnelwand" : "Klippenwand"));
  return { type: "wall", x: m.x, z: m.z, face: m.face, y1: m.y1, nx, nz, u: Math.max(0.1, Math.min(0.9, u)), level,
    floor, top: m.cut ? Math.min(c.h, front.hollow ? front.hollow.c : c.h) : m.y1, surface: surf, built: !!(m.built), under: front ? underRoof(front, floor) : false };
}

// ---------------------------------------------------------------- gesture

const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

function gesture(d) {
  const s = d.pts[0], e = d.pts[d.pts.length - 1];
  let far = 0, len = 0;
  for (let i = 1; i < d.pts.length; i++) { len += dist(d.pts[i - 1], d.pts[i]); far = Math.max(far, dist(s, d.pts[i])); }
  if (far < 0.7) return { kind: "click", s, e };
  if (len >= 6 && dist(s, e) <= 1.3 && far >= 2) return { kind: "loop", s, e, pts: d.pts };
  let end = e;
  if (S.snap) {
    const ang = Math.atan2(e.z - s.z, e.x - s.x), step = Math.PI / 4, L = dist(s, e);
    const a = Math.round(ang / step) * step;
    end = { x: s.x + Math.cos(a) * L, z: s.z + Math.sin(a) * L };
  }
  return { kind: "line", s, e: end };
}

function lineCells(s, e, width) {
  let dx = e.x - s.x, dz = e.z - s.z;
  const L = Math.hypot(dx, dz);
  if (L < 1e-6) { dx = 1; dz = 0; } else { dx /= L; dz /= L; }
  const out = new Map();
  for (let t = 0; t <= L + 1e-6; t += 0.2) for (let k = 0; k < width; k++) {
    const o = k - (width - 1) / 2;
    const x = Math.floor(s.x + dx * t - dz * o), z = Math.floor(s.z + dz * t + dx * o);
    const key = x * 1000 + z;
    if (!out.has(key)) out.set(key, { x, z, k: Math.round(t) });
  }
  return { cells: [...out.values()].filter(q => cell(q.x, q.z)), dir: { x: dx, z: dz }, length: L };
}

function loopCells(pts) {
  const out = new Map();
  const xs = pts.map(p => p.x), zs = pts.map(p => p.z);
  for (let x = Math.floor(Math.min(...xs)); x <= Math.ceil(Math.max(...xs)); x++)
    for (let z = Math.floor(Math.min(...zs)); z <= Math.ceil(Math.max(...zs)); z++) {
      let r = false;
      for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
        const a = pts[i], b = pts[j];
        if ((a.z > z + 0.5) !== (b.z > z + 0.5) && x + 0.5 < (b.x - a.x) * (z + 0.5 - a.z) / (b.z - a.z) + a.x) r = !r;
      }
      if (r && cell(x, z)) out.set(x * 1000 + z, { x, z, k: 0 });
    }
  for (const p of pts) { const x = Math.floor(p.x), z = Math.floor(p.z); if (cell(x, z)) out.set(x * 1000 + z, { x, z, k: 0, rim: true }); }
  return [...out.values()];
}

function ringCells(pts) {
  const out = new Map();
  for (let i = 0; i < pts.length; i++) {
    const a = pts[i], b = pts[(i + 1) % pts.length];
    for (const q of lineCells(a, b, 1).cells) out.set(q.x * 1000 + q.z, { x: q.x, z: q.z, k: 0 });
  }
  return [...out.values()];
}
