import { chromaticAberration } from "@remotion/effects/chromatic-aberration";
import { AbsoluteFill, CalculateMetadataFunction, Easing, interpolate, Sequence, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { COLORS, Lang, VIDEO } from "../../brand";
import { Caption, TitleWord } from "../../Caption";
import { Endcard } from "../../Endcard";
import { Footage } from "../../Footage";
import { Bloom, Flash, Haze, Impact, impactEnergy, impactShake, Letterbox, LightRays, Particles } from "../../fx/Atmosphere";
import { blendGrade, Grade, gradeEffects } from "../../fx/grade";
import { RuneCircle } from "../../fx/Runes";
import { Timing } from "../../narration";
import { Mix } from "./mix";
import { Tag } from "./overlays";
import { Camera, Cut, Laid, layout, seenAt, splitAt, Take, TEXT, VIEWS } from "./plan";

/**
 * Clip 06 "Sylvaroth": the performance cut between its cameras, graded from dusk into night,
 * dressed with light, particles and impact effects, with the name card, the detail tags, his
 * abilities' names, the rune tease and the end card.
 */
export type SylvarothProps = { lang: Lang; timing: Timing | null; take: Take | null };

const footage = (camera: Camera) => `footage/sylvaroth_${camera}`;
/** The camera whose events.json times the edit (every pass records the same performance). */
const TIMED_BY: Camera = "hero";
const CAMERAS: Camera[] = ["vista", "hero", "chest"];

export const sylvarothMetadata: CalculateMetadataFunction<SylvarothProps> = async ({ props, abortSignal }) => {
  const get = (path: string) => fetch(staticFile(path), { signal: abortSignal }).then((r) => r.json());
  const timing: Timing = await get("narration/sylvaroth/timing.json");
  const events: { frames: number; events: Take["events"] } = await get(`${footage(TIMED_BY)}/events.json`);
  const marks: Record<string, number> = {};
  for (const event of events.events) if (!event.name.includes(":") && !(event.name in marks)) marks[event.name] = event.frame;
  // The passes differ by a frame here and there: no cut may reach past the shortest.
  const lengths: number[] = await Promise.all(CAMERAS.map((camera) => get(`${footage(camera)}/events.json`).then((e) => e.frames)));
  const take: Take = { frames: Math.min(...lengths), marks, events: events.events };
  return { durationInFrames: Math.round(layout(timing, props.lang, take).total * VIDEO.fps), fps: VIDEO.fps, props: { ...props, timing, take } };
};

/** The capture's light falls from dusk to night over this many source frames (promo_sylvaroth.gd LIGHT_FRAMES). */
const LIGHT_FRAMES = 2000;
/** Dusk: a warm wash, soft bloom. Night: deep blue-green, his crystal and cracks bloom. */
const DUSK: Grade = { exposure: 0, contrast: 1.08, saturation: 1.0, tint: ["#ff8f5a", 0.16], bloom: { threshold: 0.74, intensity: 0.8, radius: 24, color: "#c8ffb0" }, vignette: 0.5 };
const NIGHT: Grade = { exposure: 0.05, contrast: 1.16, saturation: 1.0, tint: ["#10286a", 0.18], bloom: { threshold: 0.5, intensity: 1.35, radius: 22, color: "#9dffb8" }, vignette: 0.55 };

/** Per blow: the first swing of the shake (px) and how long it rings (s). Footfalls shake a little. */
const BLOWS: Record<string, { amplitude: number; seconds: number }> = {
  emerge: { amplitude: 14, seconds: 0.7 },
  roar: { amplitude: 12, seconds: 1.3 },
  swipe_combo: { amplitude: 7, seconds: 0.3 },
  root_spikes: { amplitude: 12, seconds: 0.45 },
  thorn_volley: { amplitude: 5, seconds: 0.3 },
  attack_primordial: { amplitude: 30, seconds: 0.9 },
  submerge: { amplitude: 9, seconds: 0.6 },
};
const FOOTFALL = { amplitude: 5, seconds: 0.25 };
/** Impact energy (px) that counts as a hard hit: the picture punches in and the colours split. */
const HARD_HIT = 12;
const PUNCH = 0.0022;
const SPLIT_PX = 0.5;
const SPLIT_MAX = 14;
/** Flashes: the awakening glow, the slam. */
const FLASH_FRAMES = 26;
/** Letterbox (px), captions (px from the top), fades (s). */
const BARS = 110;
const ABILITY_TOP = 330;
const NAME_TOP = 1180;
const TITLE_TOP = 1350;
const TAG_TOP = 1150;
const TAG_STEP = 92;
const FADE_IN = 1.4;
const CROSSFADE = 0.7;
const NAME_HOLD = 1.2;

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

/** The cut on screen at second `t` (the last one that has begun). */
const cutAt = (cuts: Cut[], t: number): Cut => cuts.reduce((on, cut) => (cut.at <= t ? cut : on), cuts[0]);

export const Sylvaroth: React.FC<SylvarothProps> = ({ lang, timing, take }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  if (!timing || !take) return null;
  const laid: Laid = layout(timing, lang, take);
  const { cuts, lines, sections } = laid;
  const f = (s: number) => Math.round(s * fps);
  const t = frame / fps;
  const text = TEXT[lang];

  // The performance: the cut on screen, its source frame, its view.
  const cut = cutAt(cuts, t);
  const source = Math.min(take.frames - 1, cut.src + Math.max(0, frame - f(cut.at)));
  const view = VIEWS[cut.view];
  const [pushFrom, pushTo] = cut.push ?? [1, 1];
  const along = interpolate(frame - f(cut.at), [0, f(cut.seconds)], [0, 1], { ...clamp, easing: Easing.inOut(Easing.quad) });
  const night = Math.min(1, source / LIGHT_FRAMES);

  // What shakes the picture: his blows and his steps, where the edit shows them.
  const impacts: Impact[] = [];
  for (const event of take.events) {
    const at = seenAt(cuts, event.frame);
    if (at === null) continue;
    const blow = event.name.startsWith("blow:") ? BLOWS[event.name.slice(5)] : event.name === "cue:footfall" ? FOOTFALL : null;
    if (blow) impacts.push({ at: f(at), amplitude: blow.amplitude, length: f(blow.seconds) });
  }
  const energy = impactEnergy(frame, impacts);
  const hard = Math.max(0, energy - HARD_HIT);
  const at = (name: string) => f(seenAt(cuts, take.events.find((e) => e.name === name)?.frame ?? -1) ?? -1e6);
  const flare = at("cue:sfx_cr_sylv_pulse");
  const slam = at("blow:attack_primordial");
  const roar = at("blow:roar");
  const scatter = Math.max(
    interpolate(frame, [roar, roar + 50, roar + 160], [0, 1, 0], clamp),
    interpolate(frame, [slam, slam + 30, slam + 150], [0, 1, 0], clamp),
  );

  // Overlays timed to the narration.
  const name = lines["02"];
  const told = lines["03"];
  const tagAt = [
    told.start + (told.pauses[0]?.[1] ?? 1),
    told.start + (told.pauses[1]?.[1] ?? 3),
    told.start + splitAt(told, 0.66),
    told.start + splitAt(told, 0.66) + 1.4,
  ];
  const stage = sections.gone.end + CROSSFADE;

  return (
    <AbsoluteFill style={{ backgroundColor: "#000" }}>
      {t < stage ? (
        <AbsoluteFill style={{ opacity: interpolate(t, [0, FADE_IN], [0, 1], clamp) }}>
          <AbsoluteFill
            style={{
              transformOrigin: `${view.origin[0] * 100}% ${view.origin[1] * 100}%`,
              scale: view.scale * (pushFrom + (pushTo - pushFrom) * along) * (1 + hard * PUNCH),
              translate: impactShake(frame, impacts),
              backgroundColor: COLORS.ink,
            }}
          >
            <Footage
              folder={footage(view.camera)}
              frame={source}
              effects={[
                ...gradeEffects(blendGrade(DUSK, NIGHT, night), 0, frame),
                chromaticAberration({ amount: Math.min(SPLIT_MAX, hard * SPLIT_PX), disabled: hard <= 0 }),
              ]}
            />
          </AbsoluteFill>
          <LightRays strength={0.32 * (1 - night)} from="left" />
          <Haze color={night < 0.5 ? "#ffb890" : "#4f9a78"} strength={0.16 + 0.06 * Math.abs(night - 0.5)} top={0.66} />
          <Particles kind="motes" seed="sylvaroth-dusk" opacity={0.5 * (1 - night)} />
          <Particles kind="fireflies" seed="sylvaroth-night" opacity={0.75 * night} scatter={scatter} />
          <Bloom x={0.5} y={0.55} radius={560} color="#7dffa8" strength={interpolate(frame, [flare - 4, flare + 6, flare + 80], [0, 0.85, 0], clamp)} />
          <Flash at={flare} length={FLASH_FRAMES} color="#b8ffcc" peak={0.5} />
          <Flash at={slam} length={FLASH_FRAMES} color="#eaffe0" peak={0.55} />
        </AbsoluteFill>
      ) : null}

      <TitleWord text={text.name} from={f(name.start)} to={f(sections.idle.start + NAME_HOLD)} size={136} top={NAME_TOP} />
      <Caption text={text.title} from={f(name.start + (name.pauses[0]?.[1] ?? 1))} to={f(sections.idle.start + NAME_HOLD)} top={TITLE_TOP} size={60} entrance="whisper" />
      {text.tags.map((tag, i) => (
        <Tag key={tag} text={tag} from={f(tagAt[i])} to={f(sections.idle.end)} top={TAG_TOP + i * TAG_STEP} />
      ))}
      {laid.abilities.map((ability) => (
        <Caption key={ability.clip} text={text.abilities[ability.clip]} from={f(ability.at)} to={f(ability.until)} top={ABILITY_TOP} size={84} color={COLORS.moss} />
      ))}

      <Sequence from={f(sections.runes.start)} durationInFrames={f(sections.runes.end - sections.runes.start + CROSSFADE)}>
        <AbsoluteFill style={{ opacity: interpolate(frame - f(sections.runes.start), [0, f(CROSSFADE)], [0, 1], clamp) }}>
          <RuneCircle startAt={0.2} step={0.1} lit={["nature"]} />
        </AbsoluteFill>
      </Sequence>
      <Caption text={text.runes} from={f(lines["08"].start)} to={f(sections.runes.end)} top={1400} size={62} entrance="whisper" />
      <Sequence from={f(sections.end.start)}>
        <Endcard from={0} fadeIn={36} lang={lang} />
      </Sequence>

      <Letterbox size={BARS} open={interpolate(t, [sections.end.start, sections.end.start + 0.8], [0, 1], clamp)} />
      <Mix lang={lang} laid={laid} take={take} />
    </AbsoluteFill>
  );
};
