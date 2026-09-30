import { Composition } from "remotion";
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
  </>
);
