// The mode wheel: state, rules and drawing. One wheel in the lower right
// corner takes over the mode strip, the radial rings, the furnishing ring and
// the matter list. A key switches the mode, the mouse wheel turns the entries.

const IDLE_SECONDS = 2.5, IDLE_ALPHA = 0.8, FRAME = 0.045;
const SCROLL_FRAMES = [0.66, 0.33, 0.12, 0], PULSE_FRAMES = [0.72, 0.86, 0.96, 1], EXPAND_STEP = 0.25;
const FLASH_SECONDS = 1.6, MESSAGE_SECONDS = 1.8, HINT_SECONDS = 1.2;
const TICKS = { MIN_ITEMS: 6, INSET: 4.5, DOT: 1.5, MARGIN_DEG: 10 }, RIFT_ENERGY = 64;
const HEIGHT = { MIN: 1, MAX: 16, STEP_M: 0.25, COST_PER_STEP: 6 };
const ICON = { ENTRY: 40, SELECTED: 44, TAB: 24 }, BLOCKED_ALPHA = 0.6, FADE_DEG = 12, REST = { GAP: 40, DISC: 30 };
const PIECE_LISTS = ["tpl", "bld", "furn"];

// The quarter dial tucked into the corner, pointer on the diagonal.
// Angles in degrees (canvas: clockwise, 0 = +x).
const DIAL = {
  cx: 1364, cy: 824, hub: 44, rTab: 82, tabBand: 34, rBand: 134, band: 52, sel: 225, span: 62,
  step: 24, arc: [166, 284], tabStep: 21, gaugeStep: 6, labelGap: 48,
  status: { x: 1176, y: 872 }, matter: { right: 1424, bottom: 620 }, flash: { x: 1424, y: 650 },
};

const S = {
  view: "new", ownPlot: true, autoCollapse: true,
  mode: 0, layer: {}, index: { mat: 1 }, activePiece: "tpl",
  drawing: false, lasso: [], steps: 2, style: "hard", zoom: ZOOM.DEFAULT,
  lastInput: 0, expand: 1, expandAt: 0, scroll: null, pulseAt: -1,
  message: null, hint: null, flashes: [], matterHeld: false, mouse: [STAGE_W / 2, STAGE_H / 2],
  old: { mode: 0, radial: null, furnish: null },
};

const now = () => performance.now() / 1000;
const touch = () => { S.lastInput = now(); };
const mode = () => MODES[S.mode];
const listId = () => mode().lists[S.layer[mode().id] ?? 0];
const selected = (id) => LISTS[id].items[S.index[id] ?? 0];
const say = (str) => { S.message = { str, at: now() }; };
const flash = (str, color) => { S.flashes.push({ str, color, at: now() }); };
const metres = (steps) => (steps * HEIGHT.STEP_M).toFixed(2).replace(".", ",");
const isBuildMode = () => mode().id === "build";
const work = () => selected("work").id;

// A layer that does nothing right now: furnishing off the own plot, and what
// only building needs while dissolving. It stays in place, dimmed, and the
// layer switch skips it.
const DISSOLVE_IDLE = ["mat", "bld", "furn"];
function layerUsable(id) {
  if (LISTS[id].ownPlot && !S.ownPlot) return false;
  return !(work() === "dissolve" && DISSOLVE_IDLE.includes(id));
}

// The first usable layer from `index` on, walking in `dir`; `index` itself when none is.
function usableLayer(m, index, dir) {
  for (let i = 0; i < m.lists.length; i++) {
    const at = (((index + dir * i) % m.lists.length) + m.lists.length) % m.lists.length;
    if (layerUsable(m.lists[at])) return at;
  }
  return index;
}

function cancelStroke() { S.drawing = false; S.lasso = []; say("Abgebrochen"); }

// An entry as drawn: the padlock marks what cannot be picked (unknown shapes show "?" instead).
const asIcon = (item, id) => ({ ...item, locked: describe(item, id).blocked && !item.unknown });

function setPieceFrom(id) { if (PIECE_LISTS.includes(id)) S.activePiece = id; }

function scrollEntry(dir) {
  touch();
  if (mode().locked) return say(`Kommt später (${mode().locked})`);
  const id = listId(), n = LISTS[id].items.length;
  S.index[id] = ((S.index[id] ?? 0) + dir + n) % n;
  S.scroll = { dir, at: now() };
  setPieceFrom(id);
}

function switchLayer(dir) {
  touch();
  const m = mode();
  if (m.lists.length < 2) return;
  S.layer[m.id] = usableLayer(m, (S.layer[m.id] ?? 0) + dir, dir);
  S.scroll = null;
  S.hint = { kind: "layer", at: now() };
  setPieceFrom(listId());
}

function switchMode(index) {
  touch();
  if (S.drawing) cancelStroke(); // as in the game: a mode change drops the running stroke
  const n = MODES.length;
  S.mode = ((index % n) + n) % n;
  leaveIdleLayer();
  S.pulseAt = now();
  S.scroll = null;
  S.hint = { kind: "mode", at: now() };
  if (mode().lists.length) setPieceFrom(listId());
}

// Keeps the active layer usable after the plot or the work changed.
function leaveIdleLayer() {
  const m = mode();
  if (m.lists.length) S.layer[m.id] = usableLayer(m, S.layer[m.id] ?? 0, 1);
}

function adjustSteps(dir) { touch(); S.steps = Math.min(HEIGHT.MAX, Math.max(HEIGHT.MIN, S.steps + dir)); }
function adjustZoom(dir) {
  S.zoom = Math.min(ZOOM.MAX, Math.max(ZOOM.MIN, S.zoom + dir * ZOOM.STEP));
  say(`Zoom ${S.zoom.toFixed(1)}`);
}

// What an entry shows: its name and a second line (stock, lock reason, hint).
function describe(item, id) {
  if (item.unknown) return { name: "Unbekannte Form", sub: "noch nicht entdeckt", blocked: true };
  if (LISTS[id].ownPlot && !S.ownPlot) return { name: item.name, sub: "nur auf dem eigenen Grundstück", blocked: true };
  if (item.locked) return { name: item.name, sub: item.locked, blocked: true };
  return { name: item.name, sub: item.stock != null ? `Bestand ${item.stock}` : item.sub ?? "", blocked: false };
}

function statusLine() {
  const m = mode();
  if (m.locked) return `Kommt später (${m.locked})`;
  if (m.id === "fight") return ""; // the label beside the pointer already names the form
  if (m.id === "magic") return `${selected("spell").name} · ${selected("element").name}`;
  const template = describe(selected("tpl"), "tpl").name;
  if (work() === "dissolve") return `Auflösen · ${template} · Tiefe −${metres(S.steps)} m`;
  if (S.activePiece === "tpl") return `${template} · Höhe +${metres(S.steps)} m · ${S.style === "hard" ? "hart" : "weich"}`;
  return selected(S.activePiece).name;
}

// What the current action costs and what the player has: matter of the chosen
// material for building, rift energy for a spell. Null when nothing is charged.
function actionCost() {
  const m = mode();
  if (m.locked || m.id === "fight") return null;
  if (m.id === "magic") {
    const spell = selected("spell");
    return spell.locked ? null : { amount: spell.energy, have: RIFT_ENERGY, item: { file: "hq_v3/lightning.png" } };
  }
  const piece = selected(S.activePiece), material = selected("mat");
  if (work() === "dissolve" || describe(piece, S.activePiece).blocked) return null;
  return { amount: S.activePiece === "tpl" ? S.steps * HEIGHT.COST_PER_STEP : piece.cost, have: material.stock, item: material };
}

// The names round the current mode or layer, shown briefly after a switch.
function hintParts() {
  const m = mode(), names = S.hint.kind === "mode" ? MODES.map((x) => [x.name, x === m]) : m.lists.map((x) => [LISTS[x].name, x === listId(), !layerUsable(x)]);
  return names.flatMap(([str, on, idle], i) => [...(i ? [{ str: "  ·  ", color: COL.DIM }] : []), { str, bold: on, color: on ? COL.ACCENT : COL.DIM, alpha: idle ? 0.4 : 1 }]);
}

function titleLine() {
  const m = mode();
  return m.lists.length ? `${m.name} · ${LISTS[listId()].name}` : m.name;
}

// Releasing a stroke books matter, so the integrated matter display can be judged.
function finishStroke() {
  if (!isBuildMode()) return;
  const material = selected("mat"), cost = actionCost();
  if (work() === "dissolve") {
    const gain = S.steps * HEIGHT.COST_PER_STEP;
    material.stock += gain;
    return flash(`+${gain} ${material.name}`, COL.GAIN);
  }
  if (!cost) return say(describe(selected(S.activePiece), S.activePiece).sub);
  if (cost.amount > cost.have) return say("Zu wenig Material");
  material.stock -= cost.amount;
  flash(`−${cost.amount} ${material.name}`, COL.WARN);
}

function stepped(value, target, at) {
  return value === target || now() - at < FRAME ? value : value + Math.sign(target - value) * EXPAND_STEP;
}

function drawWheel(ctx) {
  const L = DIAL, t = now(), m = mode(), idle = S.autoCollapse && !S.drawing && t - S.lastInput > IDLE_SECONDS;
  const next = stepped(S.expand, idle ? 0 : 1, S.expandAt);
  if (next !== S.expand) { S.expand = next; S.expandAt = t; }
  const open = S.expand, a0 = L.arc[0] * DEG, a1 = L.arc[1] * DEG;
  const id = m.lists.length ? listId() : null, items = id ? LISTS[id].items : [], sel = id ? S.index[id] ?? 0 : 0;
  const step = L.step, selAngle = L.sel * DEG;
  const at = (angle, r) => [L.cx + Math.cos(angle) * r, L.cy + Math.sin(angle) * r];
  const ramp = id === "spell" ? selected("element").id : "rift";
  // Collapsed, the selected entry rests beside the hub instead of on the band.
  const selR = L.rBand * open + (L.hub + REST.GAP) * (1 - open);

  ctx.save();
  ctx.globalAlpha = idle ? IDLE_ALPHA : 1;

  // Rings: entry band, and the layer band when the mode has several layers.
  ctx.save();
  ctx.globalAlpha *= open;
  if (id) ringBand(ctx, L.cx, L.cy, L.rBand, L.band, a0, a1);
  if (m.lists.length > 1) {
    ringBand(ctx, L.cx, L.cy, L.rTab, L.tabBand, a0, a1);
    m.lists.forEach((layer, j) => {
      const angle = (L.sel + (j - (m.lists.length - 1) / 2) * L.tabStep) * DEG, active = layer === id;
      if (active) wedge(ctx, L.cx, L.cy, L.rTab - L.tabBand / 2, L.rTab + L.tabBand / 2, angle, (L.tabStep / 2) * DEG - 0.03, true);
      drawIcon(ctx, { icon: LISTS[layer].icon }, ...at(angle, L.rTab), ICON.TAB, { alpha: active ? 1 : layerUsable(layer) ? 0.5 : 0.2 });
    });
  }
  ctx.restore();

  if (id && S.drawing) drawHeightGauge(ctx, L, at);
  else if (id) {
    // The pointer stays put: a wedge when open, a small disc when collapsed.
    const half = (step / 2) * DEG - 0.03;
    ctx.save(); ctx.globalAlpha *= open;
    wedge(ctx, L.cx, L.cy, L.rBand - L.band / 2, L.rBand + L.band / 2, selAngle, half, true);
    ctx.restore();
    if (open < 1) {
      ctx.save(); ctx.globalAlpha *= 1 - open;
      const [x, y] = at(selAngle, selR);
      ctx.beginPath(); ctx.arc(x, y, REST.DISC, 0, Math.PI * 2);
      ctx.fillStyle = COL.FILL; ctx.fill();
      ctx.lineWidth = 2; ctx.strokeStyle = COL.SELECT; ctx.stroke();
      ctx.restore();
    }
    const frame = S.scroll ? Math.floor((t - S.scroll.at) / FRAME) : SCROLL_FRAMES.length;
    const offset = frame < SCROLL_FRAMES.length ? S.scroll.dir * SCROLL_FRAMES[frame] : 0;
    items.forEach((item, i) => {
      let d = (((i - sel) % items.length) + items.length) % items.length;
      if (d > items.length / 2) d -= items.length;
      const p = d + offset, visible = Math.min(1, Math.max(0, (L.span - Math.abs(p) * step) / FADE_DEG));
      const isSel = i === sel, blocked = describe(item, id).blocked;
      const alpha = (isSel ? 1 : visible * open * Math.max(0.35, 0.8 - 0.12 * Math.abs(p))) * (blocked ? BLOCKED_ALPHA : 1);
      if (alpha <= 0) return;
      const size = isSel ? ICON.SELECTED : ICON.ENTRY;
      drawIcon(ctx, asIcon(item, id), ...at((L.sel + p * step) * DEG, isSel ? selR : L.rBand), size, { alpha, glow: isSel && !blocked, ramp });
    });
    // Position in a long list: one dot per entry along the band's inner rim.
    if (items.length >= TICKS.MIN_ITEMS) {
      const from = L.arc[0] + TICKS.MARGIN_DEG, sweep = L.arc[1] - L.arc[0] - 2 * TICKS.MARGIN_DEG;
      ctx.save(); ctx.globalAlpha *= open;
      items.forEach((_, i) => {
        const [x, y] = at((from + (sweep * i) / (items.length - 1)) * DEG, L.rBand - L.band / 2 - TICKS.INSET);
        ctx.beginPath(); ctx.arc(x, y, i === sel ? TICKS.DOT * 2 : TICKS.DOT, 0, Math.PI * 2);
        ctx.fillStyle = i === sel ? COL.SELECT : COL.DIM; ctx.fill();
      });
      ctx.restore();
    }
    // Gold marker outside the band, like the marker over today's selected slot.
    const [tx, ty] = at(selAngle, selR + L.band / 2 + 3), [ox, oy] = [Math.cos(selAngle), Math.sin(selAngle)];
    ctx.beginPath();
    ctx.moveTo(tx, ty); ctx.lineTo(tx + ox * 10 - oy * 6, ty + oy * 10 + ox * 6); ctx.lineTo(tx + ox * 10 + oy * 6, ty + oy * 10 - ox * 6);
    ctx.closePath(); ctx.fillStyle = COL.SELECT; ctx.fill();
  }

  // Hub: the mode, with one gem per mode.
  ctx.beginPath(); ctx.arc(L.cx, L.cy, L.hub, 0, Math.PI * 2);
  ctx.fillStyle = COL.FILL; ctx.fill();
  ctx.lineWidth = 2; ctx.strokeStyle = COL.BRONZE; ctx.stroke();
  const pulse = PULSE_FRAMES[Math.min(PULSE_FRAMES.length - 1, Math.max(0, Math.floor((t - S.pulseAt) / FRAME)))];
  const hubIcon = `${m.icon}${m.locked ? "_locked" : ""}_hd.png`, size = Math.round(ICON.ENTRY * pulse);
  drawImage(ctx, hubIcon, L.cx - size / 2, L.cy - 7 - size / 2, size, size);
  const count = MODES.length, gap = Math.min(11, 62 / count);
  MODES.forEach((_, i) => gem(ctx, L.cx + (i - (count - 1) / 2) * gap, L.cy + L.hub - 13, i === S.mode ? 4.5 : 2.5, i === S.mode));

  // Selected entry: name and second line beside the pointer.
  const info = S.drawing ? { name: `${work() === "dissolve" ? "Tiefe −" : "Höhe +"}${metres(S.steps)} m`, sub: "Mausrad stellt ein · Rechtsklick bricht ab" }
    : id ? describe(items[sel], id) : { name: m.name, sub: "" };
  const [lx, ly] = at(selAngle, selR + L.labelGap);
  text(ctx, info.name, lx, ly, { size: 20, bold: true, color: info.blocked ? COL.DIM : COL.ACCENT, align: "right" });
  if (info.sub) text(ctx, info.sub, lx, ly + 22, { size: 16, color: info.blocked ? COL.WARN : COL.IDLE, align: "right", alpha: open });

  // Status block: what the left mouse button does now and what it costs
  // (cost / stock, in the warning colour when short).
  const cost = actionCost(), status = statusLine();
  let sx = L.status.x;
  text(ctx, titleLine(), sx, L.status.y - 26, { size: 20, bold: true, color: COL.ACCENT, align: "right" });
  if (cost) {
    const str = `${cost.amount} / ${cost.have}`, o = { size: 18, bold: true, color: cost.amount > cost.have ? COL.WARN : COL.ACCENT };
    text(ctx, str, sx, L.status.y, { ...o, align: "right" });
    sx -= textWidth(ctx, str, o) + ICON.TAB / 2 + 6;
    drawIcon(ctx, cost.item, sx, L.status.y - 7, ICON.TAB);
    sx -= ICON.TAB / 2 + 12;
  }
  if (status) text(ctx, status, sx, L.status.y, { size: 18, align: "right" });
  ctx.restore();

  if (S.hint && t - S.hint.at < HINT_SECONDS && (S.hint.kind === "mode" || m.lists.length > 1)) textRow(ctx, hintParts(), L.status.x, L.status.y - 56, { size: 17 });
  if (S.message && t - S.message.at < MESSAGE_SECONDS) text(ctx, S.message.str, L.status.x, L.status.y - 84, { size: 18, bold: true, color: COL.WARN, align: "right" });
  S.flashes = S.flashes.filter((f) => t - f.at < FLASH_SECONDS);
  S.flashes.forEach((f, i) => text(ctx, f.str, L.flash.x, L.flash.y - i * 26, { size: 18, bold: true, color: f.color, align: "right", alpha: t - f.at > FLASH_SECONDS * 0.75 ? 0.5 : 1 }));
  if (S.matterHeld) drawMatterList(ctx, LISTS.mat.items, S.index.mat ?? 0, L.matter.right, L.matter.bottom);
}

// While a stroke is drawn the band shows the height: 16 steps of 0.25 m.
function drawHeightGauge(ctx, L, at) {
  ctx.lineWidth = 4;
  for (let k = HEIGHT.MIN; k <= HEIGHT.MAX; k++) {
    const angle = (L.sel + (k - (HEIGHT.MAX + 1) / 2) * L.gaugeStep) * DEG;
    ctx.beginPath();
    ctx.moveTo(...at(angle, L.rBand - L.band / 2 + (k === S.steps ? 6 : 12)));
    ctx.lineTo(...at(angle, L.rBand + L.band / 2 - (k === S.steps ? 6 : 12)));
    ctx.strokeStyle = k <= S.steps ? COL.SELECT : "rgba(160,154,134,0.45)";
    ctx.stroke();
  }
}
