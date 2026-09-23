#!/usr/bin/env python3
"""Generate the deterministic Duskroot pixel-surface texture package.

The output is intentionally coarse, tileable and palette-limited. It is source
art for blockout/production iteration, not a photoreal material library.
"""

from __future__ import annotations

import hashlib
import json
import random
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 64
PIXEL = 4
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "textures"
MATERIALS = ROOT / "materials" / "surfaces"
SHADER = "res://art/shaders/world/dr_world_duskroot_surface.gdshader"

SURFACES = {
    "wood": (["6a4935", "7a5b45", "8c684b", "4e3a2c"], 0.72, 0.0),
    "plank": (["806044", "a98159", "6f4f39", "c09263"], 0.76, 0.0),
    "plaster": (["d8c08f", "e3d4ad", "cbb37f", "f0dfb8"], 0.88, 0.0),
    "stone": (["777b79", "8a8f8c", "5f6360", "a3937a"], 0.84, 0.0),
    "shingle": (["5a4436", "6e5340", "825f46", "44352c"], 0.78, 0.0),
    "thatch": (["b58e45", "c4a05a", "d2b469", "8d6c34"], 0.92, 0.0),
    "metal": (["59616b", "6b7178", "8f969d", "444a52"], 0.46, 0.68),
    "cloth": (["bda982", "dccba6", "a8503f", "3f7a78"], 0.92, 0.0),
    "foliage": (["3e6247", "527659", "6b8f58", "b5732f"], 0.88, 0.0),
    "ground": (["5f483a", "715444", "819669", "8a6a4b"], 0.95, 0.0),
}


def rgb(value: str) -> tuple[int, int, int]:
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))


def base_image(name: str, palette: list[str]) -> Image.Image:
    rng = random.Random(f"duskroot-surface-v1:{name}")
    colors = [rgb(value) for value in palette]
    image = Image.new("RGB", (SIZE, SIZE), colors[0])
    draw = ImageDraw.Draw(image)
    for y in range(0, SIZE, PIXEL):
        for x in range(0, SIZE, PIXEL):
            draw.rectangle((x, y, x + PIXEL - 1, y + PIXEL - 1), fill=colors[rng.randrange(3)])

    line = colors[3]
    if name == "wood":
        for y in range(4, SIZE, 12):
            draw.line((0, y, SIZE, y + rng.choice((-1, 0, 1)) * PIXEL), fill=line, width=2)
    elif name == "plank":
        for y in range(0, SIZE, 16):
            draw.rectangle((0, y, SIZE, y + 1), fill=line)
            offset = 24 if (y // 16) % 2 else 8
            draw.rectangle((offset, y, offset + 1, min(y + 15, SIZE - 1)), fill=line)
    elif name == "plaster":
        for _ in range(14):
            x, y = rng.randrange(0, SIZE, PIXEL), rng.randrange(0, SIZE, PIXEL)
            draw.point((x, y), fill=line)
    elif name == "stone":
        for y in range(0, SIZE, 16):
            draw.rectangle((0, y, SIZE, y + 2), fill=line)
            offset = 8 if (y // 16) % 2 else 24
            for x in range(offset, SIZE, 32):
                draw.rectangle((x, y, x + 2, min(y + 15, SIZE - 1)), fill=line)
    elif name == "shingle":
        for y in range(0, SIZE, 12):
            draw.rectangle((0, y, SIZE, y + 2), fill=line)
            offset = 0 if (y // 12) % 2 else 8
            for x in range(offset, SIZE, 16):
                draw.rectangle((x, y, x + 1, min(y + 11, SIZE - 1)), fill=line)
    elif name == "thatch":
        for x in range(0, SIZE, 8):
            draw.line((x, 0, (x + rng.choice((-4, 0, 4))) % SIZE, SIZE), fill=line, width=1)
    elif name == "metal":
        for p in ((8, 8), (56, 8), (8, 56), (56, 56)):
            draw.rectangle((p[0] - 2, p[1] - 2, p[0] + 2, p[1] + 2), fill=line)
        draw.line((0, 48, 48, 0), fill=colors[2], width=2)
    elif name == "cloth":
        for x in range(0, SIZE, 8):
            draw.line((x, 0, x, SIZE), fill=line, width=1)
        for y in range(0, SIZE, 8):
            draw.line((0, y, SIZE, y), fill=line, width=1)
    elif name == "foliage":
        for _ in range(30):
            x, y = rng.randrange(0, SIZE, PIXEL), rng.randrange(0, SIZE, PIXEL)
            draw.rectangle((x, y, x + 5, y + 3), fill=colors[rng.randrange(1, 4)])
    elif name == "ground":
        for _ in range(24):
            x, y = rng.randrange(0, SIZE, PIXEL), rng.randrange(0, SIZE, PIXEL)
            draw.rectangle((x, y, x + 3, y + 3), fill=colors[rng.randrange(1, 4)])
    return image


def normal_map(albedo: Image.Image) -> Image.Image:
    grey = albedo.convert("L")
    normal = Image.new("RGB", albedo.size)
    source = grey.load()
    target = normal.load()
    for y in range(SIZE):
        for x in range(SIZE):
            dx = source[(x - 1) % SIZE, y] - source[(x + 1) % SIZE, y]
            dy = source[x, (y - 1) % SIZE] - source[x, (y + 1) % SIZE]
            target[x, y] = (max(0, min(255, 128 + dx // 3)), max(0, min(255, 128 + dy // 3)), 255)
    return normal


def resource_text(name: str) -> str:
    base = f"res://art/3d/textures/dr_surface_{name}"
    return f'''[gd_resource type="ShaderMaterial" load_steps=5 format=3]\n\n[ext_resource type="Shader" path="{SHADER}" id="1_shader"]\n[ext_resource type="Texture2D" path="{base}_albedo.png" id="2_albedo"]\n[ext_resource type="Texture2D" path="{base}_normal.png" id="3_normal"]\n[ext_resource type="Texture2D" path="{base}_orm.png" id="4_orm"]\n\n[resource]\nshader = ExtResource("1_shader")\nshader_parameter/albedo_texture = ExtResource("2_albedo")\nshader_parameter/normal_texture = ExtResource("3_normal")\nshader_parameter/orm_texture = ExtResource("4_orm")\nshader_parameter/texture_scale = 1.75\nshader_parameter/colour_bands = 6.0\nshader_parameter/dusk_factor = 0.35\nshader_parameter/amber_response = 0.18\n'''


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    MATERIALS.mkdir(parents=True, exist_ok=True)
    records = {}
    for name, (palette, roughness, metallic) in SURFACES.items():
        albedo = base_image(name, palette)
        normal = normal_map(albedo)
        orm = Image.new("RGB", (SIZE, SIZE), (255, round(roughness * 255), round(metallic * 255)))
        files = {}
        for channel, image in (("albedo", albedo), ("normal", normal), ("orm", orm)):
            path = OUT / f"dr_surface_{name}_{channel}.png"
            image.save(path, format="PNG", optimize=False)
            files[channel] = {"path": path.name, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        material = MATERIALS / f"dr_world_{name}.tres"
        material.write_text(resource_text(name), encoding="utf-8")
        records[name] = {"palette": palette, "roughness": roughness, "metallic": metallic, "files": files,
                         "material": material.name}
    manifest = {"schemaVersion": 1, "generator": "game/art/3d/tools/generate_textures.py",
                "nativeSize": [SIZE, SIZE], "pixelBlock": PIXEL, "surfaces": records}
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"Generated {len(records)} Duskroot surfaces in {OUT}")


if __name__ == "__main__":
    main()
