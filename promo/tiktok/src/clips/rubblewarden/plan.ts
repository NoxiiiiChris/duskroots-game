import { Lang } from "../../brand";

/**
 * Clip 07 "Rubble Warden" (a devlog mini clip, user 2026-10-10): the cut through the recorded
 * test fight of the earth elemental (public/footage/elemental, the take delivered raw as
 * Geroellwaechter_Testkampf.mp4). The warden fights by itself and a new take fights
 * differently, so the source frames and views below belong to this take; the hits that shake
 * the picture are read from its events.json.
 */

/** A whole-number punch-in: `scale` screen pixels per footage pixel, centred on the footage point (x, y). */
export type View = { scale: 1 | 2 | 3; x: number; y: number };

/**
 * One piece of the edit: `length` source frames from `src`, shown over `out` output frames
 * (default: as recorded; more is slow motion, a length of 0 holds a still).
 */
export type Cut = { src: number; length: number; out?: number; view: View };

/** The views: where the warden (and the dummy) stand in the footage during each beat. */
const HEAP: View = { scale: 3, x: 548, y: 672 };
const APPROACH: View = { scale: 2, x: 548, y: 920 };
const WAKE: View = { scale: 3, x: 548, y: 800 };
const FIST: View = { scale: 2, x: 530, y: 990 };
const SLAM_WIDE: View = { scale: 2, x: 540, y: 990 };
const SLAM_CLOSE: View = { scale: 3, x: 470, y: 1010 };
const DUEL: View = { scale: 2, x: 540, y: 980 };
const COLUMNS: View = { scale: 2, x: 570, y: 980 };
const DEATH: View = { scale: 3, x: 440, y: 950 };

/** Source frames of the beats the texts hang on (state changes in events.json, or the pose that shows them). */
export const BEAT = {
  walkIn: 118,
  assemble: 191,
  risen: 312,
  blow: 1366,
  fistFree: 1392,
  fistCaught: 1531,
  slam: 543,
  slamHit: 578,
  slamEnd: 626,
  phaseRing: 1672,
  phaseRingEnd: 1704,
  shell: 1725,
  shellEnd: 1835,
  columns: 2980,
  death: 3072,
  dead: 3180,
};

export const CUTS: Cut[] = [
  // The heap rests; the dummy walks in.
  { src: 10, length: BEAT.walkIn - 10, view: HEAP },
  { src: BEAT.walkIn, length: BEAT.assemble - BEAT.walkIn, view: APPROACH },
  // It puts itself together; a still for the name card.
  { src: BEAT.assemble, length: BEAT.risen - BEAT.assemble, view: WAKE },
  { src: BEAT.risen, length: 0, out: 78, view: WAKE },
  // The blow: the fist flies, sticks in the ground, is pulled back and caught.
  { src: 1352, length: BEAT.fistCaught + 4 - 1352, view: FIST },
  // The ground slam, punched in on the hit.
  { src: 530, length: BEAT.slamHit - 530, view: SLAM_WIDE },
  { src: BEAT.slamHit, length: BEAT.slamEnd - BEAT.slamHit, view: SLAM_CLOSE },
  // Phase two (its ring at half speed), then straight on into the stone shell.
  { src: 1622, length: BEAT.phaseRing - 1622, view: DUEL },
  { src: BEAT.phaseRing, length: BEAT.phaseRingEnd - BEAT.phaseRing, out: (BEAT.phaseRingEnd - BEAT.phaseRing) * 2, view: DUEL },
  { src: BEAT.phaseRingEnd, length: BEAT.shellEnd - BEAT.phaseRingEnd, view: DUEL },
  // The rock columns, its death, the heap stays.
  { src: 2972, length: BEAT.death - 2972, view: COLUMNS },
  { src: BEAT.death, length: 288, view: DEATH },
];

const outOf = (cut: Cut) => cut.out ?? cut.length;

/** The output frame each cut starts on, and the footage's whole length (frames). */
export const STARTS: number[] = CUTS.map((_, i) => CUTS.slice(0, i).reduce((sum, cut) => sum + outOf(cut), 0));
export const FOOTAGE_FRAMES = STARTS[STARTS.length - 1] + outOf(CUTS[CUTS.length - 1]);

/** The cut on screen on output frame `frame` and the source frame it shows. */
export const shown = (frame: number): { cut: Cut; index: number; source: number } => {
  let index = 0;
  for (let i = 0; i < CUTS.length; i++) if (STARTS[i] <= frame) index = i;
  const cut = CUTS[index];
  const along = Math.min(outOf(cut) - 1, Math.max(0, frame - STARTS[index]));
  return { cut, index, source: cut.length === 0 ? cut.src : cut.src + Math.floor((along * cut.length) / outOf(cut)) };
};

/** The output frame on which source frame `source` is first seen, or null when the edit leaves it out. */
export const seen = (source: number): number | null => {
  for (let i = 0; i < CUTS.length; i++) {
    const cut = CUTS[i];
    if (cut.length > 0 && source >= cut.src && source < cut.src + cut.length) return STARTS[i] + Math.round(((source - cut.src) * outOf(cut)) / cut.length);
  }
  return null;
};

/** The still under the name card: its first output frame and its length. */
export const NAME_CARD = { at: STARTS[3], frames: outOf(CUTS[3]) };

export const TEXT: Record<Lang, {
  hook: string;
  name: string;
  title: string;
  tags: { heap: string; hands: string; phases: string };
  abilities: { blow: string; slam: string; shell: string; columns: string };
  phase: string;
  note: string;
}> = {
  en: {
    hook: "This pile of rubble\nis a boss.",
    name: "RUBBLE WARDEN",
    title: "Cave mini boss",
    tags: { heap: "Rests as a heap", hands: "Hands free of the body", phases: "Two phases" },
    abilities: { blow: "Thrown Fist", slam: "Ground Slam", shell: "Stone Shell", columns: "Rock Columns" },
    phase: "PHASE 2",
    note: "Devlog: test fight\non a test stage.",
  },
  de: {
    hook: "Dieser Geröllhaufen\nist ein Boss.",
    name: "GERÖLLWÄCHTER",
    title: "Höhlen-Miniboss",
    tags: { heap: "Ruht als Haufen", hands: "Hände frei vom Körper", phases: "Zwei Phasen" },
    abilities: { blow: "Faustwurf", slam: "Bodenschlag", shell: "Steinschale", columns: "Felssäulen" },
    phase: "PHASE 2",
    note: "Devlog: Testkampf\nauf der Testbühne.",
  },
};
