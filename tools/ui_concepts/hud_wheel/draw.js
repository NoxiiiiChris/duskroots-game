// Drawing helpers shared by the new wheel and the comparison view: the game's
// UI colours, real UI textures (nearest filtered), outlined Rubik text, the
// vitals block and a neutral backdrop. Screen space is 1440x900, the HUD's
// native pixel is 2 screen px (as in the game at its base resolution).

const UI_ROOT = "../../../game/art/2d/ui/";
const PLAYER_FRAME = "../../../game/assets/runtime/characters/rifthollow/v4/animations/idle/south/frame_00.png";
const STAGE_W = 1440, STAGE_H = 900, U = 2;

const COL = {
  ACCENT: "#e1c682", IDLE: "#cec8b2", DIM: "#a09a86", SELECT: "#ffd76a", WARN: "#ffb49a",
  BRONZE: "#c88a4a", BRONZE_DARK: "#825a30", GOLD: "#e8b45a", TEAL: "31,140,140", GLOW: "#8ff0e0",
  GAIN: "#9ae6a0", FILL: "rgba(13,18,31,0.9)", RADIAL_FILL: "rgba(15,20,33,0.72)",
  OUTLINE: "rgba(5,8,15,0.92)", HUD_TEXT: "#f3ead2", GEM: "#3a7cf0",
  BARS: ["#d93b55", "#26c7a3", "#587fff"],
};
const DEG = Math.PI / 180;

const images = new Map();
function image(path) {
  let entry = images.get(path);
  if (!entry) {
    entry = new Image();
    entry.src = path.startsWith("../") ? path : UI_ROOT + path;
    images.set(path, entry);
  }
  return entry;
}
const loaded = (img) => img.complete && img.naturalWidth > 0;

function drawImage(ctx, path, x, y, w, h) {
  const img = image(path);
  if (loaded(img)) ctx.drawImage(img, Math.round(x), Math.round(y), w, h);
}

// An icon entry is a texture ("rift_tool/mat_stone" -> _hd / _sm file, or an exact `file`) or a
// concept icon drawn in code (spell_icons.js). Centred on (cx, cy).
function drawIcon(ctx, item, cx, cy, size, opts = {}) {
  ctx.save();
  ctx.globalAlpha *= opts.alpha ?? 1;
  if (opts.glow) ctx.filter = `drop-shadow(0 0 3px ${COL.GLOW})`;
  if (item.motif) {
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(spellIcon(item.motif, opts.ramp ?? "rift"), Math.round(cx - size / 2), Math.round(cy - size / 2), size, size);
  } else {
    const file = item.file ?? (item.unknown ? "rift_tool/shape_unknown" : item.icon) + (size > 24 ? "_hd.png" : "_sm.png");
    drawImage(ctx, file, cx - size / 2, cy - size / 2, size, size);
  }
  ctx.restore();
  if (item.locked) drawImage(ctx, "rift_tool/padlock_sm.png", cx + size / 2 - 20, cy + size / 2 - 20, 24, 24);
}

const fontOf = (o) => `${o.bold ? 700 : 400} ${o.size ?? 18}px Rubik, system-ui, sans-serif`;

function textWidth(ctx, str, o = {}) {
  ctx.save();
  ctx.font = fontOf(o);
  const width = ctx.measureText(str).width;
  ctx.restore();
  return width;
}

// Parts with their own colour and weight on one line, ending at x.
function textRow(ctx, parts, x, y, o = {}) {
  for (const part of [...parts].reverse()) {
    text(ctx, part.str, x, y, { ...o, ...part, align: "right" });
    x -= textWidth(ctx, part.str, { ...o, ...part });
  }
}

// Rubik with the dark outline of RiftUiArt.text (3 px at HUD scale 2).
function text(ctx, str, x, y, o = {}) {
  ctx.save();
  ctx.font = fontOf(o);
  ctx.textAlign = o.align ?? "left";
  ctx.textBaseline = "alphabetic";
  ctx.globalAlpha *= o.alpha ?? 1;
  ctx.lineJoin = "round";
  ctx.lineWidth = 6;
  ctx.strokeStyle = COL.OUTLINE;
  ctx.strokeText(str, x, y);
  ctx.fillStyle = o.color ?? COL.IDLE;
  ctx.fillText(str, x, y);
  ctx.restore();
}

// Ring sector between two radii, angles in radians (canvas: clockwise, 0 = +x).
function sector(ctx, cx, cy, r0, r1, a0, a1) {
  ctx.beginPath();
  ctx.arc(cx, cy, r1, a0, a1);
  ctx.arc(cx, cy, r0, a1, a0, true);
  ctx.closePath();
}

function ringBand(ctx, cx, cy, radius, band, a0, a1) {
  sector(ctx, cx, cy, radius - band / 2, radius + band / 2, a0, a1);
  ctx.fillStyle = COL.RADIAL_FILL;
  ctx.fill();
  ctx.lineWidth = 1.5;
  for (const [r, colour] of [[radius + band / 2, COL.BRONZE], [radius - band / 2, COL.BRONZE_DARK]]) {
    ctx.beginPath();
    ctx.arc(cx, cy, r, a0, a1);
    ctx.strokeStyle = colour;
    ctx.stroke();
  }
}

function wedge(ctx, cx, cy, r0, r1, angle, half, strong) {
  sector(ctx, cx, cy, r0, r1, angle - half, angle + half);
  ctx.fillStyle = `rgba(${COL.TEAL},${strong ? 0.42 : 0.16})`;
  ctx.fill();
  ctx.lineWidth = 1.5;
  ctx.strokeStyle = strong ? "rgba(232,180,90,0.95)" : "rgba(232,180,90,0.35)";
  ctx.stroke();
}

// The gold gem of the radial rims: a diamond with a blue core.
function gem(ctx, x, y, r, lit = true) {
  for (const [size, colour] of [[r, lit ? COL.GOLD : COL.BRONZE_DARK], [r / 2, lit ? COL.GEM : "#1a2030"]]) {
    ctx.beginPath();
    ctx.moveTo(x, y - size); ctx.lineTo(x + size, y); ctx.lineTo(x, y + size); ctx.lineTo(x - size, y);
    ctx.closePath();
    ctx.fillStyle = colour;
    ctx.fill();
  }
}

function ninePatch(ctx, path, x, y, w, h, mx, my) {
  const img = image(path);
  if (!loaded(img)) return;
  const sw = img.naturalWidth, sh = img.naturalHeight, dx = mx * U, dy = my * U;
  const sx = [0, mx, sw - mx], sws = [mx, sw - 2 * mx, mx], tx = [x, x + dx, x + w - dx], tws = [dx, w - 2 * dx, dx];
  const sy = [0, my, sh - my], shs = [my, sh - 2 * my, my], ty = [y, y + dy, y + h - dy], ths = [dy, h - 2 * dy, dy];
  for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) {
    if (sws[c] > 0 && shs[r] > 0) ctx.drawImage(img, sx[c], sy[r], sws[c], shs[r], tx[c], ty[r], tws[c], ths[r]);
  }
}

// Framed slot of the mode strip (hollow frame texture over a dark fill).
function slotFrame(ctx, kind, x, y, w, h) {
  ctx.fillStyle = COL.FILL;
  ctx.fillRect(x + 2 * U, y + 2 * U, w - 4 * U, h - 4 * U);
  ninePatch(ctx, `rift_tool/slot_${kind}.png`, x, y, w, h, kind === "selected" ? 5 : 4, kind === "selected" ? 8 : 4);
}

// --- Vitals block (DuskrootHud): drawn at its native 212x114 and doubled ---

const VITALS = { W: 212, H: 114, X: 16, Y: STAGE_H - 228 - 16, FRACTIONS: [0.82, 0.64, 0.5] };
const vitalsCanvas = document.createElement("canvas");
vitalsCanvas.width = VITALS.W; vitalsCanvas.height = VITALS.H;

function drawVitals(ctx, facing) {
  const v = vitalsCanvas.getContext("2d");
  v.clearRect(0, 0, VITALS.W, VITALS.H);
  v.imageSmoothingEnabled = false;
  const label = (str, x, y, colour = COL.HUD_TEXT) => {
    v.font = "700 10px Rubik, system-ui, sans-serif";
    v.textBaseline = "top";
    v.fillStyle = "#000"; v.fillText(str, x + 1, y + 2);
    v.fillStyle = colour; v.fillText(str, x, y + 1);
  };
  const player = image(PLAYER_FRAME);
  if (loaded(player)) {
    v.save();
    v.beginPath(); v.arc(32, 32, 27, 0, Math.PI * 2); v.clip();
    v.fillStyle = "#141a2c"; v.fillRect(0, 0, 64, 64);
    v.drawImage(player, 56, 44, 80, 80, 0, 0, 64, 64);
    v.restore();
  }
  drawImage(v, "hq_v3/portrait.png", 0, 0, 64, 64);
  label("RIFTHOLLOW", 70, 0);
  label("LV 7", 152, 0, COL.BARS[1]);
  v.fillStyle = "rgba(13,13,18,0.85)"; v.fillRect(70, 14, 104, 2);
  v.fillStyle = COL.BARS[1]; v.fillRect(70, 14, 58, 2);
  ["heart", "lightning", "moon"].forEach((icon, i) => {
    const y = 20 + 16 * i;
    drawImage(v, `hq_v3/${icon}.png`, 70, 18 + 16 * i, 16, 16);
    v.fillStyle = "#0b0e18"; v.fillRect(88 + 19, y + 4, 85, 5);
    v.fillStyle = COL.BARS[i]; v.fillRect(88 + 19, y + 4, Math.round(85 * VITALS.FRACTIONS[i]), 5);
    v.fillStyle = "rgba(255,255,255,0.35)"; v.fillRect(88 + 19, y + 4, Math.round(85 * VITALS.FRACTIONS[i]), 1);
    drawImage(v, "hq_v3/bar_frame.png", 88, y, 124, 12);
  });
  drawImage(v, "hq_v3/location.png", 0, 80, 16, 16); label("X +12.5  Y +3.0  Z -48.0", 18, 82);
  drawImage(v, "hq_v3/clock.png", 0, 98, 16, 16); label("DAY 03 · 18:40", 18, 100);
  drawImage(v, "hq_v3/compass.png", 142, 98, 16, 16); label(`LOOK ${facing}`, 160, 100);
  ctx.save();
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(vitalsCanvas, VITALS.X, VITALS.Y, VITALS.W * U, VITALS.H * U);
  ctx.restore();
}

// --- Backdrop: a neutral dusk meadow with an iso grid that follows the zoom ---

const ZOOM = { MIN: 14.5, MAX: 24, DEFAULT: 21, STEP: 1.2 };

function drawBackdrop(ctx, zoom, lasso) {
  const sky = ctx.createLinearGradient(0, 0, 0, STAGE_H);
  sky.addColorStop(0, "#27345a"); sky.addColorStop(0.55, "#33503f"); sky.addColorStop(1, "#1d3328");
  ctx.fillStyle = sky; ctx.fillRect(0, 0, STAGE_W, STAGE_H);
  const scale = ZOOM.DEFAULT / zoom, tile = 64 * scale, cx = STAGE_W / 2, cy = STAGE_H / 2;
  ctx.save();
  ctx.strokeStyle = "rgba(10,18,20,0.22)"; ctx.lineWidth = 1;
  ctx.beginPath();
  for (let i = -40; i <= 40; i++) {
    ctx.moveTo(cx + i * tile - 2000, cy - 1000); ctx.lineTo(cx + i * tile + 2000, cy + 1000);
    ctx.moveTo(cx + i * tile + 2000, cy - 1000); ctx.lineTo(cx + i * tile - 2000, cy + 1000);
  }
  ctx.stroke();
  if (lasso && lasso.length > 1) {
    ctx.setLineDash([8, 6]); ctx.lineWidth = 3; ctx.strokeStyle = COL.GLOW;
    ctx.beginPath(); lasso.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y))); ctx.stroke();
  }
  ctx.imageSmoothingEnabled = false;
  const size = 192 * scale * 1.5;
  ctx.fillStyle = "rgba(0,0,0,0.3)";
  ctx.beginPath(); ctx.ellipse(cx, cy - size * 0.07, size * 0.16, size * 0.06, 0, 0, Math.PI * 2); ctx.fill();
  const player = image(PLAYER_FRAME);
  if (loaded(player)) ctx.drawImage(player, cx - size / 2, cy - size * 0.72, size, size);
  ctx.restore();
}

// --- Matter list: icon + amount per known material, in the game's panel ---

const MATTER = { ROW: 28, COL: 116, ROWS: 8, PAD: 10 };

function drawMatterList(ctx, items, selectedIndex, right, bottom) {
  const cols = Math.ceil(items.length / MATTER.ROWS), rows = Math.min(items.length, MATTER.ROWS);
  const w = cols * MATTER.COL + 8, h = rows * MATTER.ROW + 2 * MATTER.PAD, x = right - w, y = bottom - h;
  ctx.fillStyle = COL.FILL;
  ctx.fillRect(x + 6, y + 6, w - 12, h - 12);
  ninePatch(ctx, "rift_tool/panel.png", x, y, w, h, 12, 12);
  items.forEach((item, i) => {
    const rx = x + 8 + Math.floor(i / MATTER.ROWS) * MATTER.COL, ry = y + MATTER.PAD + (i % MATTER.ROWS) * MATTER.ROW;
    if (i === selectedIndex) ninePatch(ctx, "rift_tool/row_highlight.png", rx - 2, ry + 2, MATTER.COL - 8, 24, 8, 4);
    drawIcon(ctx, item, rx + 16, ry + 14, 24);
    text(ctx, String(item.stock), rx + 36, ry + 20, { size: 16, bold: i === selectedIndex, color: i === selectedIndex ? COL.ACCENT : COL.IDLE });
  });
}
