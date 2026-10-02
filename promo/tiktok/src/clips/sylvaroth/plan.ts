import { Lang, VIDEO } from "../../brand";
import { LineTiming, Timing } from "../../narration";

/**
 * Clip 06 "Sylvaroth": the Warden of Roots introduced in one performance on the Ancients'
 * test stage (game/tests/promo/promo_sylvaroth.gd), recorded with three cameras. The edit cuts
 * between the cameras along the performance; the narration (promo/tiktok/narration/sylvaroth.json)
 * sets how long each calm stretch lasts, so the English and German cuts each fit their own read.
 * His rising and his wrath run without words: there his own sounds carry the picture.
 */

/** A captured camera pass: its frame count, the frame of each beat and every cue and blow. */
export type Take = { frames: number; marks: Record<string, number>; events: { name: string; frame: number }[] };

/** Cameras of the capture (footage/sylvaroth_<camera>). */
export type Camera = "vista" | "hero" | "chest";

/**
 * A view: a camera and a digital crop around the point where he stands in that camera's frame
 * (0..1). The crops are whole texel factors: vista 2x -> wide 3x, chest 8x -> crystal 12x.
 */
export type ViewId = "vista" | "wide" | "hero" | "chest" | "crystal";
export const VIEWS: Record<ViewId, { camera: Camera; scale: number; origin: [number, number] }> = {
  vista: { camera: "vista", scale: 1, origin: [0.5, 0.48] },
  wide: { camera: "vista", scale: 1.5, origin: [0.5, 0.48] },
  hero: { camera: "hero", scale: 1, origin: [0.5, 0.5] },
  chest: { camera: "chest", scale: 1, origin: [0.5, 0.5] },
  crystal: { camera: "chest", scale: 1.5, origin: [0.5, 0.55] },
};

export type SectionId = "intro" | "emerge" | "awaken" | "idle" | "walk" | "wrath" | "calm" | "gone" | "runes" | "end";

/** One cut: `seconds` of the performance from source frame `src`, seen through `view`. */
export type Cut = { at: number; seconds: number; src: number; view: ViewId; section: SectionId; push?: [number, number] };
export type LaidLine = LineTiming & { id: string; start: number };
export type Ability = { clip: string; at: number; until: number };
export type Laid = {
  cuts: Cut[];
  lines: Record<string, LaidLine>;
  sections: Record<SectionId, { start: number; end: number }>;
  abilities: Ability[];
  total: number;
};

const FPS = VIDEO.fps;
/** Air before the first line and around the lines (s). */
const LEAD_IN = 1.0;
const LINE_AIR = 0.5;
const LINE_GAP = 0.8;
/** The name falls this long after the awakening begins (his glow flares at 2.2 s). */
const NAME_AT = 1.2;
/** Where a line is split for a camera change: the pause nearest this share of the line. */
const SPLIT_INTRO = 0.45;
const SPLIT_CORE = 0.66;
const SPLIT_WRATH = 0.5;
const SPLIT_BOW = 0.45;
/** The walk is seen wide for this long (s), then from the hero camera until he has stood this long (s). */
const WALK_WIDE = 3.2;
const ARRIVED = 0.6;
/** The bow: the line's split falls on his kneeling, this long into the calm clip (s). */
const KNEEL_AT = 1.3;
/** The camera leaves him this long before he sinks (s). */
const SINK_LEAD = 0.3;
/** Runes and end card (s) and the slow push of a cut (scale gain). */
const RUNES_TAIL = 0.9;
const END_SECONDS = 3.6;
const PUSH = 0.04;
/** The empty glade pulls back from the wide crop to the whole vista. */
const PULL_BACK: [number, number] = [1.5, 1];

/**
 * His wrath: per clip the part shown (s into the clip) and where the camera changes inside it
 * (the wind-up from the hero camera, the blow wide; a roar stays on his chest).
 */
export const WRATH: { clip: string; from: number; to: number; views: [ViewId, number][] }[] = [
  { clip: "roar", from: 0.4, to: 3.0, views: [["chest", 0.4]] },
  { clip: "swipe_combo", from: 0, to: 2.3, views: [["hero", 0]] },
  { clip: "root_spikes", from: 0.5, to: 3.0, views: [["hero", 0.5], ["wide", 1.15]] },
  { clip: "thorn_volley", from: 0.5, to: 2.5, views: [["hero", 0.5], ["wide", 1.15]] },
  { clip: "attack_primordial", from: 0.5, to: 4.0, views: [["hero", 0.5], ["wide", 1.85]] },
];

/** The end of the pause nearest `share` of a line (s into the line). */
export const splitAt = (line: LineTiming, share: number): number => {
  const pauses = line.pauses.length ? line.pauses : [[line.seconds * share, line.seconds * share] as [number, number]];
  return pauses.reduce((best, p) => (Math.abs(p[0] - line.seconds * share) < Math.abs(best[0] - line.seconds * share) ? p : best))[1];
};

/** The edit of one language: cuts through the performance, narration times, sections. */
export const layout = (timing: Timing, lang: Lang, take: Take): Laid => {
  const line = (id: string) => timing[lang][id];
  const mark = (name: string) => take.marks[name] / FPS;
  const cuts: Cut[] = [];
  const lines: Record<string, LaidLine> = {};
  const sections = {} as Laid["sections"];
  const abilities: Ability[] = [];
  let t = 0;
  /** Adds cuts for source seconds [from, to), the view changing at the given source seconds. */
  const add = (section: SectionId, from: number, to: number, views: [ViewId, number][], push?: [number, number]) => {
    views.forEach(([view, at], i) => {
      const start = Math.max(from, at);
      const end = Math.min(to, views[i + 1]?.[1] ?? to);
      if (end <= start) return;
      cuts.push({ at: t + start - from, seconds: end - start, src: Math.round(start * FPS), view, section, push: push ?? [1, 1 + PUSH] });
    });
    sections[section] = { start: sections[section]?.start ?? t, end: t + to - from };
    t += to - from;
  };
  const say = (id: string, start: number) => {
    lines[id] = { id, start, ...line(id) };
  };

  // The glade at dusk, his heart under the soil: the first line ends as the ground breaks.
  const intro = LEAD_IN + line("01").seconds + LINE_AIR;
  const introFrom = Math.max(0, mark("emerge") - intro);
  say("01", t + mark("emerge") - introFrom - LINE_AIR - line("01").seconds);
  add("intro", introFrom, mark("emerge"), [["vista", introFrom], ["wide", introFrom + lines["01"].start + splitAt(line("01"), SPLIT_INTRO)]]);

  // He rises without a word: wide as the ground breaks, close as he pushes up.
  add("emerge", mark("emerge"), mark("resonance_awaken"), [["wide", mark("emerge")], ["hero", mark("emerge") + 1.9]]);

  // The awakening on his chest; his name falls as the glow flares.
  say("02", t + NAME_AT);
  add("awaken", mark("resonance_awaken"), mark("idle"), [["chest", mark("resonance_awaken")]]);

  // He breathes; the narrator tells what he is, the camera goes to his core for the last words.
  say("03", t + LINE_AIR);
  const idle = LINE_AIR + line("03").seconds + LINE_AIR;
  add("idle", mark("idle"), mark("idle") + idle, [
    ["hero", mark("idle")],
    ["chest", mark("idle") + LINE_AIR + (line("03").pauses[1]?.[1] ?? line("03").seconds * SPLIT_CORE * 0.5)],
    ["crystal", mark("idle") + LINE_AIR + splitAt(line("03"), SPLIT_CORE)],
  ]);

  // His walk and the breath after it carry two lines and run straight into the roar.
  const walk = LINE_AIR + line("04").seconds + LINE_GAP + line("05").seconds + LINE_AIR;
  const roar = mark("roar") + WRATH[0].from;
  const walkFrom = Math.max(mark("walk") - 0.5, roar - walk);
  const lead = roar - walkFrom - walk;
  say("04", t + lead + LINE_AIR);
  say("05", lines["04"].start + line("04").seconds + LINE_GAP);
  const src = (at: number) => walkFrom + at - t;
  add("walk", walkFrom, roar, [
    ["wide", walkFrom],
    ["hero", mark("walk") + WALK_WIDE],
    ["wide", mark("pause") + ARRIVED],
    ["chest", src(lines["04"].start + line("04").seconds + LINE_GAP / 2)],
    ["hero", src(lines["05"].start + splitAt(line("05"), SPLIT_WRATH))],
  ]);

  // His wrath: one clip after another, the breath between them cut away.
  for (const act of WRATH) {
    const from = mark(act.clip);
    abilities.push({ clip: act.clip, at: t, until: t + act.to - act.from });
    add("wrath", from + act.from, from + act.to, act.views.map(([view, at]) => [view, from + at]));
  }

  // Calmed: the line's turn ("then he bows his head") falls on his kneeling; he sinks as it ends.
  const turn = splitAt(line("06"), SPLIT_BOW);
  const calmFrom = Math.max(mark("still"), mark("calm") + KNEEL_AT - turn - LINE_GAP);
  say("06", t + mark("calm") + KNEEL_AT - turn - calmFrom);
  add("calm", calmFrom, mark("gone"), [["chest", calmFrom], ["hero", mark("calm")], ["wide", mark("submerge") - SINK_LEAD]]);

  // The empty glade, his heart beating on.
  say("07", t + LINE_GAP);
  const gone = Math.min(take.frames / FPS - mark("gone"), LINE_GAP + line("07").seconds + LINE_AIR);
  add("gone", mark("gone"), mark("gone") + gone, [["vista", mark("gone")]], PULL_BACK);

  // One of eight, then the end card.
  say("08", t + LINE_AIR);
  sections.runes = { start: t, end: t + LINE_AIR + line("08").seconds + RUNES_TAIL };
  sections.end = { start: sections.runes.end, end: sections.runes.end + END_SECONDS };
  return { cuts, lines, sections, abilities, total: sections.end.end };
};

/** The output second a source frame of the performance is seen at, or null when it is cut away. */
export const seenAt = (cuts: Cut[], frame: number): number | null => {
  const cut = cuts.find((c) => frame >= c.src && frame < c.src + Math.round(c.seconds * FPS));
  return cut ? cut.at + (frame - cut.src) / FPS : null;
};

/** On-screen text: the name card, the detail tags, his abilities, the tease. */
export const TEXT: Record<Lang, { name: string; title: string; tags: string[]; abilities: Record<string, string>; runes: string }> = {
  en: {
    name: "SYLVAROTH",
    title: "The Warden of Roots",
    tags: ["Ancient of Nature", "Height: 6 m", "Core: living green", "Fragment: Moosling"],
    abilities: { roar: "Primal Roar", swipe_combo: "Bough Swipes", root_spikes: "Root Spikes", thorn_volley: "Thorn Volley", attack_primordial: "Primordial Slam" },
    runes: "One of eight.",
  },
  de: {
    name: "SYLVAROTH",
    title: "Der Hüter der Wurzeln",
    tags: ["Uralter der Natur", "Größe: 6 m", "Kern: lebendiges Grün", "Fragment: Moosling"],
    abilities: { roar: "Urgebrüll", swipe_combo: "Asthiebe", root_spikes: "Wurzelstacheln", thorn_volley: "Dornensalve", attack_primordial: "Urschlag" },
    runes: "Einer von acht.",
  },
};
