import { Lang } from "../../brand";

/**
 * Clip 05 "The Rifthollow": a narrated trailer. The narration (Bill, promo/tiktok/narrator.json)
 * sets the clock: every scene lasts as long as its lines plus a lead and a tail, so the English
 * and German cuts each fit their own read. Measured by tools/narration_timing.py.
 */

export type LineTiming = { seconds: number; pauses: [number, number][] };
export type Timing = Record<Lang, Record<string, LineTiming>>;

export type SceneId =
  | "open" | "establish" | "veins" | "wake" | "walk" | "montage"
  | "dusk" | "night" | "sylvaroth" | "runes" | "end";

/** Narration lines per scene and the air around them (s). */
export const SCENES: { id: SceneId; lines: string[]; lead: number; tail: number }[] = [
  { id: "open", lines: ["01"], lead: 1.6, tail: 0.5 },
  { id: "establish", lines: ["02"], lead: 0.5, tail: 0.5 },
  { id: "veins", lines: ["03"], lead: 0.4, tail: 0.8 },
  { id: "wake", lines: ["04", "05"], lead: 1.4, tail: 0.6 },
  { id: "walk", lines: ["06"], lead: 0.4, tail: 0.3 },
  { id: "montage", lines: ["07"], lead: 0.3, tail: 0.9 },
  { id: "dusk", lines: ["08"], lead: 0.8, tail: 0.9 },
  { id: "night", lines: ["09"], lead: 0.6, tail: 0.7 },
  // Heartbeat in the dark before the name, then the walk-in.
  { id: "sylvaroth", lines: ["10"], lead: 5.0, tail: 3.0 },
  { id: "runes", lines: ["11"], lead: 0.6, tail: 1.2 },
  { id: "end", lines: [], lead: 4.0, tail: 0 },
];

/** Silence between two lines of one scene (s) and the cross-fade between scenes (s). */
export const LINE_GAP = 0.7;
export const CROSSFADE = 0.6;
/** The montage cuts on the last four pauses of its line ("The stone. The water. The root. The ash."). */
export const MONTAGE_SHOTS = ["stone", "water", "root", "ash"] as const;
export const MONTAGE_CUT_FADE = 0.12;

export type LaidLine = { id: string; start: number; seconds: number; pauses: [number, number][] };
export type LaidScene = { id: SceneId; start: number; end: number; lines: LaidLine[] };

/** Absolute scene and line times (s) for one language. */
export const layout = (timing: Timing, lang: Lang): { scenes: LaidScene[]; total: number } => {
  let t = 0;
  const scenes = SCENES.map((spec) => {
    const start = t;
    let at = start + spec.lead;
    const lines = spec.lines.map((id, i) => {
      const line = timing[lang][id];
      const laid = { id, start: at + (i > 0 ? LINE_GAP : 0), seconds: line.seconds, pauses: line.pauses };
      at = laid.start + line.seconds;
      return laid;
    });
    t = at + spec.tail;
    return { id: spec.id, start, end: t, lines };
  });
  return { scenes, total: t };
};

/** Montage cut times (s, absolute): the ends of the line's last four pauses. */
export const montageCuts = (scene: LaidScene): number[] => {
  const line = scene.lines[0];
  return line.pauses.slice(-MONTAGE_SHOTS.length).map(([, end]) => line.start + end - MONTAGE_CUT_FADE);
};

/** On-screen text: short beats only; the narrator tells the long story. */
export const TEXT: Record<Lang, Record<string, string>> = {
  en: {
    establish: "Before the first morning",
    veins: "The rifts still breathe.",
    title: "RIFTHOLLOW",
    wake: "No name. No memory.",
    walk: "A vessel, made to be filled.",
    stone: "STONE", water: "WATER", root: "ROOT", ash: "ASH",
    dusk: "Waiting for an answer.",
    night: "Something has stirred.",
    sylvaroth: "SYLVAROTH",
    warden: "The Warden of Roots",
    runes: "More stories to come.",
  },
  de: {
    establish: "Vor dem ersten Morgen",
    veins: "Die Risse atmen noch.",
    title: "RIFTHOLLOW",
    wake: "Kein Name. Keine Erinnerung.",
    walk: "Ein Gefäß, gemacht, um gefüllt zu werden.",
    stone: "STEIN", water: "WASSER", root: "WURZEL", ash: "ASCHE",
    dusk: "Wartet auf eine Antwort.",
    night: "Etwas hat sich geregt.",
    sylvaroth: "SYLVAROTH",
    warden: "Der Hüter der Wurzeln",
    runes: "Weitere Geschichten folgen.",
  },
};

/** Force runes of the finale, in the order of the Ancients (public/runes, tools/rune_glyphs.py). */
export const FORCES = ["nature", "earth", "water", "flame", "frost", "sun", "moon", "star"] as const;
