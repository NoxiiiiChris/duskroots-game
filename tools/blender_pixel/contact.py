"""QA contact sheets (Pillow). Labelled grid of final frames, optional reference column."""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

BG = (88, 108, 88, 255)
LABEL = (235, 235, 225, 255)


def contact_sheet(rows: list[tuple[str, list[Image.Image]]], out: Path, reference: Image.Image | None = None,
                  cell: int = 256, scale: int = 1) -> Path:
    """rows: [(label, [frames...])]. Every frame is shown at its native size x scale (nearest)."""
    cols = max(len(f) for _, f in rows) + (1 if reference is not None else 0)
    pad = 18
    sheet = Image.new("RGBA", (cols * cell * scale, len(rows) * (cell * scale + pad)), BG)
    draw = ImageDraw.Draw(sheet)
    for r, (label, frames) in enumerate(rows):
        y = r * (cell * scale + pad)
        draw.text((4, y + 2), label, fill=LABEL)
        for c, f in enumerate(frames):
            img = f.resize((f.width * scale, f.height * scale), Image.Resampling.NEAREST) if scale != 1 else f
            sheet.alpha_composite(img, (c * cell * scale, y + pad))
        if reference is not None and r == 0:
            ref = reference.resize((reference.width * scale, reference.height * scale), Image.Resampling.NEAREST)
            sheet.alpha_composite(ref, ((cols - 1) * cell * scale, y + pad))
            draw.text(((cols - 1) * cell * scale + 4, y + 2), "REFERENCE S", fill=LABEL)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    return out


def turnaround(frames: dict[str, Image.Image], order: list[str], out: Path, reference: Image.Image | None = None,
               anchor: tuple[int, int] | None = None) -> Path:
    """Single-row direction turnaround; anchor cross drawn for placement checks."""
    imgs = []
    for d in order:
        f = frames[d].copy()
        if anchor:
            dr = ImageDraw.Draw(f)
            ax, ay = anchor
            dr.line((ax - 6, ay, ax + 6, ay), fill=(255, 60, 60, 255))
            dr.line((ax, ay - 6, ax, ay + 6), fill=(255, 60, 60, 255))
        imgs.append(f)
    return contact_sheet([(" ".join(order), imgs)], out, reference=reference)
