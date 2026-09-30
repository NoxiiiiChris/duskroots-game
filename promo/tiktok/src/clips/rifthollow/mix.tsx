import { Audio } from "@remotion/media";
import { interpolate, staticFile, useVideoConfig } from "remotion";
import { Lang } from "../../brand";
import { LaidScene } from "./plan";

/**
 * Clip 05 sound: Bill's narration, the user's own music (morning theme, then the title theme
 * from dusk; alpha-plan §9), game ambience and game sounds (game/assets/runtime/audio, linked as
 * public/game_audio) and the trailer effects generated for this clip (public/sfx/clip05).
 */

export type Cue = { src: string; at: number; volume: number };
export type Bed = { src: string; from: number; to: number; volume: number };

export const game = (id: string, take = 1) => `game_audio/sfx/${id}/${id}_${String(take).padStart(2, "0")}.ogg`;
export const trailer = (id: string, take = 1) => `sfx/clip05/${id}/${id}_${String(take).padStart(2, "0")}.mp3`;

const MUSIC = {
  morning: { src: "game_audio/music/sun_dappled_glade.mp3", seconds: 68.49 },
  night: { src: "game_audio/music/a_chapter_of_cold_ink.mp3", seconds: 60.76 },
};
/** Music level, its dip under the narrator, fades (s). */
const MUSIC_LEVEL = 0.34;
const MUSIC_DUCKED = 0.17;
const DUCK_RAMP = 0.45;
const MUSIC_FADE = 4;
const BED_FADE = 1.2;

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

/** Music gain at second `t`: ducked while a line is spoken, ramped at the line ends. */
const duck = (t: number, lines: { start: number; seconds: number }[]) => {
  let gain = MUSIC_LEVEL;
  for (const line of lines) {
    const inside = interpolate(t, [line.start - DUCK_RAMP, line.start, line.start + line.seconds, line.start + line.seconds + DUCK_RAMP], [0, 1, 1, 0], clamp);
    gain = Math.min(gain, MUSIC_LEVEL - (MUSIC_LEVEL - MUSIC_DUCKED) * inside);
  }
  return gain;
};

/** A music piece from `from` to `to` (s), looped with a cross-fade if it is shorter. */
const MusicPiece: React.FC<{ piece: keyof typeof MUSIC; from: number; to: number; lines: { start: number; seconds: number }[] }> = ({ piece, from, to, lines }) => {
  const { fps } = useVideoConfig();
  const { src, seconds } = MUSIC[piece];
  const starts: number[] = [];
  for (let s = from; s < to; s += seconds - MUSIC_FADE) starts.push(s);
  return (
    <>
      {starts.map((start, i) => {
        const end = Math.min(to, start + seconds);
        return (
          <Audio
            key={i}
            src={staticFile(src)}
            from={Math.round(start * fps)}
            durationInFrames={Math.round((end - start) * fps)}
            volume={(f) => {
              const t = start + f / fps;
              const edge = interpolate(t, [start, start + MUSIC_FADE, end - MUSIC_FADE, end], [0, 1, 1, 0], clamp);
              return edge * duck(t, lines);
            }}
          />
        );
      })}
    </>
  );
};

export const Mix: React.FC<{ lang: Lang; scenes: LaidScene[]; total: number; beds: Bed[]; cues: Cue[] }> = ({ lang, scenes, total, beds, cues }) => {
  const { fps } = useVideoConfig();
  const lines = scenes.flatMap((s) => s.lines);
  const scene = (id: string) => scenes.find((s) => s.id === id)!;
  const dusk = scene("dusk").start;
  return (
    <>
      {lines.map((line) => (
        <Audio key={line.id} src={staticFile(`narration/rifthollow/${lang}/${line.id}.mp3`)} from={Math.round(line.start * fps)} />
      ))}
      <MusicPiece piece="morning" from={scene("establish").start - 1} to={dusk + MUSIC_FADE} lines={lines} />
      <MusicPiece piece="night" from={dusk} to={total} lines={lines} />
      {beds.map((bed, i) => (
        <Audio
          key={`bed${i}`}
          src={staticFile(bed.src)}
          loop
          from={Math.round(bed.from * fps)}
          durationInFrames={Math.round((bed.to - bed.from) * fps)}
          volume={(f) => bed.volume * interpolate(f / fps, [0, BED_FADE, bed.to - bed.from - BED_FADE, bed.to - bed.from], [0, 1, 1, 0], clamp)}
        />
      ))}
      {cues.map((cue, i) => (
        <Audio key={`cue${i}`} src={staticFile(cue.src)} from={Math.max(0, Math.round(cue.at * fps))} volume={cue.volume} />
      ))}
    </>
  );
};
