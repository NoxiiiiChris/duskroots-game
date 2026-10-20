"""Contact sheets for the review: one row per model, one cell per view, the label on the left."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

CELL_PX = 256
LABEL_PX = 280
PAD_PX = 8
BACKGROUND = (28, 30, 36)
CELL_BACKGROUND = (44, 47, 56)
TEXT = (230, 230, 230)
CAPTION_PX = 14


def build_sheet(rows: list[tuple[str, list[Path]]], out: Path, captions: list[list[str]] | None = None) -> Path:
    """`captions` (optional, per row and cell) are drawn under each cell's image."""
    columns = max((len(paths) for _, paths in rows), default=1)
    width = LABEL_PX + columns * (CELL_PX + PAD_PX) + PAD_PX
    height = max(1, len(rows)) * (CELL_PX + PAD_PX) + PAD_PX
    sheet = Image.new("RGB", (width, height), BACKGROUND)
    draw = ImageDraw.Draw(sheet)
    for r, (label, paths) in enumerate(rows):
        top = PAD_PX + r * (CELL_PX + PAD_PX)
        for line, text in enumerate(label.split("\n")):
            draw.text((PAD_PX, top + PAD_PX + line * 16), text, fill=TEXT)
        for c, path in enumerate(paths):
            left = LABEL_PX + c * (CELL_PX + PAD_PX)
            cell = Image.new("RGB", (CELL_PX, CELL_PX), CELL_BACKGROUND)
            with Image.open(path) as image:
                image = image.convert("RGBA")
                image.thumbnail((CELL_PX, CELL_PX))
                cell.paste(image, ((CELL_PX - image.width) // 2, (CELL_PX - image.height) // 2), image)
            if captions:
                ImageDraw.Draw(cell).text((4, CELL_PX - CAPTION_PX), captions[r][c], fill=TEXT)
            sheet.paste(cell, (left, top))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    return out


def batch_sheet(manifest: dict, out_dir: Path) -> Path:
    """The batch's latest stage per variant: the texture when there is one, else the mesh."""
    rows = []
    for item_id, state in sorted(manifest.get("items", {}).items()):
        for variant, stages in sorted(state.get("variants", {}).items(), key=lambda kv: int(kv[0])):
            stage = "texture" if stages.get("texture", {}).get("thumbnails") else "mesh"
            record = stages.get(stage, {})
            thumbs = [out_dir / name for name in record.get("thumbnails", [])]
            if not thumbs:
                continue
            glb = record.get("glb", {})
            picked = "  <- picked" if state.get("picked") == int(variant) else ""
            label = (f"{item_id}\nvariant {variant} ({stage}){picked}\n{glb.get('triangles', '?')} triangles\n"
                     f"size {glb.get('size', '?')}\ncredits {record.get('consumed_credits', '?')}")
            rows.append((label, thumbs))
    return build_sheet(rows, out_dir / f"{manifest.get('batch', 'batch')}_contact_sheet.png")
