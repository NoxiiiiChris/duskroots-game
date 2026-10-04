// Comparison view "Heute": today's mode strip, the three-ring radial at the
// cursor (right mouse button held), the furnishing ring (G held) and the
// permanent matter list, rebuilt from the values in rift_tool_hud.gd.

const STRIP = { X: 574, Y: 832, SLOT: 52, GAP: 8 };
const RADIAL = { TEMPLATES: 88, INNER: 128, HUB: 32, MATERIALS: 164, BUILDS: 236, BAND: 48, FURNISH_BAND: 60, DEAD: 16, REACH: 290 };

function oldRings() {
  const rings = [{ id: "tpl", radius: RADIAL.TEMPLATES, from: RADIAL.DEAD }, { id: "mat", radius: RADIAL.MATERIALS, from: (RADIAL.TEMPLATES + RADIAL.MATERIALS) / 2 }];
  if (OLD_MODES[S.old.mode].id === "shape") rings.push({ id: "bld", radius: RADIAL.BUILDS, from: (RADIAL.MATERIALS + RADIAL.BUILDS) / 2 });
  return rings;
}

// The entry under the pointer: the ring by distance, the sector by angle
// (clockwise from the top), as radial_choice() does.
function oldChoice(centre, rings) {
  const dx = S.mouse[0] - centre[0], dy = S.mouse[1] - centre[1], dist = Math.hypot(dx, dy);
  const ring = [...rings].reverse().find((r) => dist >= r.from);
  if (!ring) return null;
  const n = LISTS[ring.id].items.length, turn = ((Math.atan2(dy, dx) / DEG + 90 + 360) % 360) / (360 / n);
  return { id: ring.id, index: Math.round(turn) % n };
}

function openOldRadial(kind) {
  const clamp = (v, max) => Math.min(max - RADIAL.REACH, Math.max(RADIAL.REACH, v));
  S.old[kind] = [clamp(S.mouse[0], STAGE_W), clamp(S.mouse[1], STAGE_H)];
}

function closeOldRadial(kind) {
  const centre = S.old[kind];
  if (!centre) return;
  const choice = oldChoice(centre, kind === "furnish" ? [{ id: "furn", radius: RADIAL.MATERIALS, from: RADIAL.DEAD * 1.75 }] : oldRings());
  S.old[kind] = null;
  if (!choice || describe(LISTS[choice.id].items[choice.index], choice.id).blocked) return;
  S.index[choice.id] = choice.index;
  setPieceFrom(choice.id);
}

// labelRadius: the outermost ring, so the hovered name sits clear of every ring.
function drawOldRing(ctx, centre, ring, band, hover, labelRadius = ring.radius) {
  const items = LISTS[ring.id].items, [cx, cy] = centre;
  ringBand(ctx, cx, cy, ring.radius, band, 0, Math.PI * 2);
  items.forEach((item, i) => {
    const angle = (-90 + (i * 360) / items.length) * DEG, hot = hover && hover.id === ring.id && hover.index === i;
    const current = (S.index[ring.id] ?? 0) === i && (ring.id === "mat" || S.activePiece === ring.id);
    if (hot || current) wedge(ctx, cx, cy, ring.radius - band / 2, ring.radius + band / 2, angle, Math.PI / items.length - 0.03, hot);
    drawIcon(ctx, asIcon(item, ring.id), cx + Math.cos(angle) * ring.radius, cy + Math.sin(angle) * ring.radius, ring.id === "mat" ? 32 : ICON.ENTRY, { glow: hot });
  });
  if (hover && hover.id === ring.id) text(ctx, describe(items[hover.index], ring.id).name, cx, cy - labelRadius - band / 2 - 16, { size: 20, bold: true, color: COL.ACCENT, align: "center" });
}

function drawOldRadial(ctx) {
  const centre = S.old.radial, [cx, cy] = centre, rings = oldRings(), hover = oldChoice(centre, rings);
  [...rings].reverse().filter((r) => r.id !== "tpl").forEach((ring) => drawOldRing(ctx, centre, ring, RADIAL.BAND, hover, rings[rings.length - 1].radius));
  for (let k = 0; k < 4; k++) gem(ctx, cx + Math.cos(k * 90 * DEG) * (RADIAL.MATERIALS + RADIAL.BAND / 2), cy + Math.sin(k * 90 * DEG) * (RADIAL.MATERIALS + RADIAL.BAND / 2), 6);
  ctx.beginPath(); ctx.arc(cx, cy, RADIAL.INNER, 0, Math.PI * 2);
  ctx.fillStyle = COL.RADIAL_FILL; ctx.fill();
  ctx.lineWidth = 1.5; ctx.strokeStyle = COL.BRONZE; ctx.stroke();
  ctx.beginPath(); ctx.arc(cx, cy, RADIAL.HUB, 0, Math.PI * 2); ctx.strokeStyle = COL.BRONZE_DARK; ctx.stroke();
  const items = LISTS.tpl.items;
  items.forEach((item, i) => {
    const angle = (-90 + (i * 360) / items.length) * DEG, hot = hover && hover.id === "tpl" && hover.index === i;
    const current = (S.index.tpl ?? 0) === i, info = describe(item, "tpl");
    if (hot || current) wedge(ctx, cx, cy, RADIAL.HUB, RADIAL.INNER, angle, Math.PI / items.length - 0.03, hot);
    const x = cx + Math.cos(angle) * RADIAL.TEMPLATES, y = cy + Math.sin(angle) * RADIAL.TEMPLATES;
    drawIcon(ctx, item, x, y - 8, ICON.ENTRY, { glow: hot || current, alpha: item.unknown ? 0.7 : 1 });
    text(ctx, item.unknown ? "?" : info.name, x, y + 32, { size: 17, align: "center", color: hot ? COL.ACCENT : item.unknown ? COL.DIM : COL.IDLE });
  });
  drawImage(ctx, "rift_tool/radial_centre_sm.png", cx - 16, cy - 24, 32, 32);
  text(ctx, `${metres(S.steps)} m`, cx, cy + 24, { size: 15, bold: true, color: COL.ACCENT, align: "center" });
}

function drawOld(ctx) {
  const t = now(), current = OLD_MODES[S.old.mode];
  OLD_MODES.forEach((m, i) => {
    const x = STRIP.X + i * (STRIP.SLOT + STRIP.GAP), sel = i === S.old.mode;
    const rect = sel ? [x - 4, STRIP.Y - 12, 60, 64] : [x, STRIP.Y, STRIP.SLOT, STRIP.SLOT];
    slotFrame(ctx, m.locked ? "locked" : sel ? "selected" : "normal", ...rect);
    if (sel) {
      ctx.lineWidth = 2; ctx.strokeStyle = COL.SELECT;
      ctx.strokeRect(rect[0] - 2, rect[1] - 2, rect[2] + 4, rect[3] + 4);
      ctx.fillStyle = COL.SELECT;
      ctx.fillRect(rect[0] + 6, rect[1] + rect[3] + 6, rect[2] - 12, 4);
      const mid = rect[0] + rect[2] / 2;
      ctx.beginPath(); ctx.moveTo(mid, rect[1] - 6); ctx.lineTo(mid - 10, rect[1] - 16); ctx.lineTo(mid + 10, rect[1] - 16); ctx.closePath(); ctx.fill();
    }
    const size = sel ? ICON.SELECTED : ICON.ENTRY;
    drawImage(ctx, `rift_tool/mode_${m.id}${m.locked ? "_locked" : ""}_hd.png`, rect[0] + rect[2] / 2 - size / 2, rect[1] + rect[3] / 2 - size / 2, size, size);
    text(ctx, String(i + 1), rect[0] + 6, rect[1] + 18, { size: 15, color: sel ? COL.ACCENT : COL.DIM });
  });
  const mid = STRIP.X + (OLD_MODES.length * STRIP.SLOT + (OLD_MODES.length - 1) * STRIP.GAP) / 2, template = describe(selected("tpl"), "tpl").name;
  const status = current.locked ? `Kommt später (${current.locked})`
    : current.id === "fight" ? "Element-Hieb"
    : S.activePiece === "tpl" || current.id === "dissolve" ? `${template} · Höhe ${current.id === "dissolve" ? "−" : "+"}${metres(S.steps)} m · ${S.style === "hard" ? "hart" : "weich"}`
    : selected(S.activePiece).name;
  text(ctx, current.name, mid, STRIP.Y - 46, { size: 20, bold: true, color: COL.ACCENT, align: "center" });
  text(ctx, status, mid, STRIP.Y - 22, { size: 18, align: "center" });
  if (S.message && t - S.message.at < MESSAGE_SECONDS) text(ctx, S.message.str, mid, STRIP.Y - 76, { size: 18, bold: true, color: COL.WARN, align: "center" });
  drawMatterList(ctx, LISTS.mat.items, S.index.mat ?? 0, STAGE_W - 16, STAGE_H - 16);
  if (S.old.radial) drawOldRadial(ctx);
  if (S.old.furnish) {
    const ring = { id: "furn", radius: RADIAL.MATERIALS, from: RADIAL.DEAD * 1.75 };
    drawOldRing(ctx, S.old.furnish, ring, RADIAL.FURNISH_BAND, oldChoice(S.old.furnish, [ring]));
  }
}
