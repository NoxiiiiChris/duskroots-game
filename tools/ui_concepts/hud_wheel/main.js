// Page glue: the render loop, the input of both views and the option buttons.

const BACKING = 2, WHEEL_NOTCH = 50, FACING = "S";
const canvas = document.getElementById("stage");
canvas.width = STAGE_W * BACKING; canvas.height = STAGE_H * BACKING;
const ctx = canvas.getContext("2d");
let wheelRest = 0;

function render() {
  ctx.setTransform(BACKING, 0, 0, BACKING, 0, 0);
  drawBackdrop(ctx, S.zoom, S.drawing ? S.lasso : null);
  drawVitals(ctx, FACING);
  if (S.view === "new") drawWheel(ctx); else drawOld(ctx);
  requestAnimationFrame(render);
}

function stagePoint(event) {
  const box = canvas.getBoundingClientRect();
  return [((event.clientX - box.left) / box.width) * STAGE_W, ((event.clientY - box.top) / box.height) * STAGE_H];
}

const canDraw = () => (S.view === "new" ? isBuildMode() : ["shape", "dissolve"].includes(OLD_MODES[S.old.mode].id));

canvas.addEventListener("wheel", (event) => {
  event.preventDefault();
  wheelRest += event.deltaY || event.deltaX;
  const steps = Math.trunc(wheelRest / WHEEL_NOTCH);
  if (!steps) return;
  wheelRest -= steps * WHEEL_NOTCH;
  const dir = Math.sign(steps);
  for (let i = 0; i < Math.abs(steps); i++) {
    if (S.drawing) adjustSteps(-dir);
    else if (S.view === "old" || event.ctrlKey || event.metaKey) adjustZoom(dir);
    else if (event.shiftKey) switchLayer(dir);
    else scrollEntry(dir);
  }
}, { passive: false });

canvas.addEventListener("contextmenu", (event) => event.preventDefault());
canvas.addEventListener("mousemove", (event) => {
  S.mouse = stagePoint(event);
  if (S.drawing) S.lasso.push(S.mouse);
});
canvas.addEventListener("mousedown", (event) => {
  S.mouse = stagePoint(event);
  touch();
  if (event.button === 2) {
    if (S.drawing) cancelStroke();
    else if (S.view === "new") switchLayer(event.shiftKey ? -1 : 1);
    else openOldRadial("radial");
  } else if (event.button === 0 && canDraw()) { S.drawing = true; S.lasso = [S.mouse]; }
});
window.addEventListener("mouseup", (event) => {
  if (event.button === 2) closeOldRadial("radial");
  if (event.button === 0 && S.drawing) {
    S.drawing = false; S.lasso = [];
    if (S.view === "new") finishStroke();
    touch();
  }
});

window.addEventListener("keydown", (event) => {
  if (event.metaKey || event.ctrlKey || event.altKey) return;
  const key = event.key.toLowerCase(), digit = Number(event.key);
  if (key === "tab" && S.view === "new") {
    event.preventDefault();
    switchMode(S.mode + (event.shiftKey ? -1 : 1));
  } else if (digit >= 1 && digit <= 9) {
    if (S.view === "new" && digit <= MODES.length) switchMode(digit - 1);
    else if (S.view === "old" && digit <= OLD_MODES.length) { S.old.mode = digit - 1; S.drawing = false; }
  } else if (key === "m") S.matterHeld = true;
  else if (key === "g" && S.view === "old" && !S.old.furnish) {
    if (S.ownPlot) openOldRadial("furnish"); else say("Einrichtung nur auf dem eigenen Grundstück");
  } else if (key === "h") { S.style = S.style === "hard" ? "soft" : "hard"; touch(); }
  else if (key === "]") adjustSteps(1);
  else if (key === "[") adjustSteps(-1);
  else if (key === "=" || key === "+") adjustZoom(-1);
  else if (key === "-") adjustZoom(1);
});
window.addEventListener("keyup", (event) => {
  const key = event.key.toLowerCase();
  if (key === "m") S.matterHeld = false;
  if (key === "g") closeOldRadial("furnish");
});

// Option buttons: data-set names the state field, data-value its value.
document.querySelectorAll("[data-set]").forEach((button) => {
  button.addEventListener("click", () => {
    const field = button.dataset.set, raw = button.dataset.value;
    S[field] = raw === "true" ? true : raw === "false" ? false : raw;
    leaveIdleLayer();
    touch();
    syncButtons();
  });
});
function syncButtons() {
  document.querySelectorAll("[data-set]").forEach((button) => button.classList.toggle("on", String(S[button.dataset.set]) === button.dataset.value));
  document.body.dataset.view = S.view;
}

syncButtons();
touch();
document.fonts.load("700 20px Rubik").finally(() => requestAnimationFrame(render));
window.hudWheel = { S, scrollEntry, switchLayer, switchMode }; // hook for scripted checks and captures
