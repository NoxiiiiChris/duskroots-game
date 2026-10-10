import { contrast } from "@remotion/effects/contrast";
import { exposure } from "@remotion/effects/exposure";
import { AbsoluteFill, CalculateMetadataFunction, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { COLORS, Lang, VIDEO } from "../../brand";
import { Caption, TitleWord } from "../../Caption";
import { Endcard } from "../../Endcard";
import { Footage } from "../../Footage";
import { Flash, Impact, impactOffset } from "../../fx/Atmosphere";
import { Tag } from "../sylvaroth/overlays";
import { BEAT, FOOTAGE_FRAMES, NAME_CARD, seen, shown, TEXT } from "./plan";

/**
 * Clip 07 "Rubble Warden": the earth elemental's test fight cut into a devlog mini clip that
 * introduces the idea (a cave mini boss that rests as a heap, puts itself together, fights with
 * free hands and has two phases). Light on purpose (user 2026-10-10): whole-number punch-ins,
 * a short shake and flash on hits, one slow motion, the texts, the end card. Ships silent.
 */
const FOLDER = "footage/elemental";

type Cue = { frame: number; name: string };
export type RubbleWardenProps = { lang: Lang; cues: Cue[] };

const ENDCARD_FADE = 36;
const ENDCARD_FRAMES = 150;
const ENDCARD_AT = FOOTAGE_FRAMES - ENDCARD_FADE;

export const rubbleWardenMetadata: CalculateMetadataFunction<RubbleWardenProps> = async ({ props, abortSignal }) => {
  const events: { events: Cue[] } = await fetch(staticFile(`${FOLDER}/events.json`), { signal: abortSignal }).then((r) => r.json());
  const cues = events.events.filter((event) => event.name.replace(CUE, "") in HITS);
  return { durationInFrames: ENDCARD_AT + ENDCARD_FRAMES, fps: VIDEO.fps, props: { ...props, cues } };
};

/** The warden's sound cues that shake the picture: the first swing (px) and how long it rings (s). */
const CUE = "cue:sfx_cr_elem_earth_";
const HITS: Record<string, { amplitude: number; seconds: number }> = {
  assemble: { amplitude: 6, seconds: 0.5 },
  blow_hit: { amplitude: 10, seconds: 0.3 },
  blow_catch: { amplitude: 4, seconds: 0.2 },
  slam_hit: { amplitude: 18, seconds: 0.6 },
  shell_hit: { amplitude: 14, seconds: 0.5 },
  column_hit: { amplitude: 6, seconds: 0.2 },
  death: { amplitude: 8, seconds: 0.5 },
};
/** The phase change's ring has no cue of its own: it shakes from the frame it bursts on. */
const RING_HIT = { amplitude: 12, seconds: 0.6 };

/** A little lift for the dusk footage on a phone screen, and a soft vignette over the finished picture. */
const GRADE = { stops: 0.22, contrast: 1.06 };
const VIGNETTE = `radial-gradient(ellipse at 50% 50%, transparent 52%, ${COLORS.ink}99 100%)`;
/** Flashes (frames, colour, peak): the name card, the slam, the phase ring, the shell's burst. */
const FLASH_FRAMES = 20;
const FLASH = { amber: "#ffd9a0", peak: 0.32 };
/** Texts (px from the top, px high) and how long they stay (s). */
const HOOK = { top: 300, size: 76, from: 0.2 };
const NAME = { top: 290, size: 92 };
const TITLE = { top: 420, size: 60, after: 0.25 };
const ABILITY = { top: 320, size: 84, seconds: 1.5 };
const PHASE = { top: 310, size: 128 };
const TAG_TOP = 1400;
const HEAP_TAG_AT = 1.0;
const NOTE = { top: 380, size: 56, after: 0.3 };

/** A source frame's place in the edit; far ahead when the edit leaves it out, so its text never shows. */
const at = (source: number): number => seen(source) ?? Number.MAX_SAFE_INTEGER;

export const RubbleWarden: React.FC<RubbleWardenProps> = ({ lang, cues }) => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const f = (s: number) => Math.round(s * fps);
  const text = TEXT[lang];
  const { cut, source } = shown(frame);
  const { scale, x, y } = cut.view;

  const impacts: Impact[] = [{ at: at(BEAT.phaseRing), amplitude: RING_HIT.amplitude, length: f(RING_HIT.seconds) }];
  for (const cue of cues) {
    const hit = HITS[cue.name.replace(CUE, "")];
    const on = seen(cue.frame);
    if (hit && on !== null) impacts.push({ at: on, amplitude: hit.amplitude, length: f(hit.seconds) });
  }
  // Whole footage pixels only: the punch-in and the shake keep the pixel art on its grid.
  const [shakeX, shakeY] = impactOffset(frame, impacts, scale);
  const left = Math.min(0, Math.max(width - width * scale, width / 2 - x * scale));
  const top = Math.min(0, Math.max(height - height * scale, height / 2 - y * scale));

  const ability = (label: string, source: number, until: number) => (
    <Caption text={label} from={at(source)} to={Math.min(at(source) + f(ABILITY.seconds), until)} top={ABILITY.top} size={ABILITY.size} color={COLORS.moss} />
  );

  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.ink }}>
      <AbsoluteFill style={{ transformOrigin: "0 0", scale, translate: `${left + shakeX}px ${top + shakeY}px` }}>
        <Footage folder={FOLDER} frame={source} effects={[exposure({ stops: GRADE.stops }), contrast({ amount: GRADE.contrast })]} />
      </AbsoluteFill>
      <AbsoluteFill style={{ background: VIGNETTE, pointerEvents: "none" }} />
      <Flash at={NAME_CARD.at} length={FLASH_FRAMES} color={FLASH.amber} peak={FLASH.peak} />
      <Flash at={at(BEAT.slamHit)} length={FLASH_FRAMES} color={FLASH.amber} peak={FLASH.peak} />
      <Flash at={at(BEAT.phaseRing)} length={FLASH_FRAMES} color={FLASH.amber} peak={FLASH.peak} />

      <Caption text={text.hook} from={f(HOOK.from)} to={at(BEAT.assemble)} top={HOOK.top} size={HOOK.size} />
      <Tag text={text.tags.heap} from={f(HEAP_TAG_AT)} to={at(BEAT.assemble)} top={TAG_TOP} />

      <TitleWord text={text.name} from={NAME_CARD.at} to={NAME_CARD.at + NAME_CARD.frames - 1} size={NAME.size} top={NAME.top} />
      <Caption text={text.title} from={NAME_CARD.at + f(TITLE.after)} to={NAME_CARD.at + NAME_CARD.frames} top={TITLE.top} size={TITLE.size} entrance="whisper" />

      {ability(text.abilities.blow, BEAT.blow, at(BEAT.fistCaught))}
      <Tag text={text.tags.hands} from={at(BEAT.fistFree)} to={at(BEAT.fistCaught)} top={TAG_TOP} />
      {ability(text.abilities.slam, BEAT.slam, at(BEAT.slamEnd - 1))}

      <Caption text={text.phase} from={at(BEAT.phaseRing)} to={at(BEAT.shell)} top={PHASE.top} size={PHASE.size} color={COLORS.lantern} />
      <Tag text={text.tags.phases} from={at(BEAT.phaseRing) + f(TITLE.after)} to={at(BEAT.shellEnd - 1)} top={TAG_TOP} />
      {ability(text.abilities.shell, BEAT.shell + 6, at(BEAT.shellEnd - 1))}
      {ability(text.abilities.columns, BEAT.columns, at(BEAT.death))}

      <Caption text={text.note} from={at(BEAT.dead) + f(NOTE.after)} to={ENDCARD_AT + ENDCARD_FADE / 2} top={NOTE.top} size={NOTE.size} entrance="whisper" />
      <Endcard from={ENDCARD_AT} fadeIn={ENDCARD_FADE} lang={lang} />
    </AbsoluteFill>
  );
};
