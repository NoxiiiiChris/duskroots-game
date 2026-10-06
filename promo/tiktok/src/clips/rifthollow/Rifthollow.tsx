import { AbsoluteFill, CalculateMetadataFunction, interpolate, Sequence, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { Lang, VIDEO } from "../../brand";
import { Caption, TitleWord } from "../../Caption";
import { Endcard } from "../../Endcard";
import { Bloom, Flash, Haze, Letterbox, LightRays, Particles } from "../../fx/Atmosphere";
import { RuneCircle } from "../../fx/Runes";
import { Bed, Cue, game, Mix, trailer } from "./mix";
import { CROSSFADE, LaidScene, layout, montageCuts, MONTAGE_SHOTS, TEXT, Timing } from "./plan";
import { clipSeconds, RiftOpen, Shot, shotFolder, ShotView, SylvarothTeaser } from "./scenes";

/**
 * Clip 05 "The Rifthollow": a narrated, cinematic trailer from ten game shots
 * (tests/promo/promo_rifthollow.gd), graded and dressed in post (grade.ts, fx/Atmosphere.tsx),
 * timed to the narration of the language, with the Sylvaroth teaser and the end card.
 */
const SHOTS = ["establish", "veins", "wake", "walk", "stone", "water", "root", "ash", "dusk", "night"] as const;

export type RifthollowProps = { lang: Lang; timing: Timing | null; shots: Record<string, Shot> };

export const rifthollowMetadata: CalculateMetadataFunction<RifthollowProps> = async ({ props, abortSignal }) => {
  const get = (path: string) => fetch(staticFile(path), { signal: abortSignal }).then((r) => r.json());
  const timing: Timing = await get("narration/rifthollow/timing.json");
  const shots: Record<string, Shot> = {};
  for (const shot of SHOTS) {
    const events = await get(`${shotFolder(shot)}/events.json`);
    shots[shot] = {
      frames: events.frames,
      marks: Object.fromEntries(events.events.map((e: { name: string; frame: number }) => [e.name, e.frame])),
    };
  }
  const { total } = layout(timing, props.lang);
  return { durationInFrames: Math.round(total * VIDEO.fps), fps: VIDEO.fps, props: { ...props, timing, shots } };
};

/** Frames of a beat relative to another in the same shot, as seconds. */
const gap = (shot: Shot, from: string, to: string) => ((shot.marks[to] ?? 0) - (shot.marks[from] ?? 0)) / VIDEO.fps;

/** Walking step interval (s) and the letterbox height (px). */
const STEP_S = 0.42;
const BARS = 110;
const CAPTION_TOP = 330;
/** Sylvaroth: when he starts rising (s after his scene starts), how long he walks, where (px). */
const SYLVAROTH_RISE = 3.0;
const SYLVAROTH_WALK = 3.2;
const SYLVAROTH_FROM: [number, number] = [300, 720];
const SYLVAROTH_TO: [number, number] = [300, 900];
/** His placeholder steps land on the walk's strike frames (0 and 4 of eight 400 ms frames). */
const SYLVAROTH_STEP_S = 1.6;

/** Scene-local anchors and the absolute times of the beats the sound and text follow. */
const beats = (scenes: LaidScene[], shots: Record<string, Shot>) => {
  const at = (id: string) => scenes.find((s) => s.id === id)!;
  const wake = at("wake");
  const [l04, l05] = wake.lines;
  const riseLocal = l05.start - wake.start;
  const walk = at("walk");
  const night = at("night");
  const l09 = night.lines[0];
  const dusk = at("dusk");
  return {
    at,
    exhale: l04.start + (l04.pauses[1]?.[0] ?? l04.seconds * 0.35),
    title: l04.start + (l04.pauses[l04.pauses.length - 1]?.[1] ?? l04.seconds * 0.8),
    riseLocal,
    rise: l05.start,
    stretch: l05.start + gap(shots.wake, "rise", "stretch"),
    walkSeconds: walk.end - walk.start,
    duskSitLocal: 1.2,
    duskSit: dusk.start + 1.2,
    turn: l09.start + (l09.pauses[0]?.[1] ?? l09.seconds * 0.55),
    montage: montageCuts(at("montage")),
  };
};

const soundPlan = (scenes: LaidScene[], shots: Record<string, Shot>, b: ReturnType<typeof beats>): { beds: Bed[]; cues: Cue[] } => {
  const s = b.at;
  const span = (id: string) => ({ from: s(id).start, to: s(id).end + CROSSFADE });
  const beds: Bed[] = [
    { src: game("sfx_wx_waterfall"), ...span("establish"), volume: 0.45 },
    { src: game("sfx_wx_wind_soft"), ...span("establish"), volume: 0.3 },
    { src: game("sfx_amb_volcano_night"), ...span("veins"), volume: 0.5 },
    { src: game("sfx_wx_lava_loop"), ...span("veins"), volume: 0.25 },
    { src: game("sfx_amb_meadow_day"), from: s("wake").start, to: s("montage").end, volume: 0.32 },
    { src: game("sfx_wx_lake_shore"), ...span("wake"), volume: 0.28 },
    { src: game("sfx_wx_waterfall"), ...span("dusk"), volume: 0.4 },
    { src: game("sfx_amb_meadow_dusk"), ...span("dusk"), volume: 0.3 },
    { src: game("sfx_amb_magic_night"), from: s("night").start, to: s("sylvaroth").end, volume: 0.4 },
  ];
  const cues: Cue[] = [
    { src: trailer("sfx_promo_rift_open"), at: s("open").start + 0.9, volume: 1 },
    { src: trailer("sfx_promo_whoosh"), at: s("establish").start - 0.4, volume: 0.5 },
    { src: game("sfx_mys_rift_pulse"), at: s("veins").start + 1.5, volume: 0.6 },
    { src: trailer("sfx_promo_whoosh"), at: s("wake").start - 0.4, volume: 0.45 },
    { src: trailer("sfx_promo_rift_exhale"), at: b.exhale - 0.3, volume: 0.9 },
    { src: trailer("sfx_promo_trailer_hit"), at: b.title, volume: 0.9 },
    { src: game("sfx_ply_rise_grass"), at: b.rise + 0.3, volume: 0.6 },
    { src: game("sfx_vox_stretch"), at: b.stretch + 0.2, volume: 0.5 },
    { src: trailer("sfx_promo_whoosh"), at: s("dusk").start - 0.4, volume: 0.45 },
    { src: game("sfx_ply_sit_grass"), at: b.duskSit + 0.3, volume: 0.5 },
    { src: trailer("sfx_promo_whoosh"), at: s("night").start - 0.4, volume: 0.45 },
    { src: trailer("sfx_promo_ground_tremor"), at: b.turn - 0.3, volume: 0.85 },
    { src: trailer("sfx_promo_fireflies_scatter"), at: b.turn, volume: 0.45 },
    { src: trailer("sfx_promo_riser"), at: s("sylvaroth").start - 4.6, volume: 0.7 },
    { src: trailer("sfx_promo_heartbeat"), at: s("sylvaroth").start + 0.2, volume: 0.9 },
    { src: trailer("sfx_promo_ground_tremor"), at: s("sylvaroth").start + SYLVAROTH_RISE, volume: 0.8 },
    { src: game("sfx_mys_ancient_nature"), at: s("sylvaroth").start + SYLVAROTH_RISE + clipSeconds("emerge") + 1.0, volume: 0.7 },
    { src: trailer("sfx_promo_rune_glow"), at: s("runes").start + 0.3, volume: 0.8 },
    { src: trailer("sfx_promo_trailer_hit"), at: s("end").start, volume: 0.9 },
  ];
  // Montage: a whoosh on every cut and the touch of each place.
  const touch = ["sfx_mys_rift_pulse", "sfx_wx_splash_enter", "sfx_mys_ancient_nature", "sfx_step_ash"];
  b.montage.forEach((cut, i) => {
    cues.push({ src: trailer("sfx_promo_whoosh"), at: cut - 0.15, volume: 0.4 });
    cues.push({ src: game(touch[i]), at: cut + 0.35, volume: 0.55 });
  });
  // Steps while walking (walk scene and the montage's first part), alternating takes.
  const walk = shots.walk;
  const walking = (source: number) => source < (walk.marks.look ?? 0) || source >= (walk.marks.on ?? 0);
  const walkStart = s("walk").start;
  for (let t = walkStart; t < b.montage[0]; t += STEP_S) {
    const source = (t - walkStart) * VIDEO.fps;
    if (source < walk.frames && walking(source)) cues.push({ src: game("sfx_step_grass", (Math.round(t / STEP_S) % 8) + 1), at: t, volume: 0.35 });
  }
  // Sylvaroth's placeholder steps (his own sounds come with his game integration).
  const walkFrom = s("sylvaroth").start + SYLVAROTH_RISE + clipSeconds("emerge") + clipSeconds("resonance_awaken");
  for (let t = walkFrom; t < walkFrom + SYLVAROTH_WALK; t += SYLVAROTH_STEP_S) {
    cues.push({ src: game("sfx_cr_newt_stomp", (Math.round(t) % 3) + 1), at: t, volume: 0.8 });
  }
  return { beds, cues };
};

export const Rifthollow: React.FC<RifthollowProps> = ({ lang, timing, shots }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  if (!timing) return null;
  const { scenes, total } = layout(timing, lang);
  const b = beats(scenes, shots);
  const { beds, cues } = soundPlan(scenes, shots, b);
  const f = (s: number) => Math.round(s * fps);
  const text = TEXT[lang];
  const xf = f(CROSSFADE);
  const view = (scene: LaidScene) => {
    const dur = f(scene.end - scene.start) + xf;
    const local = (s: number) => s - scene.start;
    // Scene-local output frame (the overlays time themselves inside their scene).
    const lf = frame - f(scene.start);
    switch (scene.id) {
      case "open":
        return <RiftOpen tearAt={0.9} tearFor={2.2} flareAt={local(scene.end) - 0.5} />;
      case "establish":
        return (
          <>
            <ShotView shot="establish" data={shots.establish} duration={dur} anchorOffset={1} />
            <LightRays strength={0.4} />
            <Haze color="#ffcfa0" strength={0.3} />
            <Particles kind="motes" seed="establish" opacity={0.6} />
          </>
        );
      case "veins":
        return (
          <>
            <ShotView shot="veins" data={shots.veins} duration={dur} />
            <Particles kind="embers" seed="veins" opacity={0.8} />
          </>
        );
      case "wake":
        return (
          <>
            <ShotView shot="wake" data={shots.wake} duration={dur} anchorAt={b.riseLocal} anchorMark="rise" />
            <LightRays strength={interpolate(lf, [0, dur], [0.15, 0.45], { extrapolateRight: "clamp" })} />
            <Haze color="#c8b8ff" strength={0.28} top={0.62} />
            <Bloom x={0.5} y={0.52} radius={520} color="#7dffa8" strength={interpolate(lf, [f(local(b.exhale)) - 6, f(local(b.exhale)) + 4, f(local(b.exhale)) + 90], [0, 0.95, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })} />
            <Flash at={f(local(b.exhale))} length={24} color="#b8ffcc" peak={0.55} />
            <Particles kind="motes" seed="wake" opacity={0.55} />
          </>
        );
      case "walk":
        return (
          <>
            <ShotView shot="walk" data={shots.walk} duration={dur} anchorMark="walk" />
            <LightRays strength={0.35} from="left" />
            <Particles kind="motes" seed="walk" opacity={0.5} />
          </>
        );
      case "montage": {
        const cuts = b.montage.map(local);
        return (
          <>
            <ShotView shot="walk" grade="walk" data={shots.walk} duration={dur} anchorMark="walk" anchorOffset={f(b.walkSeconds)} />
            {MONTAGE_SHOTS.map((shot, i) => (
              <Sequence key={shot} from={f(cuts[i])} durationInFrames={f((cuts[i + 1] ?? local(scene.end) + CROSSFADE) - cuts[i])}>
                <AbsoluteFill style={{ opacity: interpolate(lf - f(cuts[i]), [0, 7], [0, 1], { extrapolateRight: "clamp" }) }}>
                  <ShotView shot={shot} data={shots[shot]} duration={f(1.8)} anchorMark="touch" anchorOffset={-20} />
                  {shot === "ash" ? <Particles kind="embers" seed="ash" opacity={0.7} /> : null}
                </AbsoluteFill>
                <Flash at={0} length={10} color="#fff4e0" peak={0.35} />
                <TitleWord text={text[shot]} from={2} to={f((cuts[i + 1] ?? local(scene.end)) - cuts[i])} size={128} top={1300} />
              </Sequence>
            ))}
          </>
        );
      }
      case "dusk":
        return (
          <>
            <ShotView shot="dusk" data={shots.dusk} duration={dur} anchorAt={b.duskSitLocal} anchorMark="sit" />
            <Haze color="#ff9a7a" strength={0.22} top={0.6} />
            <Particles kind="fireflies" seed="dusk" opacity={interpolate(lf, [dur * 0.5, dur], [0, 0.6], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })} />
          </>
        );
      case "night": {
        const turn = f(local(b.turn));
        return (
          <>
            <ShotView shot="night" data={shots.night} duration={dur} anchorAt={local(b.turn)} anchorMark="turn" shakeFrom={turn - 10} shakeTo={turn + 110} shakeAmp={9} />
            <Haze color="#5a8aff" strength={0.18} top={0.7} />
            <Particles kind="fireflies" seed="night" opacity={0.85} scatter={interpolate(lf, [turn, turn + 70], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })} />
          </>
        );
      }
      case "sylvaroth":
        return <SylvarothTeaser night={shots.night} riseAt={SYLVAROTH_RISE} walkFor={SYLVAROTH_WALK} from={SYLVAROTH_FROM} to={SYLVAROTH_TO} />;
      case "runes":
        return <RuneCircle startAt={0.3} step={0.32} />;
      case "end":
        return <Endcard from={0} fadeIn={36} lang={lang} />;
    }
  };
  const at = b.at;
  const syl = at("sylvaroth");
  const warden = syl.lines[0];
  return (
    <AbsoluteFill style={{ backgroundColor: "#000" }}>
      {scenes.map((scene, i) => (
        <Sequence key={scene.id} from={f(scene.start)} durationInFrames={f(scene.end - scene.start) + xf}>
          <AbsoluteFill style={{ opacity: i === 0 ? 1 : interpolate(frame - f(scene.start), [0, xf], [0, 1], { extrapolateRight: "clamp" }) }}>
            {view(scene)}
          </AbsoluteFill>
        </Sequence>
      ))}
      <Caption text={text.establish} from={f(at("establish").lines[0].start)} to={f(at("establish").end)} top={CAPTION_TOP} size={62} entrance="whisper" />
      <Caption text={text.veins} from={f(at("veins").lines[0].start + 4)} to={f(at("veins").end)} top={CAPTION_TOP} size={62} entrance="whisper" />
      <TitleWord text={text.title} from={f(b.title)} to={f(b.rise + 1.6)} />
      <Caption text={text.wake} from={f(b.rise + 3)} to={f(at("wake").end)} top={CAPTION_TOP} size={62} entrance="whisper" />
      <Caption text={text.walk} from={f(at("walk").lines[0].start + 3)} to={f(at("walk").end)} top={CAPTION_TOP} size={58} entrance="whisper" />
      <Caption text={text.dusk} from={f(at("dusk").lines[0].start + 2)} to={f(at("dusk").end)} top={CAPTION_TOP} size={62} entrance="whisper" />
      <Caption text={text.night} from={f(b.turn)} to={f(at("night").end)} top={CAPTION_TOP} size={62} entrance="whisper" />
      <TitleWord text={text.sylvaroth} from={f(warden.start)} to={f(syl.end)} size={136} top={1180} />
      <Caption text={text.warden} from={f(warden.start + (warden.pauses[0]?.[1] ?? 1))} to={f(syl.end)} top={1360} size={60} entrance="whisper" />
      <Caption text={text.runes} from={f(at("runes").lines[0].start)} to={f(at("runes").end)} top={1400} size={62} entrance="whisper" />
      <Letterbox size={BARS} open={interpolate(frame, [f(at("end").start), f(at("end").start + 0.8)], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })} />
      <Mix lang={lang} scenes={scenes} total={total} beds={beds} cues={cues} />
    </AbsoluteFill>
  );
};
