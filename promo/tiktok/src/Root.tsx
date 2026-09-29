import { Composition } from "remotion";
import { Codex, CODEX_FRAMES } from "./clips/Codex";
import { Terraform, terraformMetadata } from "./clips/Terraform";
import { VIDEO } from "./brand";

/** TikTok promo clips, portrait 1080x1920, one composition per clip and language. */
const { width: WIDTH, height: HEIGHT, fps: FPS } = VIDEO;
const LANGS = ["en", "de"] as const;

export const RemotionRoot: React.FC = () => (
  <>
    {LANGS.map((lang) => (
      <Composition
        key={`terraform-${lang}`}
        id={`Terraform-${lang.toUpperCase()}`}
        component={Terraform}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={FPS}
        defaultProps={{ lang, beats: [], sourceFrames: FPS }}
        calculateMetadata={terraformMetadata}
      />
    ))}
    {LANGS.map((lang) => (
      <Composition
        key={`codex-${lang}`}
        id={`Codex-${lang.toUpperCase()}`}
        component={Codex}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={CODEX_FRAMES}
        defaultProps={{ lang }}
      />
    ))}
  </>
);
