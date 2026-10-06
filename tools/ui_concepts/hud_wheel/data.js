// Content of the mode wheel concept as plain data: every function of today's
// mode strip, radial menu, furnishing ring and matter list, plus the new
// lists for fight and magic and the wheel's modes.
// Names follow game/data/localization/ui.json (de). Stock numbers, costs, spells and
// focus forms are sample values; motif entries are concept icons drawn in code
// (spell_icons.js), no art exists yet.

const LISTS = {
  work: { name: "Werk", icon: "rift_tool/mode_shape", items: [
    { id: "shape", name: "Formen", icon: "rift_tool/mode_shape", sub: "Lasso ziehen baut auf" },
    { id: "dissolve", name: "Auflösen", icon: "rift_tool/mode_dissolve", sub: "Lasso trägt ab, Materie kehrt zurück" },
  ] },
  tpl: { name: "Vorlage", icon: "rift_tool/tpl_free", items: [
    { id: "free", name: "Frei", icon: "rift_tool/tpl_free" },
    { id: "stairs", name: "Treppe", icon: "rift_tool/tpl_stairs" },
    { id: "ramp", name: "Rampe", icon: "rift_tool/tpl_ramp", unknown: true },
    { id: "level", name: "Planieren", icon: "rift_tool/tpl_level" },
    { id: "wall", name: "Mauer", icon: "rift_tool/tpl_wall" },
    { id: "pillar", name: "Säule", icon: "rift_tool/tpl_pillar", unknown: true },
    { id: "swap", name: "Tauschen", icon: "a45/tpl_swap", sub: "Material an Ort und Stelle tauschen" },
  ] },
  mat: { name: "Material", icon: "rift_tool/mat_stone", items: [
    { id: "earth", name: "Erde", icon: "rift_tool/mat_earth", stock: 214 },
    { id: "stone", name: "Stein", icon: "rift_tool/mat_stone", stock: 128 },
    { id: "sand", name: "Sand", icon: "rift_tool/mat_sand", stock: 40 },
    { id: "snow", name: "Schnee", icon: "rift_tool/mat_snow", stock: 18 },
    { id: "wood", name: "Holz", icon: "rift_tool/mat_wood", stock: 96 },
    { id: "clay", name: "Lehm", icon: "rift_tool/mat_clay", stock: 12 },
    { id: "glass", name: "Glas", icon: "rift_tool/mat_glass", stock: 6 },
    { id: "brick", name: "Ziegel", icon: "rift_tool/mat_brick", stock: 24 },
    { id: "basalt", name: "Basalt", icon: "fragment/mat_basalt", stock: 9 },
  ] },
  bld: { name: "Bauten", icon: "a4/ring_bauten", items: [
    { id: "core", cost: 40, name: "Riftkern", icon: "a4/bld_core" },
    { id: "door", cost: 6, name: "Tür", icon: "a4/bld_door" },
    { id: "window", cost: 4, name: "Fenster", icon: "a4/bld_window" },
    { id: "fence", cost: 2, name: "Zaun", icon: "a4/bld_fence", sub: "als Linie gezogen" },
    { id: "chest", cost: 10, name: "Truhe", icon: "a4/bld_chest" },
    { id: "plate", cost: 8, name: "Platte", icon: "a4/bld_plate", sub: "Lasso-Deckel" },
    { id: "roof_gable", cost: 12, name: "Satteldach", icon: "a4/roof_gable", sub: "Lasso-Deckel" },
    { id: "roof_hip", cost: 14, name: "Walmdach", icon: "a4/roof_hip", sub: "Lasso-Deckel" },
    { id: "stairs", cost: 8, name: "Treppe", icon: "rift_tool/tpl_stairs", sub: "findet ihre Höhe selbst" },
    { id: "ladder", cost: 4, name: "Strickleiter", icon: "library/rope", sub: "findet ihre Höhe selbst" },
  ] },
  furn: { name: "Einrichten", icon: "a45/furn_chair", ownPlot: true, items: [
    { id: "bed", cost: 12, name: "Bett", icon: "a45/furn_bed" },
    { id: "table", cost: 8, name: "Tisch", icon: "a45/furn_table" },
    { id: "chair", cost: 4, name: "Stuhl", icon: "a45/furn_chair" },
    { id: "shelf", cost: 6, name: "Regal", icon: "a45/furn_shelf" },
    { id: "rug", cost: 4, name: "Teppich", icon: "a45/furn_rug" },
    { id: "plant", cost: 2, name: "Pflanze", icon: "a45/furn_plant" },
    { id: "picture", cost: 2, name: "Bild", icon: "a45/furn_picture" },
    { id: "lamp", cost: 4, name: "Lampe", icon: "a45/furn_lamp" },
    { id: "lantern", cost: 4, name: "Laterne", icon: "a45/furn_lantern" },
    { id: "crystal_lamp", cost: 10, name: "Kristall-Lampe", icon: "a45/furn_crystal_lamp", locked: "Formsplitter fehlt" },
    { id: "rift_shelf", cost: 14, name: "Riss-Regal", icon: "a45/furn_rift_shelf", locked: "Formsplitter fehlt" },
  ] },
  form: { name: "Fokusform", items: [
    { id: "blade", name: "Klinge", motif: "blade", sub: "Nahkampf · Schlagfolge" },
    { id: "force", name: "Wucht", motif: "force", sub: "Fläche" },
    { id: "thread", name: "Faden", motif: "thread", sub: "Kontrolle" },
    { id: "shard", name: "Splitter", motif: "shard", sub: "Fernkampf" },
  ] },
  spell: { name: "Zauber", icon: "rift_tool/fusion", items: [
    { id: "shield", energy: 4, name: "Rissschild", motif: "shield", sub: "Abwehr · in jeder Form" },
    { id: "discharge", energy: 8, name: "Rissentladung", motif: "bolt", sub: "Stoß · je Fokusform" },
    { id: "bridge", energy: 12, name: "Rissbrücke", motif: "bridge", sub: "Zeichnung · Bewegung" },
    { id: "glide", energy: 6, name: "Gleiten", motif: "aura", sub: "Aura · Bewegung" },
    { id: "slot4", name: "Platz 4", motif: "slot", locked: "ab Kernrang 4" },
  ] },
  element: { name: "Element", icon: "rift_tool/element_flame", items: [
    { id: "nature", name: "Natur", icon: "rift_tool/element_nature" },
    { id: "earth", name: "Erde", icon: "rift_tool/element_earth" },
    { id: "water", name: "Wasser", icon: "rift_tool/element_water" },
    { id: "flame", name: "Flamme", icon: "rift_tool/element_flame" },
    { id: "frost", name: "Frost", icon: "rift_tool/element_frost" },
  ] },
};

// The modes of the wheel; each holds one or more layers (lists).
const MODES = [
  { id: "build", name: "Bauen", icon: "rift_tool/mode_shape", lists: ["work", "tpl", "mat", "bld", "furn"] },
  { id: "fight", name: "Kampf", icon: "rift_tool/mode_fight", lists: ["form"] },
  { id: "magic", name: "Magie", icon: "rift_tool/mode_element", lists: ["spell", "element"] },
  { id: "bind", name: "Binden", icon: "rift_tool/mode_bind", locked: "A7", lists: [] },
];

// Today's mode strip, for the comparison view.
const OLD_MODES = [
  { id: "shape", name: "Formen" }, { id: "dissolve", name: "Auflösen" }, { id: "fight", name: "Kampf" },
  { id: "element", name: "Element", locked: "A6" }, { id: "bind", name: "Binden", locked: "A7" },
];
