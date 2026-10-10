import { Composition } from "remotion";
import { Rifthollow, rifthollowMetadata } from "./clips/rifthollow/Rifthollow";
import { RubbleWarden, rubbleWardenMetadata } from "./clips/rubblewarden/RubbleWarden";
import { Sylvaroth, sylvarothMetadata } from "./clips/sylvaroth/Sylvaroth";
import { Waterfall, waterfallMetadata } from "./clips/Waterfall";
import { VIDEO } from "./brand";

/** TikTok promo clips, portrait 1080x1920, one composition per clip and language. */
const { width: WIDTH, height: HEIGHT, fps: FPS } = VIDEO;
const LANGS = ["en", "de"] as const;

export const RemotionRoot: React.FC = () => (
  <>
    {LANGS.map((lang) => (
      <Composition
        key={`waterfall-${lang}`}
        id={`Waterfall-${lang.toUpperCase()}`}
        component={Waterfall}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={FPS}
        defaultProps={{ lang, sourceFrames: FPS }}
        calculateMetadata={waterfallMetadata}
      />
    ))}
    {LANGS.map((lang) => (
      <Composition
        key={`rifthollow-${lang}`}
        id={`Rifthollow-${lang.toUpperCase()}`}
        component={Rifthollow}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={FPS}
        defaultProps={{ lang, timing: null, shots: {} }}
        calculateMetadata={rifthollowMetadata}
      />
    ))}
    {LANGS.map((lang) => (
      <Composition
        key={`sylvaroth-${lang}`}
        id={`Sylvaroth-${lang.toUpperCase()}`}
        component={Sylvaroth}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={FPS}
        defaultProps={{ lang, timing: null, take: null }}
        calculateMetadata={sylvarothMetadata}
      />
    ))}
    {LANGS.map((lang) => (
      <Composition
        key={`rubblewarden-${lang}`}
        id={`RubbleWarden-${lang.toUpperCase()}`}
        component={RubbleWarden}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={FPS}
        defaultProps={{ lang, cues: [] }}
        calculateMetadata={rubbleWardenMetadata}
      />
    ))}
  </>
);
