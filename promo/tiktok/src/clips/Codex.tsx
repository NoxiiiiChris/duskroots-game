import { AbsoluteFill, Easing, Img, interpolate, random, staticFile, useCurrentFrame } from "remotion";
import { COLORS, Lang, VIDEO } from "../brand";
import { Caption } from "../Caption";
import { Endcard } from "../Endcard";

/**
 * Clip 02: the Dämmerkodex (bestiary book), quiet and mystic. The book's
 * frames are the review build's composited pages (exported from
 * build/codex/review.html), played at their authored stepped timing; the
 * glow masks light the crystal and runes. Scene order picked by the user
 * 2026-09-29: open, beings (incl. the fragment mobs), an undiscovered being,
 * the circle of forces, Sylvaroth, a riffle through the hidden Ancients, close.
 */
const FOLDER = "footage/codex";
const FPS = VIDEO.fps;

/** Stepped frame timing per clip (ms), from tools/blender_pixel/ui/dusk_codex/codex.json. */
const CLIP_MS: Record<string, number[]> = {
  static_closed: [100],
  open: [200, 100, 100, 100, 100, 100, 200],
  close: [100, 100, 100, 100, 100, 100, 300],
  idle: [300, 300, 300, 300, 300, 300],
  turn_fwd: [100, 100, 100, 100, 100, 100, 100],
  flip_fwd: [100, 100, 100, 100, 100, 100, 100, 100],
};
/** The element page cycles its animation every CONTENT_MS (review.html CONTENT_TICK). */
const CONTENT_MS = 200;
const CONTENT_TICKS = 8;
const ANIMATED_SPREAD = 8;

type Step = { clip: string; spread: number; holdMs?: number; beat?: string };
type Shot = { file: string; glow: string; beat?: string };

/** Idle holds (ms): a short look at each card, longer on the mystic pages. */
const LOOK = 850;
const STEPS: Step[] = [
  { clip: "static_closed", spread: 0, holdMs: 1900, beat: "hook" },
  { clip: "open", spread: 0, beat: "open" },
  { clip: "idle", spread: 0, holdMs: 900 },
  ...[0, 1, 2, 3, 4, 5, 6, 7].flatMap((s): Step[] => [
    { clip: "turn_fwd", spread: s, beat: s === 0 ? "beings" : undefined },
    {
      clip: "idle",
      spread: s + 1,
      holdMs: s + 1 === 5 ? 1500 : s + 1 === ANIMATED_SPREAD ? 1700 : LOOK,
      beat: s + 1 === 5 ? "unknown" : s + 1 === ANIMATED_SPREAD ? "forces" : undefined,
    },
  ]),
  { clip: "turn_fwd", spread: 8 },
  { clip: "idle", spread: 9, holdMs: 2000, beat: "ancient" },
  { clip: "turn_fwd", spread: 9 },
  { clip: "idle", spread: 10, holdMs: 700 },
  { clip: "flip_fwd", spread: 10, beat: "hidden" },
  { clip: "idle", spread: 14, holdMs: 1300 },
  { clip: "close", spread: 14, beat: "close" },
  { clip: "static_closed", spread: 0, holdMs: 900 },
];

const name = (clip: string, spread: number, frame: number, tick: number) =>
  `${FOLDER}/${clip}_s${String(spread).padStart(2, "0")}_f${frame}_t${tick}.png`;

/** One entry per output frame. */
const SHOTS: Shot[] = STEPS.flatMap((step) => {
  const shots: Shot[] = [];
  const ms = CLIP_MS[step.clip];
  const total = step.holdMs ?? ms.reduce((a, b) => a + b, 0);
  const count = Math.round((total / 1000) * FPS);
  for (let k = 0; k < count; k++) {
    const t = (k / FPS) * 1000;
    let frame = 0;
    for (let acc = 0, i = 0; ; i = (i + 1) % ms.length) {
      acc += ms[i];
      if (t < acc || (step.holdMs === undefined && i === ms.length - 1)) {
        frame = i;
        break;
      }
    }
    const tick = step.spread === ANIMATED_SPREAD && step.clip === "idle" ? Math.floor(t / CONTENT_MS) % CONTENT_TICKS : 0;
    shots.push({
      file: name(step.clip, step.spread, frame, tick),
      glow: `${FOLDER}/glow/${step.clip}_${frame}.png`,
      beat: k === 0 ? step.beat : undefined,
    });
  }
  return shots;
});

const beatAt = (beat: string) => SHOTS.findIndex((s) => s.beat === beat);

const TEXT: Record<Lang, Record<string, string>> = {
  en: {
    hook: "Every creature leaves a trace.",
    beings: "The Dusk Codex remembers them all…",
    unknown: "…even those you've only heard.",
    forces: "Every force has its counterpart.",
    ancient: "And something very old is waiting.",
  },
  de: {
    hook: "Jedes Wesen hinterlässt eine Spur.",
    beings: "Der Dämmerkodex erinnert sich an alle…",
    unknown: "…auch an die, die du nur gehört hast.",
    forces: "Jede Kraft hat ihr Gegenstück.",
    ancient: "Und etwas sehr Altes wartet.",
  },
};

/** The book is 432x360 native px: 2x closed, a closer 2.5x while reading. */
const BOOK = { w: 432, h: 360 };
const SCALE_CLOSED = 2;
const SCALE_OPEN = 2.5;
const BOOK_CENTER_Y = 1010;
const FADE_IN = 36;
const ENDCARD_FADE = 30;
const ENDCARD_FRAMES = 120;
const CAPTION_TOP = 430;
const CAPTION_SIZE = 60;
/** Captions start a little after their beat; the hook waits for the fade-in. */
const CAPTION_DELAY = 10;
const HOOK_DELAY = 20;
const HOOK_LINGER = 10;
/** Scale eases in after the book has opened, back out while it closes. */
const OPEN_SETTLE = 40;
const ZOOM_FRAMES = 60;
const CLOSE_ZOOM_FRAMES = 50;
const BREATH = { scale: 0.006, scalePeriod: 70, floatPx: 5, floatPeriod: 55 };
/** Glow of the crystal and runes: pulse between these opacities, soft blur. */
const GLOW = { min: 0.35, range: 0.35, blurPx: 5, period: 38 };
/** Halo behind the book and the closing vignette. */
const HALO = { rgb: "64,58,120", base: 0.55, pulse: 0.15, reach: 55 };
const VIGNETTE = { inner: 45, alpha: 0.85 };
/** Dust motes: count, rise speed range (px/frame), sway, pixel grid, sizes, colours. */
const MOTES = { count: 34, speedMin: 0.25, speedRange: 0.45, wrap: 2100, sway: 18, swayPeriod: 90, grid: 3, lift: 90 };
const MOTE_SIZES = { small: 6, large: 9, largeShare: 0.3 };
const MOTE_ALPHA = { base: 0.12, range: 0.35, periodMin: 40 };

export const CODEX_FRAMES = SHOTS.length + ENDCARD_FRAMES;

/** Slow dust motes drifting up through the dark. */
const Motes: React.FC = () => {
  const frame = useCurrentFrame();
  return (
    <AbsoluteFill>
      {Array.from({ length: MOTES.count }, (_, i) => {
        const speed = MOTES.speedMin + random(`speed-${i}`) * MOTES.speedRange;
        const y = (random(`y-${i}`) * MOTES.wrap - frame * speed) % MOTES.wrap;
        const x = random(`x-${i}`) * VIDEO.width + Math.sin(frame / MOTES.swayPeriod + i) * MOTES.sway;
        const size = random(`s-${i}`) < MOTE_SIZES.largeShare ? MOTE_SIZES.large : MOTE_SIZES.small;
        const snap = (v: number) => Math.round(v / MOTES.grid) * MOTES.grid;
        return (
          <div
            key={i}
            style={{
              position: "absolute",
              left: snap(x),
              top: snap(y < 0 ? y + MOTES.wrap : y) - MOTES.lift,
              width: size,
              height: size,
              backgroundColor: random(`c-${i}`) < 0.6 ? COLORS.rift : COLORS.lantern,
              opacity:
                MOTE_ALPHA.base + MOTE_ALPHA.range * (0.5 + 0.5 * Math.sin(frame / (MOTE_ALPHA.periodMin + i) + i * 1.7)),
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};

export const Codex: React.FC<{ lang: Lang }> = ({ lang }) => {
  const frame = useCurrentFrame();
  const text = TEXT[lang];
  const end = SHOTS.length;
  const shot = SHOTS[Math.min(frame, end - 1)];
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
  const opened = beatAt("open") + OPEN_SETTLE;
  const closing = beatAt("close");
  const scale =
    interpolate(
      frame,
      [opened, opened + ZOOM_FRAMES, closing, closing + CLOSE_ZOOM_FRAMES],
      [SCALE_CLOSED, SCALE_OPEN, SCALE_OPEN, SCALE_CLOSED],
      { ...clamp, easing: Easing.bezier(0.45, 0, 0.55, 1) },
    ) *
    (1 + BREATH.scale * Math.sin(frame / BREATH.scalePeriod));
  const w = BOOK.w * scale;
  const h = BOOK.h * scale;
  const pulse = 0.5 + 0.5 * Math.sin(frame / GLOW.period);
  const bookStyle: React.CSSProperties = {
    position: "absolute",
    left: VIDEO.width / 2 - w / 2,
    top: BOOK_CENTER_Y - h / 2 + Math.sin(frame / BREATH.floatPeriod) * BREATH.floatPx,
    width: w,
    height: h,
  };
  const lines: [string, string, string][] = [
    ["hook", "hook", "open"],
    ["beings", "beings", "unknown"],
    ["unknown", "unknown", "forces"],
    ["forces", "forces", "ancient"],
    ["ancient", "ancient", "hidden"],
  ];

  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.ink }}>
      <AbsoluteFill
        style={{
          background: `radial-gradient(circle at 50% ${(BOOK_CENTER_Y / VIDEO.height) * 100}%, rgba(${HALO.rgb},${HALO.base + HALO.pulse * pulse}) 0%, rgba(26,18,32,0) ${HALO.reach}%)`,
        }}
      />
      <Motes />
      <Img src={staticFile(shot.file)} style={{ ...bookStyle, imageRendering: "pixelated" }} />
      <Img
        src={staticFile(shot.glow)}
        style={{
          ...bookStyle,
          filter: `blur(${GLOW.blurPx}px)`,
          mixBlendMode: "screen",
          opacity: GLOW.min + GLOW.range * pulse,
        }}
      />
      <AbsoluteFill
        style={{
          background: `radial-gradient(ellipse at 50% 52%, rgba(0,0,0,0) ${VIGNETTE.inner}%, rgba(8,5,14,${VIGNETTE.alpha}) 100%)`,
        }}
      />
      {lines.map(([key, from, to]) => (
        <Caption
          key={key}
          text={text[key]}
          from={beatAt(from) + (key === "hook" ? HOOK_DELAY : CAPTION_DELAY)}
          to={beatAt(to) + (key === "hook" ? HOOK_LINGER : 0)}
          top={CAPTION_TOP}
          size={CAPTION_SIZE}
          entrance="whisper"
        />
      ))}
      <AbsoluteFill
        style={{ backgroundColor: COLORS.ink, opacity: interpolate(frame, [0, FADE_IN], [1, 0], clamp) }}
      />
      <Endcard from={end - ENDCARD_FADE} fadeIn={ENDCARD_FADE} lang={lang} />
    </AbsoluteFill>
  );
};
