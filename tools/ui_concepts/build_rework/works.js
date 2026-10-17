"use strict";
// Every work answers one gesture grammar: click = one, straight drag = a
// line from the aimed cell toward the pointer, closed loop = an area at the
// aimed level. A wall face aims sideways, a top face downward.

const m = steps => (steps * STEP_M).toFixed(2).replace(".", ",") + " m";
const H = w => S.height[w.id] ?? w.defH;
const Wd = w => S.width[w.id] ?? w.defW ?? 1;
const SL = w => S.slope[w.id] ?? w.defSlope ?? 0;
let pieceIds = 1;

function cellsOf(g, aim, width, startFront) {
  if (g.kind === "click") {
    const x = startFront && aim.type === "wall" ? aim.x + aim.nx : aim.x, z = startFront && aim.type === "wall" ? aim.z + aim.nz : aim.z;
    return { cells: cell(x, z) ? [{ x, z, k: 0 }] : [], dir: aim.type === "wall" ? { x: aim.nx, z: aim.nz } : rotDir() };
  }
  if (g.kind === "loop") return { cells: loopCells(g.pts), dir: rotDir() };
  return lineCells(g.s, g.e, width);
}

function rotDir() { return [{ x: 1, z: 0 }, { x: 0, z: 1 }, { x: -1, z: 0 }, { x: 0, z: -1 }][S.rot % 4]; }

// Build up to `target`: open ground rises, tunnel air and plate tops get plate columns.
function raisePlan(cells, base, target, mat, built) {
  const boxes = [], ops = [];
  for (const q of cells) {
    const c = cell(q.x, q.z);
    if (underRoof(c, base)) {
      const top = Math.min(target, c.hollow.c);
      if (top > base && !c.plates.some(p => p.b < top && p.t > base)) { boxes.push({ ...q, y0: base, y1: top, colour: colour(mat) }); ops.push(() => c.plates.push({ b: base, t: top, mat })); }
    } else if (plateTop(c, base)) {
      boxes.push({ ...q, y0: base, y1: target, colour: colour(mat) }); ops.push(() => c.plates.push({ b: base, t: target, mat }));
    } else if ((!c.hollow || base >= c.hollow.c) && c.h < target && c.h >= base - 16) {
      boxes.push({ ...q, y0: c.h, y1: target, colour: colour(mat) });
      ops.push(() => Object.assign(c, { h: target, built, mat: built ? mat : c.mat, top: built ? c.top : c.top }));
    }
  }
  return { boxes, apply: () => ops.forEach(f => f()) };
}

function cutPlan(cells, target, removePlatesAt) {
  const boxes = [], ops = [];
  for (const q of cells) {
    const c = cell(q.x, q.z);
    if (removePlatesAt !== undefined) {
      const ps = c.plates.filter(p => p.t > removePlatesAt - 1 && p.b <= removePlatesAt + 10);
      for (const p of ps) { boxes.push({ ...q, y0: p.b, y1: p.t }); ops.push(() => c.plates.splice(c.plates.indexOf(p), 1)); }
      continue;
    }
    if (c.h > target) {
      boxes.push({ ...q, y0: target, y1: c.h });
      ops.push(() => {
        if (c.hollow && target < c.hollow.c + 2) { c.h = Math.min(c.hollow.f, target); c.hollow = null; } else c.h = target;
        c.plates = c.plates.filter(p => p.b < c.h);
      });
    }
  }
  return { boxes, apply: () => ops.forEach(f => f()) };
}

function ledgePlan(aim, g, w, thickness, mat) {
  const top = aim.level, bottom = top - thickness;
  const r = g.kind === "click" ? { cells: [{ x: aim.x + aim.nx, z: aim.z + aim.nz, k: 0 }] } :
    g.kind === "loop" ? { cells: loopCells(g.pts) } : lineCells(g.s, g.e, Wd(w));
  const boxes = [], ops = [];
  let refuse = null;
  for (const q of r.cells) {
    const c = cell(q.x, q.z);
    if (!c || (q.x === aim.x && q.z === aim.z)) continue;
    const reach = Math.abs(q.x - aim.x) * Math.abs(aim.nx || 1) + Math.abs(q.z - aim.z);
    if (Math.max(Math.abs(q.x - aim.x), Math.abs(q.z - aim.z)) > 12) { refuse = "über 6 m Überhang"; continue; }
    if ((!c.hollow && c.h > bottom) || c.plates.some(p => p.b < top && p.t > bottom)) continue;
    if (c.hollow && (top > c.hollow.c || bottom < c.hollow.f)) continue;
    boxes.push({ ...q, y0: bottom, y1: top, colour: colour(mat) }); ops.push(() => c.plates.push({ b: bottom, t: top, mat }));
    void reach;
  }
  return { boxes, refuse, apply: () => ops.forEach(f => f()),
    info: `Sims/Steg aus der Wand · Oberkante ${m(top)} · ${boxes.length} Felder` };
}

function newPiece(p) { return { id: pieceIds++, ...p }; }

// ---------------------------------------------------------------- works

const WORKS = [
  { id: "shape_free", group: "Formen · Vorlage", label: "Frei", hint: "Klick · Linie · Schleife · Wand", defH: 4, param: "height",
    plan(aim, g) {
      if (aim.type === "wall") return ledgePlan(aim, g, this, 2, S.mat);
      const r = cellsOf(g, aim, Wd(this));
      const p = raisePlan(r.cells, aim.level, aim.level + H(this), S.mat, true);
      return { ...p, info: `${g.kind === "loop" ? "Fläche" : g.kind === "line" ? "Linie" : "Säule"} auf ${m(aim.level + H(this))} · Breite ${m(Wd(this) * 2)}` };
    } },
  { id: "shape_wall", group: "Formen · Vorlage", label: "Mauer", hint: "Linie · Schleife = Ring", defH: 8, param: "height",
    plan(aim, g) {
      if (aim.type !== "top") return { refuse: "Mauer setzt auf einer Oberseite an" };
      const cells = g.kind === "loop" ? ringCells(g.pts) : cellsOf(g, aim, Wd(this)).cells;
      return { ...raisePlan(cells, aim.level, aim.level + H(this), S.mat, true), info: `Mauer ${m(H(this))} hoch, ${g.kind === "loop" ? "als Ring" : "gerade"}` };
    } },
  { id: "shape_pillar", group: "Formen · Vorlage", label: "Säule", hint: "Klick", defH: 8, param: "height",
    plan(aim, g) {
      if (aim.type !== "top") return { refuse: "Säule setzt auf einer Oberseite an" };
      return { ...raisePlan([{ x: aim.x, z: aim.z, k: 0 }], aim.level, aim.level + H(this), S.mat, true), info: `Säule ${m(H(this))}` };
    } },
  { id: "shape_stairs", group: "Formen · Vorlage", label: "Treppe", hint: "Linie: Länge · Rad: Steigung", defSlope: 2, param: "slope",
    plan(aim, g) { return slopePlan(this, aim, g, "Treppe"); } },
  { id: "shape_ramp", group: "Formen · Vorlage", label: "Rampe", hint: "Linie: Länge · Rad: Steigung", defSlope: 1, param: "slope",
    plan(aim, g) { return slopePlan(this, aim, g, "Rampe"); } },
  { id: "shape_level", group: "Formen · Vorlage", label: "Planieren", hint: "Schleife · Linie", defW: 2,
    plan(aim, g) {
      if (aim.type !== "top") return { refuse: "Planieren setzt auf einer Oberseite an" };
      const r = cellsOf(g, aim, Wd(this));
      const up = raisePlan(r.cells, aim.level, aim.level, S.mat, true), down = cutPlan(r.cells, aim.level);
      const lift = raisePlan(r.cells.filter(q => cell(q.x, q.z).h < aim.level), cell(aim.x, aim.z).h, aim.level, S.mat, true);
      return { boxes: [...down.boxes, ...lift.boxes], apply: () => { down.apply(); lift.apply(); up.apply(); }, info: `planiert auf ${m(aim.level)}` };
    } },
  { id: "dissolve", group: "Auflösen", label: "Auflösen", hint: "Klick · Linie · Schleife · Wand · Bauteil", defH: 4, param: "height",
    plan(aim, g) {
      if (aim.type === "piece") {
        const p = S.world.pieces.find(q => q.id === aim.piece);
        return { pieces: [p], apply: () => S.world.pieces.splice(S.world.pieces.indexOf(p), 1), info: "Bauteil zurück (100 %)" };
      }
      if (aim.type === "wall") {
        const r = g.kind === "click" ? { cells: [{ x: aim.x, z: aim.z, k: 0 }] } : g.kind === "loop" ? { cells: loopCells(g.pts) } : lineCells(g.s, g.e, Wd(this));
        if (aim.under) return { refuse: "Tunnelwand aus Fels: mit Graben" };
        return { ...cutPlan(r.cells, aim.floor), info: `offener Schnitt in die Wand bis ${m(aim.floor)} (kein Dach, anders als Graben)` };
      }
      const r = cellsOf(g, aim, Wd(this));
      if (aim.under) {
        const p = cutPlan(r.cells, 0, aim.level);
        return p.boxes.length ? { ...p, info: "nimmt Gebautes im Tunnel" } : { refuse: "Fels im Tunnel: mit Graben" };
      }
      return { ...cutPlan(r.cells, aim.level - H(this)), info: `hebt aus bis ${m(aim.level - H(this))}` };
    } },
  { id: "dig", group: "Graben", label: "Graben", hint: "Wand: Gang · Schleife: Kammer", defW: 3, defSlope: 0, param: "slope",
    plan(aim, g) {
      if (aim.type === "piece") return { refuse: "Graben zielt nicht auf Gebautes" };
      const floor = aim.type === "wall" ? aim.floor : aim.level - 10;
      const r = g.kind === "loop" ? { cells: loopCells(g.pts) } : g.kind === "click" ? { cells: [{ x: aim.x, z: aim.z, k: 0 }] } : lineCells(g.s, g.e, Wd(this));
      const boxes = [], ops = [], track = [];
      for (const q of r.cells) {
        const c = cell(q.x, q.z), f = floor + (g.kind === "line" ? SL(this) * q.k : 0);
        if (c.hollow && c.hollow.f === f) continue;
        if (c.h <= f) continue;
        if (c.h >= f + 12) { boxes.push({ ...q, y0: f, y1: f + 10 }); ops.push(() => { c.hollow = { f, c: f + 10 }; }); }
        else { boxes.push({ ...q, y0: f, y1: c.h }); ops.push(() => { c.h = f; c.hollow = null; }); }
      }
      if (g.kind === "line") { track.push({ x: g.s.x, z: g.s.z, y: floor }); track.push({ x: g.e.x, z: g.e.z, y: floor + SL(this) * r.length }); }
      return { boxes, track, apply: () => ops.forEach(f => f()), info: `${g.kind === "loop" ? "Kammer" : "Gang"} · Breite ${m(Wd(this) * 2)} · Steigung ${SL(this) * 0.25 * 2 > 0 ? "+" : ""}${(SL(this) * 0.25).toFixed(2).replace(".", ",")} m je 0,5 m` };
    } },
  { id: "b_plate", group: "Bauten", label: "Platte", hint: "Schleife · Linie = Steg · Wand = Sims", defH: 8, param: "height",
    plan(aim, g) {
      if (aim.type === "wall") return ledgePlan(aim, g, this, 1, "planks");
      if (aim.type !== "top") return { refuse: "Platte setzt auf einer Fläche an" };
      const top = aim.under ? Math.min(aim.level + H(this), cell(aim.x, aim.z).hollow.c) : aim.level + H(this);
      const r = cellsOf(g, aim, Wd(this));
      const boxes = [], ops = [];
      for (const q of r.cells) {
        const c = cell(q.x, q.z);
        if ((!c.hollow && c.h > top - 1) || c.plates.some(p => p.b < top && p.t > top - 1)) continue;
        if (c.hollow && aim.under && (top > c.hollow.c || top - 1 < c.hollow.f)) continue;
        if (c.hollow && !aim.under && top - 1 < c.h && c.h > top - 1) continue;
        boxes.push({ ...q, y0: top - 1, y1: top, colour: colour("planks") }); ops.push(() => c.plates.push({ b: top - 1, t: top, mat: "planks" }));
      }
      return { boxes, apply: () => ops.forEach(f => f()), info: `Platte, Oberkante ${m(top)}${aim.under ? " (unter der Tunneldecke begrenzt)" : ""}` };
    } },
  { id: "b_door", group: "Bauten", label: "Tür", hint: "Mauerfläche (schneidet die Öffnung)",
    plan(aim, g) {
      if (aim.type !== "wall" || !aim.built) return { refuse: "Tür zielt auf eine gebaute Mauerfläche" };
      const along = aim.nx ? { x: 0, z: 1 } : { x: 1, z: 0 };
      const second = aim.u > 0.5 ? 1 : -1;
      const cs = [cell(aim.x, aim.z), cell(aim.x + along.x * second, aim.z + along.z * second)];
      if (cs.some(c => !c || !c.built || c.h < aim.floor + 8)) return { refuse: "Mauer zu kurz oder zu niedrig (Tür 1 m breit, 2 m hoch)" };
      const p = newPiece({ kind: "door", x: cs[1].x > cs[0].x || cs[1].z > cs[0].z ? cs[1].x : cs[0].x, z: cs[1].x > cs[0].x || cs[1].z > cs[0].z ? cs[1].z : cs[0].z,
        cells: cs.map(c => ({ x: c.x, z: c.z })), y: aim.floor, along: aim.nx ? "z" : "x" });
      const cutBoxes = cs.map(c => ({ x: c.x, z: c.z, y0: aim.floor, y1: c.h }));
      return { boxes: cutBoxes, pieces: [p], apply: () => { cs.forEach(c => { c.h = aim.floor; c.built = false; }); S.world.pieces.push(p); },
        info: "Tür in die Mauer: die Öffnung wird mitgeschnitten (Mauerstoff zurück)" };
    } },
  { id: "b_window", group: "Bauten", label: "Fenster", hint: "Mauerfläche",
    plan(aim) {
      if (aim.type !== "wall" || !aim.built) return { refuse: "Fenster zielt auf eine gebaute Mauerfläche" };
      if (aim.top < aim.floor + 8) return { refuse: "Mauer unter 2 m" };
      const p = newPiece({ kind: "window", x: aim.x, z: aim.z, nx: aim.nx, nz: aim.nz, y: aim.floor + 4 });
      return { pieces: [p], apply: () => S.world.pieces.push(p), info: "Fenster, Brüstung 1 m" };
    } },
  { id: "b_fence", group: "Bauten", label: "Zaun", hint: "Linie · Schleife = Ring",
    plan(aim, g) {
      if (aim.type !== "top") return { refuse: "Zaun setzt auf einer Oberseite an" };
      const cells = g.kind === "loop" ? ringCells(g.pts) : cellsOf(g, aim, 1).cells;
      const ps = cells.map(q => newPiece({ kind: "fence", x: q.x, z: q.z, y: floorAt(cell(q.x, q.z), aim.level) }));
      return { pieces: ps, apply: () => S.world.pieces.push(...ps), info: `Zaun · ${ps.length} Felder` };
    } },
  { id: "b_ladder", group: "Bauten", label: "Leiter", hint: "Wandfläche (Länge automatisch)",
    plan(aim) {
      if (aim.type !== "wall") return { refuse: "Leiter hängt an einer Wandfläche" };
      if (aim.top - aim.floor < 4) return { refuse: "Wand unter 1 m" };
      const front = cell(aim.x + aim.nx, aim.z + aim.nz);
      if (front.hollow && aim.top >= front.hollow.c) return { refuse: "keine Kante: die Wand endet an der Tunneldecke" };
      const p = newPiece({ kind: "ladder", x: aim.x, z: aim.z, nx: aim.nx, nz: aim.nz, y0: aim.floor, y1: aim.top });
      return { pieces: [p], apply: () => S.world.pieces.push(p), info: `Leiter ${m(aim.top - aim.floor)} bis zur Kante` };
    } },
  { id: "b_stairs", group: "Bauten", label: "Holztreppe", hint: "Linie: Richtung · Höhe automatisch", defH: 8,
    plan(aim, g) {
      if (aim.type !== "top") return { refuse: "Treppe setzt auf einer Oberseite an" };
      const dir = g.kind === "line" ? lineCells(g.s, g.e, 1).dir : rotDir();
      const sx = Math.sign(Math.round(dir.x)), sz = Math.sign(Math.round(dir.z)) * (Math.round(dir.x) ? 0 : 1);
      let target = aim.level + H(this);
      for (let k = 1; k <= 10; k++) { const c = cell(aim.x + sx * k, aim.z + sz * k); if (c && floorAt(c, 99) > aim.level) { target = floorAt(c, 99); break; } }
      const n = Math.max(1, Math.round((target - aim.level) / 2));
      const ps = [];
      for (let k = 0; k < n; k++) ps.push(newPiece({ kind: "stair", x: aim.x + sx * k, z: aim.z + sz * k, y: aim.level + 2 * (k + 1) }));
      return { pieces: ps, apply: () => S.world.pieces.push(...ps), info: `Holztreppe bis ${m(target)} (bis zur nächsten Kante voraus)` };
    } },
  { id: "f_lamp", group: "Einrichten", label: "Lampe", hint: "Klick auf Oberseite",
    plan(aim) {
      if (aim.type !== "top") return { refuse: "Lampe steht auf einer Oberseite" };
      const c = cell(aim.x, aim.z);
      if (aim.under && c.hollow.c - aim.level < 6) return { refuse: "zu hoch für den Tunnel" };
      const p = newPiece({ kind: "lamp", x: aim.x, z: aim.z, y: aim.level });
      return { pieces: [p], apply: () => S.world.pieces.push(p), info: "Stehlampe 1,5 m" };
    } },
  { id: "f_picture", group: "Einrichten", label: "Bild", hint: "Wandfläche",
    plan(aim) {
      if (aim.type !== "wall") return { refuse: "Bild hängt an einer Wandfläche" };
      const p = newPiece({ kind: "picture", x: aim.x, z: aim.z, nx: aim.nx, nz: aim.nz, y: Math.max(aim.floor + 4, Math.min(aim.level, aim.top - 3)) });
      return { pieces: [p], apply: () => S.world.pieces.push(p), info: "Bild an der Wand" };
    } },
];

function slopePlan(w, aim, g, name) {
  if (aim.type !== "top") return { refuse: `${name} setzt auf einer Oberseite an` };
  const r = g.kind === "click" ? { cells: [{ x: aim.x, z: aim.z, k: 0 }], length: 0 } : lineCells(g.s, g.e, Wd(w));
  const boxes = [], ops = [];
  for (const q of r.cells) {
    const t = aim.level + SL(w) * (q.k + 1);
    const sub = raisePlan([q], aim.level, t, S.mat, true);
    boxes.push(...sub.boxes); ops.push(sub.apply);
  }
  const rise = SL(w) * Math.max(1, Math.round(r.length));
  return { boxes, apply: () => ops.forEach(f => f()), info: `${name} · Steigung ${(SL(w) * 0.25).toFixed(2).replace(".", ",")} m je 0,5 m · Länge ${m(Math.round(r.length) * 2)} → Höhe +${m(rise)}` };
}

const work = () => WORKS.find(w => w.id === S.work);
