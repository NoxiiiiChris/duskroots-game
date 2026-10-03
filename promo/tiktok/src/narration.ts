import { Lang } from "./brand";

/** A narrated line as measured by tools/narration_timing.py: its length and the speech pauses inside it (s). */
export type LineTiming = { seconds: number; pauses: [number, number][] };
export type Timing = Record<Lang, Record<string, LineTiming>>;
