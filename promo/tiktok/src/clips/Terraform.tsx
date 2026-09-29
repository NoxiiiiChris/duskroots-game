import { chromaticAberration } from "@remotion/effects/chromatic-aberration";
import { saturation } from "@remotion/effects/saturation";
import { scanlines } from "@remotion/effects/scanlines";
import { vignette } from "@remotion/effects/vignette";
import { zoomBlur } from "@remotion/effects/zoom-blur";
import { useMemo } from "react";
import { AbsoluteFill, CalculateMetadataFunction, interpolate, staticFile, useCurrentFrame } from "remotion";
import { Badge } from "../Badge";
import { COLORS, Lang, OUTRO, PIXEL_FONT, pixelOutline } from "../brand";
import { Caption } from "../Caption";
import { Endcard } from "../Endcard";
import { Footage } from "../Footage";
import { Flash } from "../fx/Flash";
import { Impact, impactLevel, shake } from "../fx/impact";
import { Iris } from "../fx/Iris";
import { LightLeak } from "../fx/LightLeak";
import { buildRemap, Segment } from "../fx/remap";

/**
 * Clip 01: the terraform clip with tension. Cold open on black with a typed
 * hook, an iris into the scene, speed ramps while drawing, punch/shake/flash
 * on every hit, slow motion while the pond floods, a rewind look for the
 * undo and a logo end card. Beats come from the capture's events.json.
 */
const FOLDER = "footage/terraform";

const TEXT: Record<Lang, Record<string, string>> = {
  en: {
    hook: "One tool. The whole world.",
    draw: "Draw a shape…",
    raise: "…raise it.",
    stairs: "Add stairs.",
    dig: "Dig to the lake…",
    flood: "…let it flood.",
    undo: "Changed your mind?",
  },
  de: {
    hook: "Ein Werkzeug. Die ganze Welt.",
    draw: "Zeichne eine Form…",
    raise: "…heb sie an.",
    stairs: "Bau Treppen.",
    dig: "Grab bis zum See…",
    flood: "…lass es fluten.",
    undo: "Doch anders?",
  },
};
/** The rewind tag (the pixel font has no arrow glyphs). */
const REWIND_TAG = "<< UNDO";

/** Output timing (frames at 60 fps). */
const HOOK_FRAMES = 66;
const IRIS_FRAMES = 36;
const IRIS_LEAD = 6;
const HOOK_TYPE_START = 4;
const HOOK_LINGER = 8;
const ENDCARD_FADE = 18;
const ENDCARD_FRAMES = 108;
const CAPTION_DELAY = 10;
const STAIRS_CAPTION_DELAY = 6;
/** Speeds: faster while drawing, slow motion while the water comes in. */
const DRAW_SPEED = 1.35;
const QUICK_SPEED = 1.6;
const FLOOD_SLOWMO = 0.5;
const FLOOD_SLOWMO_SOURCE = 56;
/** Slow push-in toward the flood, then the camera relaxes. */
const PUSH_MAX = 0.07;
const PUSH_REST = 0.02;
const PUSH_RELAX_FRAMES = 40;
const PUNCH_SCALE = 0.07;
const SHAKE_PX = 14;
const BLUR_PX = 24;
const SPLIT_PX = 10;
const REWIND_SPLIT = 0.6;
/** Effects below this impact level are skipped. */
const EFFECT_FLOOR = 0.1;
/** Grade: a little extra colour, washed out and scanlined while rewinding. */
const SATURATION = 1.08;
const REWIND_SATURATION = 0.35;
const SCANLINES = { amount: 0.35, spacing: 6, thickness: 2, speed: 3 };
/** Vignette: base, and how much it closes in while the pond is drawn. */
const VIGNETTE_AMOUNT = 0.45;
const VIGNETTE_TENSION = 0.3;
const VIGNETTE_RADIUS = 0.62;
const VIGNETTE_TIGHTEN = 0.12;
const VIGNETTE_FEATHER = 0.45;
/** Flashes on hits: white on every hit, water-coloured when the pond floods. */
const HIT_FLASH = 0.22;
const WATER_FLASH_OFFSET = 2;
const WATER_FLASH: Omit<Impact, "at"> = { strength: 0.35, decay: 18 };
const LEAK = { frames: 70, hue: 150, seed: 3, opacity: 0.35 };
/** Hits: beat name, frames after the beat, strength and decay (frames). */
const HITS: [string, number, number, number][] = [
  ["plateau_hit", 1, 1, 16],
  ["stairs_hit", 1, 0.45, 10],
  ["pond_hit", 2, 1.2, 26],
  ["undo_1", 1, 0.5, 8],
  ["undo_2", 1, 0.5, 8],
  ["undo_3", 1, 0.7, 10],
];

const CAPTION_TOP = 470;
const HOOK_TOP = 860;
const HIT_CAPTION_SIZE = 110;
const HOOK_SIZE = 92;
const REWIND_BLINK_FRAMES = 8;
const REWIND_TAG_POS = { top: 250, right: 200, size: 52 };
const IRIS_CENTER: [number, number] = [45, 58];

type Beat = { name: string; frame: number };
export type TerraformProps = { lang: Lang; beats: Beat[]; sourceFrames: number };

const beatOf = (beats: Beat[], name: string) => {
  const beat = beats.find((b) => b.name === name);
  if (!beat) throw new Error(`events.json lacks the beat "${name}"`);
  return beat.frame;
};

const timeline = (beats: Beat[], sourceFrames: number): Segment[] => {
  const b = (n: string) => beatOf(beats, n);
  const floodEnd = b("pond_hit") + FLOOD_SLOWMO_SOURCE;
  return [
    { hold: 0, frames: HOOK_FRAMES },
    { from: 0, to: b("plateau_draw"), speed: 1 },
    { from: b("plateau_draw"), to: b("plateau_hit"), speed: DRAW_SPEED },
    { from: b("plateau_hit"), to: b("stairs"), speed: 1 },
    { from: b("stairs"), to: b("pond_draw"), speed: QUICK_SPEED },
    { from: b("pond_draw"), to: b("pond_hit"), speed: DRAW_SPEED },
    { from: b("pond_hit"), to: floodEnd, speed: FLOOD_SLOWMO },
    { from: floodEnd, to: b("undo"), speed: QUICK_SPEED },
    { from: b("undo"), to: sourceFrames, speed: 1 },
  ];
};

export const terraformMetadata: CalculateMetadataFunction<TerraformProps> = async ({ props, abortSignal }) => {
  const events = await fetch(staticFile(`${FOLDER}/events.json`), { signal: abortSignal }).then((r) => r.json());
  const remap = buildRemap(timeline(events.events, events.frames));
  return {
    durationInFrames: remap.src.length + ENDCARD_FRAMES,
    fps: events.fps,
    props: { ...props, beats: events.events, sourceFrames: events.frames },
  };
};

export const Terraform: React.FC<TerraformProps> = ({ lang, beats, sourceFrames }) => {
  const frame = useCurrentFrame();
  const text = TEXT[lang];
  const remap = useMemo(() => buildRemap(timeline(beats, sourceFrames)), [beats, sourceFrames]);
  const at = (name: string) => remap.outOf(beatOf(beats, name));
  const end = remap.src.length;
  const source = remap.src[Math.min(frame, end - 1)];
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

  const hits: Impact[] = HITS.map(([name, offset, strength, decay]) => ({ at: at(name) + offset, strength, decay }));
  const level = impactLevel(frame, hits);
  const jolt = shake(frame, level, SHAKE_PX);
  const rewinding = frame >= at("undo") && frame < end;
  const push = interpolate(
    frame,
    [HOOK_FRAMES, at("pond_hit"), at("pond_hit") + PUSH_RELAX_FRAMES],
    [0, PUSH_MAX, PUSH_REST],
    clamp,
  );
  const tension = interpolate(frame, [at("pond"), at("pond_hit")], [0, 1], clamp);
  const waterFlash = impactLevel(frame, [{ at: at("pond_hit") + WATER_FLASH_OFFSET, ...WATER_FLASH }]);

  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.ink }}>
      <AbsoluteFill
        style={{
          scale: 1 + push + level * PUNCH_SCALE,
          translate: `${jolt.x}px ${jolt.y}px`,
          transformOrigin: `${IRIS_CENTER[0]}% ${IRIS_CENTER[1]}%`,
        }}
      >
        <Footage
          folder={FOLDER}
          frame={source}
          effects={[
            zoomBlur({
              amount: level * level * BLUR_PX,
              center: [IRIS_CENTER[0] / 100, IRIS_CENTER[1] / 100],
              disabled: level < EFFECT_FLOOR,
            }),
            chromaticAberration({
              amount: rewinding ? SPLIT_PX * REWIND_SPLIT : level * SPLIT_PX,
              disabled: !rewinding && level < EFFECT_FLOOR,
            }),
            saturation({ amount: rewinding ? REWIND_SATURATION : SATURATION }),
            scanlines({
              amount: SCANLINES.amount,
              spacing: SCANLINES.spacing,
              thickness: SCANLINES.thickness,
              offset: frame * SCANLINES.speed,
              disabled: !rewinding,
            }),
            vignette({
              amount: VIGNETTE_AMOUNT + tension * VIGNETTE_TENSION,
              radius: VIGNETTE_RADIUS - tension * VIGNETTE_TIGHTEN,
              feather: VIGNETTE_FEATHER,
            }),
          ]}
        />
      </AbsoluteFill>
      <Flash level={level * HIT_FLASH} color="#ffffff" />
      <Flash level={waterFlash} color={COLORS.water} />
      <LightLeak
        from={at("pond_hit")}
        to={at("pond_hit") + LEAK.frames}
        hueShift={LEAK.hue}
        seed={LEAK.seed}
        opacity={LEAK.opacity}
      />
      <Iris from={HOOK_FRAMES - IRIS_LEAD} to={HOOK_FRAMES + IRIS_FRAMES} center={IRIS_CENTER} />

      <Caption
        text={text.hook}
        from={HOOK_TYPE_START}
        to={HOOK_FRAMES + HOOK_LINGER}
        top={HOOK_TOP}
        size={HOOK_SIZE}
        entrance="type"
      />
      <Caption text={text.draw} from={at("plateau") + CAPTION_DELAY} to={at("plateau_hit")} top={CAPTION_TOP} />
      <Caption
        text={text.raise}
        from={at("plateau_hit") + 1}
        to={at("stairs")}
        top={CAPTION_TOP}
        size={HIT_CAPTION_SIZE}
        entrance="slam"
      />
      <Caption text={text.stairs} from={at("stairs") + STAIRS_CAPTION_DELAY} to={at("pond")} top={CAPTION_TOP} />
      <Caption text={text.dig} from={at("pond") + CAPTION_DELAY} to={at("pond_hit")} top={CAPTION_TOP} />
      <Caption
        text={text.flood}
        from={at("pond_hit") + WATER_FLASH_OFFSET}
        to={at("undo")}
        top={CAPTION_TOP}
        size={HIT_CAPTION_SIZE}
        entrance="slam"
        color={COLORS.foam}
      />
      <Caption text={text.undo} from={at("undo")} to={end} top={CAPTION_TOP} entrance="type" />
      {rewinding && Math.floor(frame / REWIND_BLINK_FRAMES) % 2 === 0 ? (
        <div
          style={{
            position: "absolute",
            top: REWIND_TAG_POS.top,
            right: REWIND_TAG_POS.right,
            fontFamily: PIXEL_FONT,
            fontSize: REWIND_TAG_POS.size,
            color: COLORS.alarm,
            textShadow: pixelOutline(3),
          }}
        >
          {REWIND_TAG}
        </div>
      ) : null}
      {frame >= HOOK_FRAMES + IRIS_FRAMES && frame < end ? <Badge tag={OUTRO[lang].tag} /> : null}
      <Endcard from={end - ENDCARD_FADE} fadeIn={ENDCARD_FADE} lang={lang} />
    </AbsoluteFill>
  );
};
