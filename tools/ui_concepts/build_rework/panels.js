"use strict";
// Input and the band: left places, right breaks, holding and dragging paints
// a row at the height the stroke started; the mouse wheel turns the band.

const PAINT = ["block", "shape"], PAINT_PIECES = ["wall", "floor"];
const ICON = { half: "▬", stair: "◢", slope: "◣", wall: "▮", door: "⌂", window: "▦", floor: "▭", stairs: "≡", lamp: "✦", hammer: "⚒", dig: "⛏" };

function canvasPoint(ev) {
  const cv = canvas(), r = cv.getBoundingClientRect();
  return { x: (ev.clientX - r.left) * cv.width / r.width, y: (ev.clientY - r.top) * cv.height / r.height };
}

function show(text, warn) {
  const it = item();
  document.getElementById("status").innerHTML = `<b>${it.label}</b>${text ? " · " + (warn ? `<span class="warn">${text}</span>` : text) : ""}`;
}

function hover(p) {
  S.aim = aimAt(p.x, p.y);
  S.plan = S.drag ? S.plan : leftPlan(S.aim);
  render();
  show(S.plan ? (S.plan.refuse || S.plan.info || "") : "", S.plan && S.plan.refuse);
}

function strokeKey(a) {
  if (item().piece === "wall") { const e = gridEdge(a); return e.along + e.ex + "_" + e.ez; }
  if (item().piece === "floor") { const e = gridEdge(a); return e.gx + "_" + e.gz; }
  return a.x + "_" + a.z;
}

function paintAt(q, d) {
  const x = Math.floor(q.x), z = Math.floor(q.z), c = cell(x, z);
  if (!c) return;
  const top = c.blocks.find(b => b.t === d.level && !b.piece);
  const a = { type: "top", x, z, level: d.level, px: q.x, pz: q.z, under: underRoof(c, d.level), block: top ? top.id : null, paint: true };
  if (d.right) {
    if (d.keys.has(x + "_" + z)) return;
    if (a.block || (!c.blocks.some(b => b.t > d.level) && c.h === d.level && !a.under)) { d.keys.add(x + "_" + z); act(breakAt(a)); }
    return;
  }
  const k = strokeKey(a);
  if (d.keys.has(k)) return;
  d.keys.add(k);
  act(item().kind === "piece" ? placePiece(a) : placeBlock(a));
}

function act(plan) { if (plan && !plan.refuse && plan.apply) { plan.apply(); return true; } return false; }

function bindStage() {
  const cv = canvas();
  cv.addEventListener("contextmenu", ev => ev.preventDefault());
  cv.addEventListener("mousedown", ev => {
    const p = canvasPoint(ev), a = aimAt(p.x, p.y);
    if (!a || a.type === "cut") return;
    snapshot();
    const it = item(), right = ev.button === 2;
    const d = { right, aim: a, keys: new Set() };
    if (right) {
      act(breakAt(a));
      if (a.type === "top") { d.paint = true; d.level = a.level; }
    } else if (it.kind === "dig") {
      d.dig = true; d.level = a.type === "side" ? cell(a.x + a.nx, a.z + a.nz).h : a.level - STOREY;
    } else {
      const plan = leftPlan(a);
      act(plan);
      if (PAINT.includes(it.kind) && a.type !== "piece") { d.paint = true; d.level = blockTarget(a).y0; }
      if (PAINT_PIECES.includes(it.piece) && a.type === "top") { d.paint = true; d.level = a.level; }
    }
    if (d.paint) d.keys.add(right ? a.x + "_" + a.z : strokeKey(a.type === "top" ? a : { x: -1, z: -1, px: -9, pz: -9 }));
    if (d.paint) d.last = onPlane(p.x, p.y, d.level);
    S.drag = d; S.plan = null;
    hover(p);
  });
  cv.addEventListener("mousemove", ev => {
    const p = canvasPoint(ev), d = S.drag;
    if (d && d.paint) {
      // Every cell between the last pointer position and this one counts.
      const to = onPlane(p.x, p.y, d.level), from = d.last || to, n = Math.ceil(Math.hypot(to.x - from.x, to.z - from.z) * 4) || 1;
      for (let i = 1; i <= n; i++) paintAt({ x: from.x + (to.x - from.x) * i / n, z: from.z + (to.z - from.z) * i / n }, d);
      d.last = to;
    }
    if (d && d.dig) { S.plan = digPlan(d.aim, onPlane(p.x, p.y, d.level)); }
    hover(p);
  });
  window.addEventListener("mouseup", ev => {
    const d = S.drag;
    if (!d) return;
    if (d.dig) { const p = canvasPoint(ev); act(digPlan(d.aim, onPlane(p.x, p.y, d.level))); }
    S.drag = null; S.plan = null;
    hover(canvasPoint(ev));
  });
  cv.addEventListener("mouseleave", () => { if (!S.drag) { S.aim = null; S.plan = null; render(); } });
  cv.addEventListener("wheel", ev => {
    ev.preventDefault();
    choose((S.item + (ev.deltaY > 0 ? 1 : -1) + ITEMS.length) % ITEMS.length);
    hover(canvasPoint(ev));
  }, { passive: false });
  window.addEventListener("keydown", ev => {
    if (ev.key === "z" || ev.key === "Z") { undo(); render(); }
    if (ev.key === "Escape") { S.drag = null; S.plan = null; render(); }
  });
}

function choose(i) {
  S.item = i;
  if (item().kind === "block") S.material = item().mat;
  document.querySelectorAll("#bar button").forEach((b, k) => b.classList.toggle("on", k === S.item));
  const on = document.querySelector("#bar button.on");
  if (on) on.scrollIntoView({ block: "nearest", inline: "nearest" });
  show("");
}

function buildBar() {
  const bar = document.getElementById("bar");
  bar.innerHTML = ITEMS.map((it, i) => {
    const icon = it.kind === "block" ? `<span class="sw" style="background:${colour(it.mat)}"></span>` : `<span class="ic">${ICON[it.id] || "?"}</span>`;
    return `<button data-i="${i}" title="${it.label}">${icon}<small>${it.label}</small></button>`;
  }).join("");
  bar.addEventListener("click", ev => { const b = ev.target.closest("button"); if (b) choose(+b.dataset.i); });
}

function bindScenes() {
  document.querySelectorAll("[data-scene]").forEach(b => b.addEventListener("click", () => {
    if (b.dataset.scene !== "reset") S.scene = b.dataset.scene;
    S.world = makeWorld(S.scene); S.undo = []; S.drag = null; S.aim = null; S.plan = null;
    document.querySelectorAll("[data-scene]").forEach(x => x.classList.toggle("on", x.dataset.scene === S.scene));
    render();
  }));
}

window.addEventListener("load", () => {
  S.world = makeWorld(S.scene);
  buildBar(); bindScenes(); bindStage(); choose(2);
  render();
});
