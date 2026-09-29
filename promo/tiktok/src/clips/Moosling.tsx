import { saturation } from "@remotion/effects/saturation";
import { vignette } from "@remotion/effects/vignette";
import { useMemo } from "react";
import {
  AbsoluteFill,
  CalculateMetadataFunction,
  Easing,
  Img,
  interpolate,
  random,
  staticFile,
  useCurrentFrame,
} from "remotion";
import { COLORS, Lang, PIXEL_FONT, pixelOutline, VIDEO } from "../brand";
import { Callout } from "../Callout";
import { Caption } from "../Caption";
import { Endcard } from "../Endcard";
import { Footage } from "../Footage";
import { buildRemap, Segment } from "../fx/remap";

/**
 * Clip 04: meet the Moosling. Friendly first, then a cozy mystery: the player
 * walks up, the Moosling grows curious (freeze frame with its name card),
 * trusts (time-lapse with documentary detail tags), is tamed (close-up, a few
 * pixel hearts), follows, the light turns to dusk and the Dämmerkodex card
 * hints, concealed (runes and a question mark, only "Fragment: Moosling"
 * readable, in the clip's language), that it is a fragment of Sylvaroth. The camera follows the Moosling
 * through the capture's screen track (events.json "track").
 */
const FOLDER = "footage/moosling";

const TEXT: Record<Lang, Record<string, string>> = {
  en: {
    hook: "Meet the Moosling.",
    name: "MOOSLING",
    kind: "Companion · Nature",
    trust: "Stay calm… it's deciding.",
    chose: "…and it chose you.",
    mystery: "But something very old sleeps inside it.",
  },
  de: {
    hook: "Darf ich vorstellen: der Moosling.",
    name: "MOOSLING",
    kind: "Gefährte · Natur",
    trust: "Bleib ruhig … er entscheidet noch.",
    chose: "… und er hat dich gewählt.",
    mystery: "Doch in ihm schläft etwas sehr Altes.",
  },
};
/** Detail tags from its Dämmerkodex entry, with where they point (px from the Moosling;
 * the horizontal side flips toward the frame's middle so a tag never leaves the frame). */
const TAGS: Record<Lang, string[]> = {
  en: ["Curious", "0.9 m tall", "Lives in groves", "Always nature"],
  de: ["Neugierig", "0,9 m groß", "Lebt in Hainen", "Immer Natur"],
};
const TAG_OFFSETS: [number, number][] = [
  [-230, -190],
  [230, -230],
  [-250, 150],
  [230, 170],
];

/** Timing (frames at 60 fps). */
const FADE_IN = 30;
const HOOK_DELAY = 20;
const FREEZE_FRAMES = 60;
const TRUST_SPEED = 3.2;
const FOLLOW_SPEED = 1.5;
const DUSK_SPEED = 1.3;
const CARD_FRAMES = 170;
const CARD_FADE = 36;
const ENDCARD_FADE = 30;
const ENDCARD_FRAMES = 120;
const TAG_GAP = 4;
const CHOSE_DELAY = 10;
const MYSTERY_DELAY = 30;
/** Zoom around the Moosling: wide, name-card punch-in, reading, tame close-up, dusk push. */
const ZOOM = { wide: 1, name: 1.55, read: 1.3, tame: 1.75, dusk: 1.45 };
const PUNCH_FRAMES = 12;
const EASE_FRAMES = 40;
/** Name card and flash on the freeze frame. */
const FREEZE_FLASH = 0.25;
const FREEZE_SATURATION = 0.8;
const NAME = { top: 330, size: 120, kindSize: 50, slidePx: 60 };
/** Pixel hearts when it is tamed. */
const HEARTS = { count: 3, rise: 160, frames: 70, size: 8, spread: 90 };
/** Vignette: calm by day, closing in for the dusk. */
const VIGNETTE = { day: 0.4, dusk: 0.65, radius: 0.62, duskRadius: 0.5, feather: 0.5 };
/** The Sylvaroth card: native size, scale, push-in toward the silhouette's eyes. */
const CARD = { w: 172, h: 228, scale: 5, push: 0.12, originY: 42, glow: "#7fd67a" };
const CAPTION_TOP = 250;

type Beat = { name: string; frame: number };
export type MooslingProps = { lang: Lang; beats: Beat[]; track: [number, number][]; sourceFrames: number };

const beatOf = (beats: Beat[], name: string) => {
  const beat = beats.find((b) => b.name === name);
  if (!beat) throw new Error(`events.json lacks the beat "${name}"`);
  return beat.frame;
};

const timeline = (beats: Beat[], sourceFrames: number): Segment[] => {
  const b = (n: string) => beatOf(beats, n);
  return [
    { from: 0, to: b("curious"), speed: 1 },
    { hold: b("curious"), frames: FREEZE_FRAMES },
    { from: b("curious"), to: b("trusted"), speed: TRUST_SPEED },
    { from: b("trusted"), to: b("walk"), speed: 1 },
    { from: b("walk"), to: b("dusk"), speed: FOLLOW_SPEED },
    { from: b("dusk"), to: sourceFrames, speed: DUSK_SPEED },
  ];
};

export const mooslingMetadata: CalculateMetadataFunction<MooslingProps> = async ({ props, abortSignal }) => {
  const events = await fetch(staticFile(`${FOLDER}/events.json`), { signal: abortSignal }).then((r) => r.json());
  const remap = buildRemap(timeline(events.events, events.frames));
  return {
    durationInFrames: remap.src.length + CARD_FRAMES - ENDCARD_FADE + ENDCARD_FRAMES,
    fps: events.fps,
    props: { ...props, beats: events.events, track: events.track, sourceFrames: events.frames },
  };
};

const Hearts: React.FC<{ at: [number, number]; from: number }> = ({ at, from }) => {
  const frame = useCurrentFrame();
  const t = frame - from;
  if (t < 0 || t > HEARTS.frames) return null;
  const px = HEARTS.size;
  // A 5x4 pixel heart.
  const shape = ["01010", "11111", "01110", "00100"];
  return (
    <>
      {Array.from({ length: HEARTS.count }, (_, i) => {
        const delay = i * 10;
        const k = Math.max(0, Math.min(1, (t - delay) / (HEARTS.frames - delay)));
        const x = at[0] + (random(`heart-x-${i}`) - 0.5) * HEARTS.spread;
        const y = at[1] - 40 - k * HEARTS.rise;
        return (
          <div
            key={i}
            style={{
              position: "absolute",
              left: Math.round(x / px) * px,
              top: Math.round(y / px) * px,
              opacity: k <= 0 ? 0 : interpolate(k, [0, 0.15, 0.7, 1], [0, 1, 1, 0]),
            }}
          >
            {shape.map((row, r) =>
              row.split("").map((c, col) =>
                c === "1" ? (
                  <div
                    key={`${r}-${col}`}
                    style={{ position: "absolute", left: col * px, top: r * px, width: px, height: px, backgroundColor: "#ff7a9a" }}
                  />
                ) : null,
              ),
            )}
          </div>
        );
      })}
    </>
  );
};

export const Moosling: React.FC<MooslingProps> = ({ lang, beats, track, sourceFrames }) => {
  const frame = useCurrentFrame();
  const text = TEXT[lang];
  const remap = useMemo(() => buildRemap(timeline(beats, sourceFrames)), [beats, sourceFrames]);
  const at = (name: string) => remap.outOf(beatOf(beats, name));
  const end = remap.src.length;
  const source = remap.src[Math.min(frame, end - 1)];
  const subject = track[Math.min(source, track.length - 1)];
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
  const ease = Easing.bezier(0.45, 0, 0.55, 1);

  const curious = at("curious");
  const trustEnd = curious + FREEZE_FRAMES + Math.round((beatOf(beats, "trusted") - beatOf(beats, "curious")) / TRUST_SPEED);
  const zoom = interpolate(
    frame,
    [
      curious,
      curious + PUNCH_FRAMES,
      curious + FREEZE_FRAMES,
      curious + FREEZE_FRAMES + EASE_FRAMES,
      at("tame"),
      at("tame") + EASE_FRAMES / 2,
      at("walk"),
      at("walk") + EASE_FRAMES,
      at("dusk"),
      end,
    ],
    [ZOOM.wide, ZOOM.name, ZOOM.name, ZOOM.read, ZOOM.read, ZOOM.tame, ZOOM.tame, ZOOM.wide, ZOOM.wide, ZOOM.dusk],
    { ...clamp, easing: ease },
  );
  const frozen = frame >= curious && frame < curious + FREEZE_FRAMES;
  const dusk = interpolate(frame, [at("dusk"), end], [0, 1], clamp);
  const tagSpan = Math.floor((trustEnd - curious - FREEZE_FRAMES) / TAGS[lang].length);
  const cardFrom = end - CARD_FADE;
  const cardT = frame - cardFrom;

  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.ink }}>
      <AbsoluteFill style={{ scale: zoom, transformOrigin: `${subject[0]}px ${subject[1]}px` }}>
        <Footage
          folder={FOLDER}
          frame={source}
          effects={[
            saturation({ amount: frozen ? FREEZE_SATURATION : 1 }),
            vignette({
              amount: interpolate(dusk, [0, 1], [VIGNETTE.day, VIGNETTE.dusk]),
              radius: interpolate(dusk, [0, 1], [VIGNETTE.radius, VIGNETTE.duskRadius]),
              feather: VIGNETTE.feather,
            }),
          ]}
        />
      </AbsoluteFill>
      <AbsoluteFill
        style={{
          backgroundColor: "#ffffff",
          opacity: interpolate(frame, [curious, curious + 2, curious + 10], [0, FREEZE_FLASH, 0], clamp),
        }}
      />
      <AbsoluteFill
        style={{ backgroundColor: COLORS.ink, opacity: interpolate(frame, [0, FADE_IN], [1, 0], clamp) }}
      />

      <Caption text={text.hook} from={HOOK_DELAY} to={curious} top={CAPTION_TOP} entrance="pop" />
      {frozen ? (
        <div
          style={{
            position: "absolute",
            top: NAME.top,
            left: 0,
            right: 0,
            textAlign: "center",
            fontFamily: PIXEL_FONT,
            color: COLORS.cream,
            textShadow: pixelOutline(5),
            opacity: interpolate(frame, [curious + 4, curious + 12, curious + FREEZE_FRAMES - 8, curious + FREEZE_FRAMES], [0, 1, 1, 0], clamp),
            translate: interpolate(frame, [curious + 4, curious + 16], [`-${NAME.slidePx}px 0px`, "0px 0px"], {
              ...clamp,
              easing: Easing.bezier(0.16, 1, 0.3, 1),
            }),
          }}
        >
          <div style={{ fontSize: NAME.size, letterSpacing: 8 }}>{text.name}</div>
          <div style={{ fontSize: NAME.kindSize, color: COLORS.moss }}>{text.kind}</div>
        </div>
      ) : null}
      <Caption text={text.trust} from={curious + FREEZE_FRAMES} to={trustEnd} top={CAPTION_TOP} size={64} entrance="whisper" />
      {TAGS[lang].map((tag, i) => (
        <Callout
          key={tag}
          text={tag}
          at={subject}
          offset={[Math.abs(TAG_OFFSETS[i][0]) * (subject[0] < VIDEO.width / 2 ? 1 : -1), TAG_OFFSETS[i][1]]}
          from={curious + FREEZE_FRAMES + i * tagSpan}
          to={curious + FREEZE_FRAMES + (i + 1) * tagSpan - TAG_GAP}
        />
      ))}
      <Hearts at={subject} from={at("tame")} />
      <Caption text={text.chose} from={at("tame") + CHOSE_DELAY} to={at("walk")} top={CAPTION_TOP} entrance="pop" />
      <Caption
        text={text.mystery}
        from={at("dusk") + MYSTERY_DELAY}
        to={cardFrom + CARD_FRAMES - ENDCARD_FADE}
        top={CAPTION_TOP}
        size={62}
        entrance="whisper"
      />

      {cardT >= 0 ? (
        <AbsoluteFill
          style={{
            backgroundColor: COLORS.ink,
            alignItems: "center",
            justifyContent: "center",
            opacity: interpolate(cardT, [0, CARD_FADE], [0, 1], clamp),
          }}
        >
          <Img
            src={staticFile(`${FOLDER}/sylvaroth_card_${lang}.png`)}
            style={{
              width: CARD.w * CARD.scale,
              height: CARD.h * CARD.scale,
              imageRendering: "pixelated",
              transformOrigin: `50% ${CARD.originY}%`,
              scale: interpolate(cardT, [0, CARD_FRAMES], [1, 1 + CARD.push], clamp),
              filter: `drop-shadow(0 0 ${interpolate(cardT, [CARD_FADE, CARD_FRAMES], [0, 30], clamp)}px ${CARD.glow}55)`,
            }}
          />
        </AbsoluteFill>
      ) : null}
      <Endcard from={cardFrom + CARD_FRAMES - ENDCARD_FADE} fadeIn={ENDCARD_FADE} lang={lang} />
    </AbsoluteFill>
  );
};
