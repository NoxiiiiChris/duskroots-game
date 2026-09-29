/**
 * Time remapping for captured footage: speed ramps, holds and slow motion.
 * A timeline is a list of segments over source frames; `build` expands it
 * into one source frame per output frame.
 */
export type Segment =
  | { hold: number; frames: number }
  | { from: number; to: number; speed: number };

export type Remap = {
  /** Source frame shown at each output frame. */
  src: number[];
  /** First output frame that shows `source` (or later). */
  outOf: (source: number) => number;
};

export const buildRemap = (segments: Segment[]): Remap => {
  const src: number[] = [];
  for (const s of segments) {
    if ("hold" in s) {
      for (let i = 0; i < s.frames; i++) src.push(s.hold);
      continue;
    }
    const count = Math.round((s.to - s.from) / s.speed);
    for (let i = 0; i < count; i++) src.push(Math.floor(s.from + i * s.speed));
  }
  return {
    src,
    outOf: (source) => {
      const at = src.findIndex((f) => f >= source);
      return at < 0 ? src.length : at;
    },
  };
};
