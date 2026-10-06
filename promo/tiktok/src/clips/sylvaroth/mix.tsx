import { Audio } from "@remotion/media";
import { interpolate, staticFile, useVideoConfig } from "remotion";
import { Lang } from "../../brand";
import { Cue, game, trailer } from "../../sound";
import { Laid, LaidLine, seenAt, Take } from "./plan";

/**
 * Clip 06 sound (user 2026-10-02: nothing may clash with the narrator, and Sylvaroth's own
 * sounds must be heard): the narrator, his game sounds placed on the cues the capture recorded,
 * the user's track under the middle of the clip, a few trailer effects. No ambience bed at all;
 * his rising and his wrath have no narration, and whatever sounds while a line is spoken is
 * turned down. Levels are relative to the narrator at 1; the render lifts and limits the sum.
 */

/** The user's track for this clip and how long it sounds before its own fade ends (s). */
const MUSIC = "music/rifthollow_descent.mp3";
const MUSIC_AUDIBLE = 55;
/** Music level between the lines, under the narrator, and its fades (s). */
const MUSIC_LEVEL = 0.17;
const MUSIC_UNDER_VOICE = 0.05;
const MUSIC_FADE_IN = 2.5;
const VOICE_RAMP = 0.5;
/** His sounds while a line is spoken: this share of their level. */
const UNDER_VOICE = 0.45;
/** A sound counts as under the narrator when a line is spoken within this long after it starts (s). */
const VOICE_REACH = 0.6;

/** His sounds: takes per event (game/assets/runtime/audio/sfx/sfx_cr_sylv_<event>) and level. */
const SYLVAROTH: Record<string, { takes: number; level: number }> = {
  step: { takes: 6, level: 0.42 },
  breath_in: { takes: 3, level: 0.28 },
  breath_out: { takes: 3, level: 0.28 },
  creak: { takes: 4, level: 0.28 },
  emerge: { takes: 3, level: 0.5 },
  submerge: { takes: 2, level: 0.45 },
  stir: { takes: 2, level: 0.35 },
  pulse: { takes: 3, level: 0.4 },
  crystal: { takes: 2, level: 0.36 },
  roar: { takes: 2, level: 0.55 },
  slam: { takes: 3, level: 0.55 },
  swipe: { takes: 4, level: 0.42 },
  roots: { takes: 4, level: 0.45 },
  thorns: { takes: 3, level: 0.42 },
  spores: { takes: 2, level: 0.35 },
  calm: { takes: 2, level: 0.4 },
};
const CUE_PREFIX = "cue:sfx_cr_sylv_";
/** The grass under each foot he sets down, and the trailer effects. */
const FOOTFALL = { id: "sfx_step_grass", takes: 8, level: 0.2 };
const TREMORS = ["blow:emerge", "blow:attack_primordial"];
const TREMOR_LEVEL = 0.3;
const HIT_LEVEL = 0.4;
const WHOOSH_LEVEL = 0.22;
const WHOOSH_LEAD = 0.15;
const RUNES_LEVEL = 0.2;
const END_HIT_LEVEL = 0.5;

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

/** 0..1: how much the narrator is speaking at second `t` (ramped at the line ends). */
const voice = (t: number, lines: LaidLine[]) =>
  Math.max(0, ...lines.map((l) => interpolate(t, [l.start - VOICE_RAMP, l.start, l.start + l.seconds, l.start + l.seconds + VOICE_RAMP], [0, 1, 1, 0], clamp)));

/** Every sound of the clip besides narrator and music. */
export const soundPlan = (laid: Laid, take: Take): Cue[] => {
  const lines = Object.values(laid.lines);
  const spoken = (at: number) => lines.some((l) => at + VOICE_REACH > l.start && at < l.start + l.seconds);
  const under = (at: number, level: number) => level * (spoken(at) ? UNDER_VOICE : 1);
  const cues: Cue[] = [];
  const played: Record<string, number> = {};
  const next = (id: string, takes: number) => (played[id] = (played[id] ?? 0) + 1, ((played[id] - 1) % takes) + 1);
  for (const event of take.events) {
    const at = seenAt(laid.cuts, event.frame);
    if (at === null) continue;
    if (event.name.startsWith(CUE_PREFIX)) {
      const id = event.name.slice(CUE_PREFIX.length);
      const sound = SYLVAROTH[id];
      if (sound) cues.push({ src: game(`sfx_cr_sylv_${id}`, next(id, sound.takes)), at, volume: under(at, sound.level) });
    } else if (event.name === "cue:footfall") {
      cues.push({ src: game(FOOTFALL.id, next(FOOTFALL.id, FOOTFALL.takes)), at, volume: under(at, FOOTFALL.level) });
    } else if (TREMORS.includes(event.name) && next(event.name, 1) && played[event.name] === 1) {
      // The ground rumbles once under his rising and under the slam.
      cues.push({ src: trailer("sfx_promo_ground_tremor"), at, volume: under(at, TREMOR_LEVEL) });
    }
  }
  const flare = seenAt(laid.cuts, take.events.find((e) => e.name === `${CUE_PREFIX}pulse`)?.frame ?? -1);
  if (flare !== null) cues.push({ src: trailer("sfx_promo_trailer_hit"), at: flare, volume: HIT_LEVEL });
  for (const ability of laid.abilities) cues.push({ src: trailer("sfx_promo_whoosh"), at: Math.max(0, ability.at - WHOOSH_LEAD), volume: WHOOSH_LEVEL });
  cues.push({ src: trailer("sfx_promo_rune_glow"), at: laid.sections.runes.start, volume: RUNES_LEVEL });
  cues.push({ src: trailer("sfx_promo_trailer_hit"), at: laid.sections.end.start, volume: END_HIT_LEVEL });
  return cues;
};

export const Mix: React.FC<{ lang: Lang; laid: Laid; take: Take }> = ({ lang, laid, take }) => {
  const { fps } = useVideoConfig();
  const lines = Object.values(laid.lines);
  // The track enters after the awakening and its own fade falls on his calming.
  const sink = seenAt(laid.cuts, take.marks.submerge) ?? laid.sections.calm.end;
  const musicFrom = Math.max(laid.sections.idle.start, sink - MUSIC_AUDIBLE);
  return (
    <>
      {lines.map((line) => (
        <Audio key={line.id} src={staticFile(`narration/sylvaroth/${lang}/${line.id}.mp3`)} from={Math.round(line.start * fps)} />
      ))}
      <Audio
        src={staticFile(MUSIC)}
        from={Math.round(musicFrom * fps)}
        volume={(f) => {
          const t = musicFrom + f / fps;
          const level = MUSIC_LEVEL - (MUSIC_LEVEL - MUSIC_UNDER_VOICE) * voice(t, lines);
          return level * interpolate(f / fps, [0, MUSIC_FADE_IN], [0, 1], clamp);
        }}
      />
      {soundPlan(laid, take).map((cue, i) => (
        <Audio key={i} src={staticFile(cue.src)} from={Math.round(cue.at * fps)} volume={cue.volume} />
      ))}
    </>
  );
};
