# /// script
# dependencies = ["numpy", "pillow"]
# ///
"""Animation sample of the Riftweave's lively bed, at the real size, as GIFs (review material).

Usage: uv run bed_sample.py <worktree> <out dir> <parts T1 dir> <world capture> <roots dir> <bed dir>

Everything moves in steps at the world's 100 ms beat. What is shown, and how the game would do it:
- the pulse in grown veins and the glow beside them: in the one vein shader;
- the roots' sway (two takes: side rootlets only, or the main roots too): a shift of a texel
  in the same shader;
- breathing stones, twinkling crystals, drifting spores, a beetle: small sprites from one
  texture, switched by script (stand-ins drawn by code here);
- the sealed sockets' glimmer: frames of the socket's part (a brightened stand-in here);
- with `halo`: drawn, stepped light discs laid additively over bed and roots.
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
MAIN_STILL = 24                 # texels round a socket in which a main root does not move
MAIN_WAVE = (0, 1, 1, 0, 0, -1, -1, 0)
MAIN_BAND, MAIN_BEATS = 12, 5   # rows that move together, beats a step holds
STONES, STONE_BEATS, STONE_GAIN = 16, 12, 1.22
CRYSTAL_GAIN = (2.6, 1.7)
SPORES = 14
HALO_STEPS = ((26, 0.07), (18, 0.07), (11, 0.08))   # radius in texels, share of the light's colour added
SEAL_GLIMMER = (1.0, 1.0, 1.0, 1.0, 1.0, 1.25, 1.55, 1.25)
SEAL_LIGHT = (70, 110, 190)
DEEP_SCROLL = 310               # screen pixels the view moves down for the stop at the deep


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
        ys, xs = np.mgrid[0:self.height, 0:self.width]
        near = np.zeros(wood.shape, dtype=bool)
        for x, y in self.sockets.values():
            near |= (xs - x) ** 2 + (ys - y) ** 2 < MAIN_STILL ** 2
        main = wood & ~near & (distance < ROOTLET_FROM)
        self.main = main | np.roll(main, 1, axis=1) | np.roll(main, -1, axis=1)
        self.columns, self.rows = xs, ys

    def roots(self, beat: int, main_sway: bool) -> tuple:
        rgb = self.art[..., :3].astype(np.float32).copy()
        alpha = self.art[..., 3] > 0
        glow = np.array(m.ELEMENT_RAMP[2], dtype=np.float32)
        rgb[self.lit_rim] = rgb[self.lit_rim] * (1 - GLOW_SHARE) + glow * GLOW_SHARE
        rgb[self.lit_vein] = m.ELEMENT_RAMP[4]
        pulse = self.lit_vein & (((self.along - beat * PULSE_SPEED) % PULSE_GAP) < PULSE_LEN)
        rgb[pulse] = (244, 250, 226)
        phase = (self.columns // 48 * 7 + beat) % LOOP
        shift = np.where(self.rootlet, np.array(ROOTLET_SWAY)[phase], 0)
        if main_sway:
            wave = np.array(MAIN_WAVE)[(self.rows // MAIN_BAND + beat // MAIN_BEATS) % len(MAIN_WAVE)]
            shift = np.where(self.main, wave, shift)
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
            if step < 2 * len(CRYSTAL_GAIN):
                ys, xs = zip(*cells)
                bed[ys, xs] *= CRYSTAL_GAIN[step // 2]
        for x, y, phase in self.spores:
            step = (beat + phase) % LOOP
            sx, sy = x + (step // 8) % 2, y - step // 3
            if step < LOOP - 6:      # a spore fades out before it starts again
                bed[sy, sx] = bed[sy, sx] * 1.2 + (46, 44, 34)
        bx, by = 190 + beat // 2, self.lines[0] - 5      # the beetle walks the first layer line
        bed[by:by + 2, bx:bx + 3] = (22, 14, 12)
        bed[by, bx + 2] = (70, 48, 30)
        bed[by + 2, bx + (beat // 2) % 2] = (22, 14, 12)
        bed[by + 2, bx + 2 - (beat // 2) % 2] = (22, 14, 12)
        return bed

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

    def frame(self, beat: int, main_sway: bool, halo: bool) -> Image.Image:
        soil = self.soil(beat)
        seals = [(key, SEAL_GLIMMER[(beat + i * 9) % LOOP % len(SEAL_GLIMMER)] if (beat + i * 9) % LOOP < len(SEAL_GLIMMER) else 1.0)
                 for i, key in enumerate(k for k in self.sockets if k.startswith("ancient."))]
        light = self.halo.copy() if halo else np.zeros_like(self.halo)
        if halo:
            for key, gain in seals:
                if gain > 1.0:
                    x, y = self.sockets[key]
                    light[(self.columns - x) ** 2 + (self.rows - y) ** 2 < 22 ** 2] += np.array(SEAL_LIGHT) * (gain - 1.0) * 0.35
        page = self.static.copy()
        fade = t.FADE // 2
        below = np.repeat(np.repeat(soil[fade:], 2, axis=0), 2, axis=1)
        page[TOP + t.FADE:] = below
        rgb, alpha = self.roots(beat, main_sway)
        rgb, alpha = (np.repeat(np.repeat(part, 2, axis=0), 2, axis=1) for part in (rgb, alpha))
        page[TOP:][alpha] = rgb[alpha]
        page[TOP:] += np.repeat(np.repeat(light, 2, axis=0), 2, axis=1)
        picture = Image.fromarray(np.clip(page, 0, 255).astype(np.uint8)).convert("RGBA")
        picture.alpha_composite(self.nodes)
        for key, gain in seals:
            part = q.PART["sealed"]
            if gain > 1.0:
                part = Image.merge("RGBA", [band.point(lambda v, g=gain: min(255, int(v * g))) for band in part.split()[:3]] + [part.getchannel("A")])
            m.paste(picture, part, *self.screen(key))
        return picture.convert("RGB")


def gif(frames: list, path: Path) -> None:
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=BEAT_MS, loop=0)
    print(path, round(path.stat().st_size / 1e6, 1), "MB")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sample = Sample()
    for main_sway, sway_name in ((False, "wuerzelchen"), (True, "hauptwurzeln")):
        for halo, halo_name in ((False, "ohne_lichthof"), (True, "mit_lichthof")):
            pages = [sample.frame(beat, main_sway, halo) for beat in range(LOOP)]
            name = f"{sway_name}_{halo_name}"
            gif([page.crop((0, 0, m.W, m.H)) for page in pages], OUT / f"bett_schirm1_{name}.gif")
            pages[6].crop((0, 0, m.W, m.H)).save(OUT / f"bett_schirm1_{name}.png")
            if not main_sway and halo:
                gif([page.crop((0, DEEP_SCROLL, m.W, DEEP_SCROLL + m.H)) for page in pages], OUT / f"bett_tiefe_{name}.gif")
                pages[6].crop((0, DEEP_SCROLL, m.W, DEEP_SCROLL + m.H)).save(OUT / f"bett_tiefe_{name}.png")


if __name__ == "__main__":
    main()
