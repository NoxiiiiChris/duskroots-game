# /// script
# dependencies = ["numpy", "pillow"]
# ///
"""Animation sample of the Riftweave's lively bed, at the real size, as GIFs (review material).

Usage: uv run bed_sample.py <worktree> <out dir> <parts T1 dir> <world capture> <roots dir> <bed dir> <life L1 dir>
(the part folders are cuts of tools/riftweave/parts_cut.py)

Everything moves in steps at the world's 100 ms beat. What is shown, and how the game would do it:
- the pulse in grown veins and the glow beside them: in the one vein shader;
- the side rootlets' sway: a shift of a texel in the same shader (the main roots stand still);
- breathing stones, twinkling crystals, drifting spores, a beetle, a worm: small sprites from
  one texture, switched by script (sheet L1);
- the sealed sockets' glimmer: frames of the socket's part;
- drawn, stepped light discs laid additively over bed and roots.
The world above the ground is an old capture standing in for the live world.
"""
import json
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "riftweave"))
import root_preview as fill  # noqa: E402
import tree_mockups as m  # noqa: E402
import tree_mockups_r2 as r  # noqa: E402
import tree_mockups_r4 as q  # noqa: E402
import tree_mockups_r5 as t  # noqa: E402

OUT = Path(sys.argv[2])
ROOTS = Path(sys.argv[5])
BED = Path(sys.argv[6])
TOP = t.TOP
LOOP = 40                       # beats
BEAT_MS = 100
PULSE_GAP, PULSE_LEN, PULSE_SPEED = 46, 3, 2     # texels between pulses, their length, texels a beat
GLOW_SHARE = 0.6
ROOTLET_FROM = 8                # wood this many texels from a vein is a side rootlet's moving part
ROOTLET_SWAY = [0] * 12 + [1] * 8 + [0] * 12 + [-1] * 8
STONES, STONE_BEATS, STONE_GAIN = 16, 12, 1.22
LIFE = {path.stem: np.array(Image.open(path).convert("RGBA")).astype(np.float32) for path in Path(sys.argv[7]).glob("*.png")
        if path.stem != "preview"}      # the cut soil sprites of sheet L1
GLINT_FRAMES = ("glint_1", "glint_2", "glint_1")
SEAL_FRAMES = ("sealed_glimmer_1", "sealed_glimmer_2", "sealed_glimmer_2", "sealed_glimmer_1")
SEAL_FRAME_BEATS = 2
SPORES = 14
HALO_STEPS = ((26, 0.07), (18, 0.07), (11, 0.08))   # radius in texels, share of the light's colour added
SEAL_LIGHT = (70, 110, 190)
SEAL_LIGHT_SHARE = {"sealed_glimmer_1": 0.08, "sealed_glimmer_2": 0.2}
BEETLE_AT, WORM_AT = (218, 96), (252, 72)        # texels, in open topsoil between two strands
LIFE_CROP, LIFE_ZOOM = (380, 350, 620, 470), 6   # screen pixels round beetle and worm
DEEP_SCROLL = 310              # screen pixels the view moves down for the stop at the deep


def labels(mask: np.ndarray, least: int, most: int) -> list:
    """Connected clusters of a boolean map as lists of (y, x), within a size range."""
    seen = np.zeros_like(mask)
    found = []
    for y, x in zip(*np.nonzero(mask)):
        if seen[y, x]:
            continue
        seen[y, x] = True
        stack, cells = [(y, x)], []
        while stack:
            cy, cx = stack.pop()
            cells.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and mask[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    stack.append((ny, nx))
        if least <= len(cells) <= most:
            found.append(cells)
    return found


class Sample:
    def __init__(self) -> None:
        self.table = json.loads((ROOTS / "roots.json").read_text())
        self.art = np.array(Image.open(ROOTS / "roots.png").convert("RGBA"))
        mask = np.array(Image.open(ROOTS / "roots_mask.png").convert("RGBA"))
        self.height, self.width = mask.shape[:2]
        self.bed = np.array(Image.open(BED / "bed.png").convert("RGB")).astype(np.float32)
        self.lines = json.loads((BED / "bed.json").read_text())["lines"]
        self.rng = random.Random(7)
        self.sockets = {key: tuple(at) for key, at in self.table["sockets"].items()}
        self.taken = {key for key, stages in m.TAKEN.items() if stages > 0}
        self.veins(mask)
        self.sway_maps()
        self.soil_life()
        self.halo = self.halo_map()
        self.static = self.world_page()
        self.nodes = self.node_layer()

    # --- roots -----------------------------------------------------------------------
    def veins(self, mask: np.ndarray) -> None:
        count = len(self.table["segments"]) + 1
        length, offset, filled = np.ones(count), np.zeros(count), np.zeros(count)
        for segment in self.table["segments"]:
            length[segment["id"]] = segment["texels"]
        for root in self.table["roots"]:
            start = 0
            for segment in root["segments"]:
                offset[segment] = max(offset[segment], start)
                start += length[segment]
        for segment, share in fill.fills_for(self.table, self.taken).items():
            filled[segment] = share
        ids, progress = mask[..., 0], mask[..., 1].astype(np.float32) / 255
        lit = (mask[..., 3] > 0) & (filled[ids] > 0) & (progress <= filled[ids])
        self.lit_vein = lit & (mask[..., 2] == 255)
        self.lit_rim = lit & (mask[..., 2] == 128)
        self.along = offset[ids] + progress * length[ids]
        self.vein = (mask[..., 3] > 0) & (mask[..., 2] == 255)

    def sway_maps(self) -> None:
        """Which texels move: a side rootlet's far part, and the main roots away from sockets."""
        wood = self.art[..., 3] > 0
        distance = np.full(wood.shape, 999, dtype=np.int32)
        frontier = list(zip(*np.nonzero(self.vein)))
        for y, x in frontier:
            distance[y, x] = 0
        while frontier:
            following = []
            for y, x in frontier:
                for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                    if 0 <= ny < self.height and 0 <= nx < self.width and wood[ny, nx] and distance[ny, nx] > distance[y, x] + 1:
                        distance[ny, nx] = distance[y, x] + 1
                        following.append((ny, nx))
            frontier = following
        rootlet = wood & (distance >= ROOTLET_FROM)
        self.rootlet = rootlet | np.roll(rootlet, 1, axis=1) | np.roll(rootlet, -1, axis=1)
        self.rows, self.columns = np.mgrid[0:self.height, 0:self.width]

    def roots(self, beat: int) -> tuple:
        rgb = self.art[..., :3].astype(np.float32).copy()
        alpha = self.art[..., 3] > 0
        glow = np.array(m.ELEMENT_RAMP[2], dtype=np.float32)
        rgb[self.lit_rim] = rgb[self.lit_rim] * (1 - GLOW_SHARE) + glow * GLOW_SHARE
        rgb[self.lit_vein] = m.ELEMENT_RAMP[4]
        pulse = self.lit_vein & (((self.along - beat * PULSE_SPEED) % PULSE_GAP) < PULSE_LEN)
        rgb[pulse] = (244, 250, 226)
        phase = (self.columns // 48 * 7 + beat) % LOOP
        shift = np.where(self.rootlet, np.array(ROOTLET_SWAY)[phase], 0)
        source = np.clip(self.columns - shift, 0, self.width - 1)
        return rgb[self.rows, source], alpha[self.rows, source]

    # --- bed -------------------------------------------------------------------------
    def soil_life(self) -> None:
        grey = self.bed.mean(axis=2)
        edges = [0] + self.lines + [self.height]
        self.stones, self.crystals = [], []
        for layer, (top, bottom) in enumerate(zip(edges, edges[1:])):
            band = np.zeros(grey.shape, dtype=bool)
            band[top + 4:bottom - 4] = grey[top + 4:bottom - 4] > np.percentile(grey[top + 4:bottom - 4], 86)
            if layer == 3:
                band[top:bottom] = grey[top:bottom] > np.percentile(grey[top:bottom], 97.5)
                self.crystals += labels(band, 5, 80)
            else:
                self.stones += labels(band, 30, 700)
        self.rng.shuffle(self.stones)
        self.stones = self.stones[:STONES]
        self.spores = [(self.rng.randrange(20, self.width - 20), self.rng.randrange(40, self.lines[1]), self.rng.randrange(LOOP))
                       for _ in range(SPORES)]

    def soil(self, beat: int) -> np.ndarray:
        bed = self.bed.copy()
        for i, cells in enumerate(self.stones):
            if (beat + i * 7) % LOOP < STONE_BEATS:
                ys, xs = zip(*cells)
                bed[ys, xs] *= STONE_GAIN
        for i, cells in enumerate(self.crystals):
            step = (beat + i * 11) % LOOP
            if step < 2 * len(GLINT_FRAMES):
                ys, xs = zip(*cells)
                self.stamp(bed, GLINT_FRAMES[step // 2], sum(xs) // len(xs), sum(ys) // len(ys))
        for x, y, phase in self.spores:
            step = (beat + phase) % LOOP
            if step < LOOP - 6:      # a spore is gone for a moment before it starts again
                self.stamp(bed, f"spore_{1 + (step // 8) % 2}", x, y - step // 3)
        walk = f"beetle_{1 + (beat // 2) % 2}"
        self.stamp(bed, walk, BEETLE_AT[0] + beat // 2, BEETLE_AT[1])
        self.stamp(bed, f"worm_{1 + (beat // 5) % 2}", WORM_AT[0] - beat // 8, WORM_AT[1])
        return bed

    @staticmethod
    def stamp(bed: np.ndarray, name: str, x: int, y: int) -> None:
        """A soil sprite centred on texel (x, y)."""
        sprite = LIFE[name]
        top, left = y - sprite.shape[0] // 2, x - sprite.shape[1] // 2
        area = bed[top:top + sprite.shape[0], left:left + sprite.shape[1]]
        solid = sprite[..., 3] > 0
        area[solid] = sprite[..., :3][solid]

    def halo_map(self) -> np.ndarray:
        light = np.zeros((self.height, self.width, 3), dtype=np.float32)
        colour = np.array(m.ELEMENT_RAMP[3], dtype=np.float32)
        for key in ["core"] + sorted(self.taken):
            if key not in self.sockets:
                continue
            x, y = self.sockets[key]
            reach = (self.columns - x) ** 2 + (self.rows - y) ** 2
            for radius, share in HALO_STEPS:
                grown = radius + (8 if key == "core" else 0)
                light[reach < grown ** 2] += colour * share
        return light

    # --- the page --------------------------------------------------------------------
    def screen(self, key: str) -> tuple:
        x, y = self.sockets[key]
        return x * 2, y * 2 + TOP

    def world_page(self) -> np.ndarray:
        page = Image.new("RGBA", (m.W, TOP + self.height * 2), (8, 10, 16, 255))
        soil = tuple(int(v) for v in self.bed[40, 300])
        t.world(page, (self.screen("core")[0], TOP + 2), soil)
        return np.array(page.convert("RGB")).astype(np.float32)

    def node_layer(self) -> Image.Image:
        layer = Image.new("RGBA", (m.W, TOP + self.height * 2), (0, 0, 0, 0))
        draw = ImageDraw.Draw(layer)
        core = self.screen("core")
        m.paste(layer, m.icon("element_nature"), *core)
        m.paste(layer, q.PART["core_ring"], *core)
        for branch in m.BRANCH_ORDER:
            for entry in m.DATA["branches"][branch]["nodes"]:
                key = f"{branch}.{entry['id']}"
                state, total, done = m.node_state(branch, entry)
                q.node(layer, *self.screen(key), m.STAND_INS[key], state, total, done,
                       kind="keystone" if entry.get("kind") == "keystone" else "node")
        for key in self.sockets:
            if key.startswith("seam."):
                first = key[5:].split("|")[0]
                index = m.BRANCH_ORDER.index(first)
                q.node(layer, *self.screen(key), m.SEAM_ICONS[index], "locked" if index == 0 else "rune", 1, 0, kind="seam")
        for i, branch in enumerate(m.BRANCH_ORDER):
            first = self.screen(f"{branch}.{m.DATA['branches'][branch]['nodes'][0]['id']}")
            m.text(draw, (first[0] + 42, first[1] - 30), r.NAMES[i], 18, anchor="lm")
        m.text(draw, (core[0] + 60, TOP - 96), "Spielername", 24)
        m.text(draw, (core[0] + 60, TOP - 66), "Stufe 14  ·  Natur II  ·  Freie Punkte 6", 18, m.ELEMENT_RAMP[4], bold=False)
        m.text(draw, (24, 20), "Rissgeflecht", 30)
        return layer

    def frame(self, beat: int, halo: bool = True) -> Image.Image:
        soil = self.soil(beat)
        seals = []                   # (socket, glimmer frame or "sealed"); one seal after the other
        for i, key in enumerate(k for k in self.sockets if k.startswith("ancient.")):
            step = (beat + i * 9) % LOOP // SEAL_FRAME_BEATS
            seals.append((key, SEAL_FRAMES[step] if step < len(SEAL_FRAMES) else "sealed"))
        light = self.halo.copy() if halo else np.zeros_like(self.halo)
        if halo:
            for key, part in seals:
                if part != "sealed":
                    x, y = self.sockets[key]
                    light[(self.columns - x) ** 2 + (self.rows - y) ** 2 < 22 ** 2] += np.array(SEAL_LIGHT) * SEAL_LIGHT_SHARE[part]
        page = self.static.copy()
        fade = t.FADE // 2
        below = np.repeat(np.repeat(soil[fade:], 2, axis=0), 2, axis=1)
        page[TOP + t.FADE:] = below
        rgb, alpha = self.roots(beat)
        rgb, alpha = (np.repeat(np.repeat(part, 2, axis=0), 2, axis=1) for part in (rgb, alpha))
        page[TOP:][alpha] = rgb[alpha]
        page[TOP:] += np.repeat(np.repeat(light, 2, axis=0), 2, axis=1)
        picture = Image.fromarray(np.clip(page, 0, 255).astype(np.uint8)).convert("RGBA")
        picture.alpha_composite(self.nodes)
        for key, part in seals:
            m.paste(picture, q.PART[part], *self.screen(key))
        return picture.convert("RGB")


def gif(frames: list, path: Path) -> None:
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=BEAT_MS, loop=0)
    print(path, round(path.stat().st_size / 1e6, 1), "MB")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sample = Sample()
    pages = [sample.frame(beat) for beat in range(LOOP)]
    for name, top in (("schirm1", 0), ("tiefe", DEEP_SCROLL)):
        gif([page.crop((0, top, m.W, top + m.H)) for page in pages], OUT / f"bett_{name}.gif")
        pages[6].crop((0, top, m.W, top + m.H)).save(OUT / f"bett_{name}.png")
    life = pages[6].crop(LIFE_CROP)
    life.resize((life.width * LIFE_ZOOM, life.height * LIFE_ZOOM), Image.NEAREST).save(OUT / "bett_leben_zoom.png")


if __name__ == "__main__":
    main()
