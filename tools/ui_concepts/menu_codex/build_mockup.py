"""Builds the menu mockup HTML: embeds the codex frames and HUD gem as data URIs."""
import base64, io, json, colorsys
from pathlib import Path
from PIL import Image, ImageFilter, ImageEnhance

ROOT = Path("/Users/christiandreger/Desktop/Websites - Projekte/Farming")
CODEX = ROOT / ".claude/worktrees/tiktok-promo/build/codex"
OUT = Path(__file__).parent / "menu_kodex_mockup.html"
TEMPLATE = Path(__file__).parent / "mockup_template.html"


def uri(im: Image.Image, fmt: str = "PNG") -> str:
    buf = io.BytesIO()
    im.save(buf, fmt, optimize=True) if fmt == "PNG" else im.save(buf, fmt, quality=72)
    return f"data:image/{fmt.lower()};base64," + base64.b64encode(buf.getvalue()).decode()


def glow(d: Path, i: int) -> str:
    """The glow mask as a teal overlay, cut where the cleaned frame is empty."""
    g = Image.open(d / f"glow_{i:03d}.png").convert("L")
    frame = clean(d, i)
    out = Image.new("RGBA", g.size, (120, 245, 225, 0))
    out.putalpha(Image.composite(g, Image.new("L", g.size, 0), frame.getchannel("A")))
    return uri(out)


def clean(d: Path, i: int) -> Image.Image:
    """A frame without chapter tabs (tab map) and without the ribbon below the book (user 2026-10-07: no bookmark symbols in menus)."""
    f = Image.open(d / f"frame_{i:03d}.png").convert("RGBA")
    t = Image.open(d / f"tabs_{i:03d}.png").convert("RGB")
    fp, tp = f.load(), t.load()
    w, h = f.size
    for y in range(h):
        for x in range(w):
            if tp[x, y] != (0, 0, 0):
                fp[x, y] = (0, 0, 0, 0)
    bottom = max(y for y in range(h) if sum(1 for x in range(w) if fp[x, y][3] > 0) > 100)
    for y in range(bottom + 1, h):
        for x in range(w):
            fp[x, y] = (0, 0, 0, 0)
    return f


def clip(name: str) -> dict:
    d = CODEX / "frames" / name
    meta = json.loads((d / "clip.json").read_text())
    n = meta["frames"]
    return {
        "frames": [uri(clean(d, i)) for i in range(n)],
        "glows": [glow(d, i) for i in range(n)],
        "ms": meta["durations_ms"],
    }


def element_icons() -> dict:
    card = Image.open(CODEX / "cards/elements_circle_0.png").convert("RGBA")
    result = {}
    for name, top in (("nature", 56), ("earth", 75), ("water", 94), ("flame", 113), ("frost", 132)):
        icon = card.crop((16, top, 25, top + 9))
        px = icon.load()
        for y in range(icon.height):
            for x in range(icon.width):
                r, g, b, a = px[x, y]
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                if not (s > 0.25 or v > 0.6):
                    px[x, y] = (0, 0, 0, 0)
        result[name] = uri(icon)
    return result


def pause_backdrop() -> str:
    im = Image.open(ROOT / "Claude outputs/duskroot-welt-mittag.png").convert("RGB")
    im = im.resize((480, int(480 * im.height / im.width)), Image.LANCZOS)
    return uri(im, "JPEG")


assets = {
    "closed": {"frame": uri(clean(CODEX / "frames/static_closed", 0)),
               "glow": glow(CODEX / "frames/static_closed", 0)},
    "open": clip("open"),
    "idle": clip("idle"),
    "close": clip("close"),
    "turn_fwd": clip("turn_fwd"),
    "turn_back": clip("turn_back"),
    "elements": element_icons(),
    "gem": uri(Image.open(ROOT / "game/art/2d/ui/hq_v3/cap_left.png").convert("RGBA")),
    "pause": pause_backdrop(),
    "bar": uri(Image.open(ROOT / "game/art/2d/ui/hq_v3/bar_frame.png").convert("RGBA")),
}
html = TEMPLATE.read_text().replace("/*ASSETS*/null", json.dumps(assets))
OUT.write_text(html)
print(OUT, round(len(html) / 1024), "KB")
