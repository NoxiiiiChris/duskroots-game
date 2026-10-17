"use strict";
// Input, the work list, the status line and the two side panels
// (cave memory, ores). The stage itself lives in stage.js and works.js.

const LEDGE_WORKS = ["shape_free", "b_plate"];
const MATERIALS = [["stone_brick", "Steinziegel"], ["planks", "Bretter"], ["cobblestone", "Kopfstein"], ["copper_sheet", "Kupferblech (neu)"]];

function planeLevel(aim) {
  if (aim.type !== "wall") return aim.level;
  return LEDGE_WORKS.includes(S.work) ? aim.level : aim.floor;
}

function startPoint(aim) {
  if (aim.type === "wall" && LEDGE_WORKS.includes(S.work)) return { x: aim.x + aim.nx + 0.5, z: aim.z + aim.nz + 0.5 };
  return { x: aim.x + 0.5, z: aim.z + 0.5 };
}

function canvasPoint(ev) {
  const cv = canvas(), r = cv.getBoundingClientRect();
  return { x: (ev.clientX - r.left) * cv.width / r.width, y: (ev.clientY - r.top) * cv.height / r.height };
}

function replan() {
  S.plan = null;
  const a = S.drag ? S.drag.aim : S.aim;
  if (!a || a.type === "cut") return;
  if (a.type === "piece" && S.work !== "dissolve") { S.plan = { refuse: "Bauteil: mit Auflösen zurücknehmen" }; return; }
  const g = S.drag ? gesture(S.drag) : { kind: "click", s: startPoint(a), e: startPoint(a) };
  S.plan = work().plan(a, g) || null;
  if (S.plan) S.plan.gesture = g.kind;
}

function aimText(a) {
  if (!a) return "kein Ziel";
  if (a.type === "cut") return "Schnittfläche der Tunnelsicht: kein Ziel";
  if (a.type === "piece") return "Ziel: Bauteil";
  if (a.type === "wall") return `Ziel: ${a.surface}, Höhe ${m(a.level)} · Boden davor ${m(a.floor)}${a.under ? " (im Tunnel)" : ""}`;
  return `Ziel: ${a.surface} auf ${m(a.level)}${a.under ? " (unter Tunneldach)" : ""}`;
}

function status() {
  const w = work(), a = S.drag ? S.drag.aim : S.aim, p = S.plan;
  const params = [];
  if (w.param === "height") params.push(`Höhe ${m(H(w))}`);
  if (w.param === "slope") params.push(`Steigung ${SL(w) > 0 ? "+" : ""}${(SL(w) * 0.25).toFixed(2).replace(".", ",")} m`);
  params.push(`Breite ${m(Wd(w) * 2)}`);
  const ges = { click: "Klick", line: "Linie", loop: "Schleife" }[p && p.gesture] || "";
  const what = p ? (p.refuse ? `<span class="warn">✕ ${p.refuse}</span>` : (p.info || "")) : "";
  document.getElementById("status").innerHTML =
    `<b>${w.label}</b> · ${aimText(a)} · ${params.join(" · ")}<br>${ges ? ges + ": " : ""}${what}`;
}

function refresh() { replan(); render(); status(); }

function bindStage() {
  const cv = canvas();
  cv.addEventListener("mousemove", ev => {
    const p = canvasPoint(ev);
    if (S.drag) S.drag.pts.push(onPlane(p.x, p.y, S.drag.level));
    else S.aim = aimAt(p.x, p.y);
    refresh();
  });
  cv.addEventListener("mouseleave", () => { if (!S.drag) { S.aim = null; refresh(); } });
  cv.addEventListener("mousedown", ev => {
    if (ev.button !== 0) return;
    const p = canvasPoint(ev);
    const a = aimAt(p.x, p.y);
    if (!a || a.type === "cut") return;
    S.drag = { aim: a, level: a.type === "piece" ? 0 : planeLevel(a), pts: [a.type === "piece" ? { x: 0, z: 0 } : startPoint(a)] };
    refresh();
  });
  window.addEventListener("mouseup", ev => {
    if (ev.button !== 0 || !S.drag) return;
    replan();
    if (S.plan && !S.plan.refuse && S.plan.apply) { snapshot(); S.plan.apply(); }
    S.drag = null;
    const p = canvasPoint(ev);
    S.aim = aimAt(p.x, p.y);
    render(); S.aim = aimAt(p.x, p.y); refresh();
  });
  cv.addEventListener("contextmenu", ev => { ev.preventDefault(); S.drag = null; refresh(); });
  cv.addEventListener("wheel", ev => {
    ev.preventDefault();
    const w = work(), d = ev.deltaY < 0 ? 1 : -1;
    if (w.param === "height") S.height[w.id] = Math.max(1, Math.min(16, H(w) + d));
    else if (w.param === "slope") S.slope[w.id] = Math.max(-2, Math.min(2, SL(w) + d));
    refresh();
  }, { passive: false });
  window.addEventListener("keydown", ev => {
    const w = work();
    if (ev.key === "Escape") { S.drag = null; refresh(); }
    else if (ev.key === "[" && !S.drag) { S.width[w.id] = Math.max(1, Wd(w) - 1); refresh(); }
    else if (ev.key === "]" && !S.drag) { S.width[w.id] = Math.min(4, Wd(w) + 1); refresh(); }
    else if (ev.key === "r" || ev.key === "R") { S.rot = (S.rot + 1) % 4; refresh(); }
    else if (ev.key === "z" || ev.key === "Z") { undo(); refresh(); }
  });
}

function buildPicker() {
  const box = document.getElementById("picker");
  let html = "", group = "";
  for (const w of WORKS) {
    if (w.group !== group) { group = w.group; html += `<h3>${group}</h3>`; }
    html += `<button data-work="${w.id}" title="${w.hint}">${w.label} <small>${w.hint.split(" · ")[0]}</small></button>`;
  }
  html += "<h3>Material (Formen)</h3>";
  for (const [id, name] of MATERIALS)
    html += `<button data-mat="${id}"><span class="sw" style="background:${colour(id)};width:12px;height:12px"></span> ${name}</button>`;
  html += `<h3>Richtung gerader Züge</h3><button data-snap="false">frei (wie Graben)</button><button data-snap="true">8 Richtungen</button>`;
  box.innerHTML = html;
  box.addEventListener("click", ev => {
    const b = ev.target.closest("button");
    if (!b) return;
    if (b.dataset.work) S.work = b.dataset.work;
    if (b.dataset.mat) S.mat = b.dataset.mat;
    if (b.dataset.snap) S.snap = b.dataset.snap === "true";
    marks(); refresh();
  });
}

function marks() {
  document.querySelectorAll("[data-work]").forEach(b => b.classList.toggle("on", b.dataset.work === S.work));
  document.querySelectorAll("[data-mat]").forEach(b => b.classList.toggle("on", b.dataset.mat === S.mat));
  document.querySelectorAll("[data-snap]").forEach(b => b.classList.toggle("on", (b.dataset.snap === "true") === S.snap));
  document.querySelectorAll("[data-scene]").forEach(b => b.classList.toggle("on", b.dataset.scene === S.scene));
}

function bindScenes() {
  document.querySelectorAll("[data-scene]").forEach(b => b.addEventListener("click", () => {
    if (b.dataset.scene !== "reset") S.scene = b.dataset.scene;
    S.world = makeWorld(S.scene); S.undo = []; S.drag = null; S.aim = null;
    marks(); refresh();
  }));
}

// ---------------------------------------------------------------- cave memory panel

const MEM = { mode: "today" };
const MEM_MODES = [["today", "Heute"], ["built", "A: Gebautes grau mit"], ["all", "B: Gebautes + Fundstücke grau"]];

function drawMemory() {
  const cv = document.getElementById("memory"), ctx = cv.getContext("2d");
  ctx.fillStyle = "#05060c"; ctx.fillRect(0, 0, cv.width, cv.height);
  const tw = 26, th = 13, hs = 6, ox = 290, oy = 40;
  const P = (x, z, y) => ({ x: ox + (x - z) * tw / 2, y: oy + (x + z) * th / 2 - y * hs });
  const lit = (x, z) => Math.hypot(x - 15, z - 6) < 5.5;
  const grey = (hex, f) => {
    const n = parseInt(hex.slice(1), 16), l = (((n >> 16) & 255) * 0.3 + ((n >> 8) & 255) * 0.59 + (n & 255) * 0.11) * 0.5 * f;
    return `rgb(${l * 0.8 | 0},${l * 0.95 | 0},${l * 1.15 + 6 | 0})`;
  };
  const col = (it, f) => lit(it.x, it.z) ? shade(it.c, f) : grey(it.c, f);
  const show = kind => kind === "ground" || MEM.mode === "all" || (MEM.mode === "built" && kind === "built");
  const items = [];
  for (let x = 0; x < 20; x++) for (let z = 0; z < 14; z++) items.push({ x, z, y0: 0, y1: 4, c: "#5a5d66", kind: "ground" });
  for (let x = 3; x < 9; x++) items.push({ x, z: 4, y0: 4, y1: 12, c: "#7e828c", kind: "built" });
  for (let z = 4; z < 10; z++) items.push({ x: 3, z, y0: 4, y1: 12, c: "#7e828c", kind: "built" });
  for (let x = 4; x < 9; x++) for (let z = 5; z < 10; z++) items.push({ x, z, y0: 11, y1: 12, c: "#925f36", kind: "built", plate: true });
  items.push({ x: 11, z: 12, y0: 4, y1: 7, c: "#c8743a", kind: "find" }, { x: 12, z: 12, y0: 4, y1: 6, c: "#c8743a", kind: "find" });
  items.push({ x: 18, z: 12, y0: 4, y1: 9, c: "#7fd3e0", kind: "find" });
  items.push({ x: 14, z: 5, y0: 4, y1: 8, c: "#925f36", kind: "built" });
  items.sort((a, b) => (a.x + a.z) - (b.x + b.z) || a.y0 - b.y0);
  for (const it of items) {
    if (!lit(it.x, it.z) && !show(it.kind)) continue;
    const { x, z, y0, y1 } = it;
    const fill = (pts, f) => { ctx.beginPath(); pts.forEach((p, i) => i ? ctx.lineTo(p.x, p.y) : ctx.moveTo(p.x, p.y)); ctx.closePath(); ctx.fillStyle = f; ctx.fill(); };
    fill([P(x, z + 1, y0), P(x + 1, z + 1, y0), P(x + 1, z + 1, y1), P(x, z + 1, y1)], col(it, 0.6));
    fill([P(x + 1, z, y0), P(x + 1, z + 1, y0), P(x + 1, z + 1, y1), P(x + 1, z, y1)], col(it, 0.78));
    fill([P(x, z, y1), P(x + 1, z, y1), P(x + 1, z + 1, y1), P(x, z + 1, y1)], col(it, 1));
  }
  const f = P(15.5, 6.5, 4);
  ctx.fillStyle = "#e1c682"; ctx.fillRect(f.x - 3, f.y - 18, 6, 18);
  ctx.fillStyle = "#9a96a8"; ctx.font = "12px Rubik, sans-serif";
  ctx.fillText("Figur mit Licht (7 m)", f.x + 8, f.y - 6);
  ctx.fillText("früher gesehen: Haus, Platte, Erzader, Kristall", 12, cv.height - 12);
}

function buildMemory() {
  const box = document.getElementById("memopts");
  box.innerHTML = "<span>Erinnert</span>" + MEM_MODES.map(([id, n]) => `<button data-mem="${id}">${n}</button>`).join("");
  box.addEventListener("click", ev => {
    const b = ev.target.closest("button"); if (!b) return;
    MEM.mode = b.dataset.mem;
    box.querySelectorAll("button").forEach(x => x.classList.toggle("on", x.dataset.mem === MEM.mode));
    drawMemory();
  });
  box.querySelector('[data-mem="today"]').classList.add("on");
  drawMemory();
}

// ---------------------------------------------------------------- ores panel

const ORES = [
  { id: "copper", name: "Kupfer", where: "häufig, flach, jede Stufe", recipes: [
    { a: "copper", b: "copper", out: "Kupferblech", colour: "#c8743a", pattern: "rivets", use: "Verkleidung, Böden, Dächer im Kupferton" },
    { a: "Kupferblech", b: "Wasser (El.)", out: "Grünspan-Kupfer", colour: "#4fa08a", pattern: "patina", use: "gealtertes Blech, türkis", element: true } ] },
  { id: "iron", name: "Eisen", where: "ab Stufe 2 / zweitem Stockwerk", recipes: [
    { a: "iron", b: "iron", out: "Eisenplatten", colour: "#6e6a6e", pattern: "rivets", use: "dunkle genietete Platten" },
    { a: "Eisen", b: "Flamme (El.)", out: "Schmiedeeisen", colour: "#3a3638", pattern: "bars", use: "fast schwarz, Gitterlook", element: true } ] },
  { id: "silver", name: "Silber", where: "selten, tief", recipes: [
    { a: "silver", b: "silver", out: "Silberblech", colour: "#b4c0d2", pattern: "rivets", use: "hell, kühl" },
    { a: "Silber", b: "Glas", out: "Silberglas", colour: "#cfe6f0", pattern: "glass", use: "verspiegeltes Glas, Fensterlook" } ] },
  { id: "dusk_ore", name: "Dämmererz", where: "sehr selten, Grund harter Risse", recipes: [
    { a: "Dämmererz", b: "Kristallstein", out: "Dämmerstein", colour: "#3a2a5c", pattern: "veins", use: "dunkel mit violetten Adern (Leuchten: Frage)" } ] },
];
const ORE_COLOURS = { copper: "#c8743a", iron: "#8a6a5e", silver: "#b4c0d2", dusk_ore: "#8a5cd8" };

function swatch(colourHex, pattern) {
  const c = document.createElement("canvas"); c.width = 16; c.height = 16; c.className = "sw block";
  const x = c.getContext("2d");
  x.fillStyle = colourHex; x.fillRect(0, 0, 16, 16);
  x.fillStyle = shade(colourHex, 0.75);
  if (pattern === "rivets") { x.fillRect(0, 7, 16, 1); x.fillRect(7, 0, 1, 7); x.fillRect(3, 8, 1, 8);
    x.fillStyle = shade(colourHex, 1.3); [[2, 2], [12, 2], [5, 11], [13, 12]].forEach(([a, b]) => x.fillRect(a, b, 1, 1)); }
  if (pattern === "patina") { x.fillStyle = "#c8743a"; [[1, 3], [9, 6], [4, 12], [13, 10], [6, 1]].forEach(([a, b]) => x.fillRect(a, b, 2, 1)); }
  if (pattern === "bars") { for (let i = 1; i < 16; i += 4) x.fillRect(i, 0, 1, 16); x.fillRect(0, 7, 16, 1); }
  if (pattern === "glass") { x.fillStyle = shade(colourHex, 1.2); x.fillRect(2, 2, 3, 1); x.fillRect(2, 3, 1, 3); x.fillStyle = shade(colourHex, 0.8); x.fillRect(0, 15, 16, 1); x.fillRect(15, 0, 1, 16); }
  if (pattern === "veins") { x.fillStyle = "#a070f0"; [[2, 3], [3, 4], [4, 4], [5, 5], [9, 9], [10, 10], [11, 10], [12, 11], [7, 13], [8, 13]].forEach(([a, b]) => x.fillRect(a, b, 1, 1)); }
  return c;
}

function buildOres() {
  const box = document.getElementById("ores");
  for (const o of ORES) {
    const d = document.createElement("div"); d.className = "ore";
    d.innerHTML = `<h4><span class="sw" style="background:${ORE_COLOURS[o.id]}"></span>${o.name}</h4><div class="use">${o.where} · heute nur Zutat</div>`;
    for (const r of o.recipes) {
      const row = document.createElement("div"); row.className = "rec";
      const a = r.a === o.id ? o.name : r.a, b = r.b === o.id ? o.name : r.b;
      row.innerHTML = `<span>${a} + ${b} →</span>`;
      row.appendChild(swatch(r.colour, r.pattern));
      const t = document.createElement("span"); t.innerHTML = `<b>${r.out}</b> ${r.element ? '<span class="tag">Element: kostet Rissenergie</span>' : ""}<br><span class="use">${r.use}</span>`;
      row.appendChild(t); d.appendChild(row);
    }
    box.appendChild(d);
  }
}

window.addEventListener("load", () => {
  S.world = makeWorld(S.scene);
  buildPicker(); bindScenes(); bindStage(); marks();
  buildMemory(); buildOres();
  refresh();
});
