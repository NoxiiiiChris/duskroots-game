// The concept's rules without the page: node tools/ui_concepts/inventory/model_test.js
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const context = vm.createContext({ console });
for (const file of ["data.js", "model.js"]) vm.runInContext(fs.readFileSync(path.join(__dirname, file), "utf8"), context);
const run = (code) => vm.runInContext(code, context);
let failures = 0;
const check = (name, ok) => { if (!ok) failures++; console.log(`${ok ? "ok  " : "FAIL"} ${name}`); };

check("a stroke refuses what cannot be built, and keeps it", run(`(() => {
  const s = emptyState();
  const before = count(s.bag, "mat:essence");
  const result = stroke(s, "mat:essence", 40);
  return !result.ok && count(s.bag, "mat:essence") === before;
})()`));
check("a stroke builds as much as there is", run(`(() => {
  const s = emptyState();
  s.onPlot = false;
  const result = stroke(s, "mat:glass", 40);
  return result.ok && result.n === 22 && count(s.bag, "mat:glass") === 0;
})()`));
check("a stroke of a part is refused", run(`!stroke(emptyState(), "piece:door", 40).ok`));
check("a stroke with nothing left is refused", run(`(() => {
  const s = emptyState();
  return !stroke(s, "mat:snow", 40).ok;
})()`));
check("a refused craft uses nothing", run(`(() => {
  const s = emptyState();
  s.chest.fill(null);
  s.bag[0] = { id: "mat:stone", n: 3 };
  for (let i = 1; i < BAG_SIZE; i++) s.bag[i] = { id: "furn:chair", n: 20 };
  return !craft(s, shapeId("slope", "stone")).ok && s.bag[0].n === 3;
})()`));
check("death takes 10 % of a stack, a single part stays", run(`(() => {
  const s = emptyState();
  die(s);
  return count(s.bag, "mat:stone") === 216 && count(s.bag, "piece:door") === 2;
})()`));
check("what does not fit goes to the pile", run(`(() => {
  const s = emptyState();
  for (let i = 0; i < BAG_SIZE; i++) s.bag[i] = { id: "furn:chair", n: 20 };
  return gain(s, "mat:earth", 400) === 400 && s.piles[0].n === 400;
})()`));
console.log(failures ? `${failures} FAILED` : "all passed");
process.exit(failures ? 1 : 0);
