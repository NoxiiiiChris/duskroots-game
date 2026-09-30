import { saturation } from "@remotion/effects/saturation";
import { vignette } from "@remotion/effects/vignette";
import { AbsoluteFill, CalculateMetadataFunction, interpolate, staticFile, useCurrentFrame } from "remotion";
import { COLORS, Lang, VIDEO } from "../brand";
import { Caption } from "../Caption";
import { Endcard } from "../Endcard";
import { Footage } from "../Footage";

/**
 * Clip 03: cozy night by a waterfall. Quiet on purpose (user 2026-09-29): a
 * slow fade in, a barely noticeable push-in, a vignette, one whispered line,
 * the end card. Sound is added outside (ElevenLabs prompts in the clip folder).
 */
const FOLDER = "footage/waterfall";

const TEXT: Record<Lang, string> = {
  en: "Some nights, the world just breathes.",
  de: "Manche Nächte atmet die Welt einfach.",
};

const FADE_IN = 72;
const ENDCARD_FADE = 36;
const ENDCARD_FRAMES = 120;
/** Push-in over the whole clip (scale gain), centred on the frame. */
const PUSH = 0.05;
const GRADE = { saturation: 1.05 };
const VIGNETTE = { amount: 0.55, radius: 0.58, feather: 0.5 };
/** The whispered line: when (s) and where. */
const CAPTION = { from: 1.6, to: 7.0, top: 380, size: 60 };

export type WaterfallProps = { lang: Lang; sourceFrames: number };

export const waterfallMetadata: CalculateMetadataFunction<WaterfallProps> = async ({ props, abortSignal }) => {
  const events = await fetch(staticFile(`${FOLDER}/events.json`), { signal: abortSignal }).then((r) => r.json());
  return {
    durationInFrames: events.frames - ENDCARD_FADE + ENDCARD_FRAMES,
    fps: events.fps,
    props: { ...props, sourceFrames: events.frames },
  };
};

export const Waterfall: React.FC<WaterfallProps> = ({ lang, sourceFrames }) => {
  const frame = useCurrentFrame();
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
  const fps = VIDEO.fps;
  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.ink }}>
      <AbsoluteFill style={{ scale: interpolate(frame, [0, sourceFrames], [1, 1 + PUSH], clamp) }}>
        <Footage
          folder={FOLDER}
          frame={Math.min(frame, sourceFrames - 1)}
          effects={[
            saturation({ amount: GRADE.saturation }),
            vignette({ amount: VIGNETTE.amount, radius: VIGNETTE.radius, feather: VIGNETTE.feather }),
          ]}
        />
      </AbsoluteFill>
      <AbsoluteFill
        style={{ backgroundColor: COLORS.ink, opacity: interpolate(frame, [0, FADE_IN], [1, 0], clamp) }}
      />
      <Caption
        text={TEXT[lang]}
        from={Math.round(CAPTION.from * fps)}
        to={Math.round(CAPTION.to * fps)}
        top={CAPTION.top}
        size={CAPTION.size}
        entrance="whisper"
      />
      <Endcard from={sourceFrames - ENDCARD_FADE} fadeIn={ENDCARD_FADE} lang={lang} />
    </AbsoluteFill>
  );
};
