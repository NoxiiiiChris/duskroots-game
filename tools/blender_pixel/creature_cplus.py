"""Look C+ for animated creature layers and their self-modelled effects (plain Python + Pillow).

The binding prop look (props/world_props.py, user 2026-09-27: material colours with hard five-tone ramps,
navy-leaning shadows, warm lights, a texture high-pass, dark inner lines at depth jumps, the navy outline),
animated like the Dämmerkodex post (ui/dusk_codex/post.py): the tone cuts are fixed against the flat-ground
light, so tone areas never flicker between frames and a flat lit surface keeps its colour exactly. User
2026-09-30: the Ancients' attack props wear it ("die Pixelart-Texturierung wie den Duskroot-Stil"); the body may
wear it too (a look variant of the user's choice, character.json "style_variants").

Input per frame: the toon frame and its data pass (blender_render_rig.render_data: R = the toon light input,
G/B = the view depth). Per logical pixel (a supersample block with at least half coverage):
- glow: the exact energy band stays exact; partial coverage thins to 1-px lines, full coverage stays an area
  (like pixelpost.pixelize);
- albedo: the toon colour divided by its light step (character.json "light" steps);
- material: on the body the nearest character.json "cplus" material (`derive`); on an effect the nearest of its
  own fx_bands colours and the terrain texels of the set: an own part leans like a C+ material, a part torn
  from the ground keeps the exact texel colour; dust clouds (character.json fx_ground "dust": rendered in the
  marker colour of fx_bands "band") take the set's dust tone, the mean colour of its top texture (of its side
  texture for the sets listed in "from_side": the soil under a plant cover) brightened by "lighten" with most of
  its colour kept (earth-brown dust on grass, white on snow, sand on desert); an own band may render in a
  marker colour and wear its look colour from character.json "fx_looks" (the Firnhauer's ice, snow and frost
  lie too close to the snow set's texels to tell apart otherwise), and the bands in "fx_soft" are soft like dust
  (its frost cloud and snow powder);
- tone: light / flat-ground light, cut at "cuts" (ground parts at "ground_cuts", so flat ground stays the
  base tone) into deep, shadow, base and light; on the body a texture high-pass moves it one step; lone tone
  steps fold into their neighbours;
- a clearly nearer surface above or beside draws the inner line (line_jump_px, deep_jump_px);
- within foot_px of the ground one tone darker (not ground parts); where a layer meets the ground (ground_px,
  ground parts up to ground_part_px: the cracked ring and a mound's foot are the ground itself) it gets no
  outline, so it stands in the ground;
- dust is soft: no deep tone, no inner lines, no darker foot and no outline of its own, so a cloud never reads as
  a rock;
- the navy outline; an effect layer draws it over the body only where the effect is in front, and takes the
  body's contour where the body is in front of it;
- a body lit from inside (character.json cplus "inner_glow", the Firnhauer's crystals and tusks, user 2026-10-31:
  they keep their structure, as if the light shone from inside outward): each pixel of a numbered crystal (the
  "_glowid" pass, creature_material.inner_glow_ids) takes its tone from the painted facets ("luma" cuts) and from how
  deep it lies inside its crystal ("heart" widths in px), whatever the sun does; the inner lines stay at the
  darkest step of its "ramp", so the crystals stay apart.

    python3 tools/blender_pixel/creature_cplus.py derive <character> [--write]
        -> character.json "cplus" materials + cuts and the "palette" of the creature looks, from the rest pose
"""
from __future__ import annotations

import argparse
import bisect
import colorsys
import json
import math
import sys
from collections import Counter
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]   # manifest paths may be repo-relative; REPO / an absolute path is that path
sys.path.insert(0, str(TOOLS / "props"))
import world_props as cp  # noqa: E402  (C+ ramps and material bases: one look for every prop)
import pixelpost  # noqa: E402
import terrain_sets  # noqa: E402
from creature_reference import palette_from_pixels  # noqa: E402

DEEP, BASE_TONE, LIGHT = 1, 3, 4   # ramp indices: line, deep shadow, shadow, base, light
SOFT_LOWEST = BASE_TONE - 1        # the darkest tone of dust: its shadow
DUST_SATURATION_LOSS = 0.5         # brightening dust by `lighten` 1 would drop its saturation by this share
FX_OWN, FX_GROUND, FX_DUST = "own", "ground", "dust"   # what an effect pixel is made of
DEPTH_EDGE = (0, 255)    # high depth bytes at the ends of the data pass range: the depth is clipped there
REST_CLIP = "stance"     # derive reads the rest pose
STATIC_CLIP = "static"   # ... or, for a figure without a rig yet (the model gate), its static render


class Frame:
    """Everything the post needs to read one character's frames (profile camera, light steps, data encoding)."""

    def __init__(self, char: dict, profile: dict, enc: dict):
        if enc["profile"] != profile["profile"]:
            raise ValueError(f"rendered with profile {enc['profile']}, posted with {profile['profile']}")
        if profile["integer_scale"] != 1:
            raise ValueError(f"{profile['profile']}: the C+ post works on logical = output frames (integer_scale 1)")
        self.band = tuple(char["bands"][char["style"]["energy_band"]])
        self.ss = profile.get("supersample", 1)
        self.m_px = profile["ortho_scale"] / profile["output_width"]
        el = math.radians(profile["camera_elevation_deg"])
        self.cos_el, self.sin_el = math.cos(el), math.sin(el)
        self.cam = profile["camera_distance"]
        self.flat = enc["flat_light"]
        self.light_span, self.near, self.span = enc["light_span"], enc["depth_near_m"], enc["depth_span_m"]
        steps = sorted(char["light"]["steps"])
        self.step_at = [pos for pos, _ in steps]
        # albedo per light step: the toon colour byte divided by the step's multiplier in linear light
        self.inverse = [[_to_srgb(_to_linear(b) / mult) for b in range(256)] for _, mult in steps]

    def albedo(self, rgb: tuple, light: float) -> tuple:
        table = self.inverse[max(0, bisect.bisect_right(self.step_at, light) - 1)]
        return table[rgb[0]], table[rgb[1]], table[rgb[2]]

    def reduce(self, toon_path, data_path, anchor_y: float, ids_path=None) -> dict:
        """Logical pixels of one layer frame: {(x, y): {albedo, light (ratio to the flat ground), depth, height,
        glow (full coverage), glow_any}}; albedo and light are absent on full glow; with `ids_path` (a "_glowid"
        pass) also glow_id, the crystal the pixel shows (0: none)."""
        img = Image.open(toon_path).convert("RGBA")
        box = img.getchannel("A").getbbox()
        if not box:
            return {}
        T, D = img.load(), Image.open(data_path).convert("RGBA").load()
        I = Image.open(ids_path).convert("RGBA").load() if ids_path else None
        ss, w, h = self.ss, img.width // self.ss, img.height // self.ss
        half = ss * ss / 2
        px = {}
        for y in range(box[1] // ss, min(h, -(-box[3] // ss))):
            for x in range(box[0] // ss, min(w, -(-box[2] // ss))):
                # samples covered in both passes (a lone edge sample may miss one of the two renders)
                opaque = [s for s in ((x * ss + i, y * ss + j) for j in range(ss) for i in range(ss))
                          if T[s][3] >= pixelpost.OPAQUE and D[s][3] >= pixelpost.OPAQUE]
                if len(opaque) < half:
                    continue
                if any(D[s][1] in DEPTH_EDGE for s in opaque):
                    raise ValueError(f"{data_path}: view depth outside the data pass range at {(x, y)}")
                depth = min(self.near + (D[s][1] + D[s][2] / 255.0) / 255.0 * self.span for s in opaque)
                rest = [s for s in opaque if T[s][:3] != self.band]
                s_y = (anchor_y - (y + 0.5)) * self.m_px
                info = {"depth": depth, "height": s_y * self.cos_el - (depth - self.cam) * self.sin_el,
                        "glow": not rest, "glow_any": len(rest) < len(opaque)}
                if rest:
                    lights = {s: D[s][0] / 255.0 * self.light_span for s in rest}
                    albedos = {s: self.albedo(T[s][:3], lights[s]) for s in rest}
                    rgb = Counter(albedos[s] for s in rest).most_common(1)[0][0]
                    mine = [lights[s] for s in rest if albedos[s] == rgb]
                    info["albedo"], info["light"] = rgb, sum(mine) / len(mine) / self.flat
                if I:
                    votes = Counter(I[s][0] + 256 * I[s][1] if I[s][2] > 127 and I[s][3] >= pixelpost.OPAQUE else 0
                                    for s in opaque)
                    info["glow_id"] = votes.most_common(1)[0][0]
                px[x, y] = info
        _glow_lines(px)
        return px


def glow_id_image(px: dict, size: tuple[int, int]) -> Image.Image:
    """A body frame's crystal numbers: red the low byte, green the high byte, opaque where a crystal shows."""
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    out = img.load()
    for p, info in px.items():
        number = info.get("glow_id", 0)
        if number:
            out[p] = (number % 256, number // 256, 0, 255)
    return img


def _to_linear(b: int) -> float:
    c = b / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _to_srgb(v: float) -> int:
    v = min(1.0, max(0.0, v))
    c = v * 12.92 if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055
    return round(c * 255)


def _glow_lines(px: dict) -> None:
    """Partly glowing pixels: the 1-px skeleton of the glow mask (spurs pruned, specks dropped) glows, the rest
    keeps its surface; fully glowing pixels stay glowing areas (pixelpost.pixelize)."""
    lit = [p for p, i in px.items() if i["glow_any"]]
    if not lit:
        return
    x0, y0 = min(p[0] for p in lit) - 1, min(p[1] for p in lit) - 1
    w, h = max(p[0] for p in lit) - x0 + 2, max(p[1] for p in lit) - y0 + 2
    mask = [[False] * w for _ in range(h)]
    for x, y in lit:
        mask[y - y0][x - x0] = True
    for x, y in pixelpost.line_pixels(mask, thin=True):
        px[x + x0, y + y0]["glow"] = True


class Look:
    """The C+ materials, ramps and cuts of one character (character.json "cplus")."""

    def __init__(self, char: dict, ground_set: str | None = None):
        cfg = char["cplus"]
        self.cfg = cfg
        self.band = tuple(char["bands"][char["style"]["energy_band"]])
        self.materials = [(tuple(m["key"]), tuple(m["base"])) for m in cfg["materials"]]
        bands = [tuple(c) for k, c in char.get("fx_bands", {}).items() if k != "note"]
        # own band colour -> (look colour, soft): a marker band wears its fx_looks colour
        looks, soft = char.get("fx_looks", {}), set(char.get("fx_soft", []))
        self.own = {tuple(c): (tuple(looks.get(k, c)), k in soft)
                    for k, c in char.get("fx_bands", {}).items() if k != "note"}
        # effect colours: (colour, torn from the ground); an own band wins a tie with a terrain texel
        self.fx_colours = [(c, False) for c in bands] + [(c, True) for c in (
            _terrain_colours(ground_set) if ground_set else []) if c not in bands]
        self.dust = _dust_look(char, ground_set)
        self.outline = tuple(cp.OUTLINE[:3])
        self._ramps: dict = {}
        self._body: dict = {}
        self._fx: dict = {}

    def ramp(self, base: tuple) -> list:
        if base not in self._ramps:
            self._ramps[base] = cp.ramp(base)
        return self._ramps[base]

    def body_base(self, albedo: tuple) -> tuple:
        if albedo not in self._body:
            key = cp.normalised(albedo)
            self._body[albedo] = min(self.materials, key=lambda m: _dist(m[0], key))[1]
        return self._body[albedo]

    def fx_base(self, albedo: tuple) -> tuple[tuple, str]:
        """(ramp base, FX_OWN / FX_GROUND / FX_DUST) of an effect pixel: the nearest own band or terrain texel
        (a terrain texel: torn from the ground; the dust band: a dust cloud)."""
        if albedo not in self._fx:
            colour, torn = min(self.fx_colours, key=lambda c: _dist(c[0], albedo))
            if self.dust and not torn and colour == self.dust[0]:
                self._fx[albedo] = (self.dust[1], FX_DUST)
            elif torn:
                self._fx[albedo] = (colour, FX_GROUND)
            else:
                look, soft = self.own[colour]
                self._fx[albedo] = (cp.material_base(look), FX_DUST if soft else FX_OWN)
        return self._fx[albedo]

    def stylise(self, px: dict, size: tuple[int, int], m_px: float, effect: bool, body: dict | None = None
                ) -> Image.Image:
        """One layer frame in look C+ (see the module notes); body = the body's pixels in this layer's
        coordinates (an effect layer: outline and contour against the body)."""
        cfg = self.cfg
        base, ground, soft, tone = {}, set(), set(), {}
        for p, info in px.items():
            if info["glow"]:
                continue
            if effect:
                base[p], kind = self.fx_base(info["albedo"])
                if kind == FX_GROUND:
                    ground.add(p)
                elif kind == FX_DUST:
                    soft.add(p)
            else:
                base[p] = self.body_base(info["albedo"])
            cuts = cfg["ground_cuts"] if p in ground else cfg["cuts"]
            tone[p] = BASE_TONE + (-2 if info["light"] < cuts[0] else -1 if info["light"] < cuts[1]
                                   else 0 if info["light"] < cuts[2] else 1)
            if p in soft:
                tone[p] = max(SOFT_LOWEST, tone[p])
        if not effect:
            lum = {p: cp.luma(px[p]["albedo"]) for p in tone}
            for (x, y), t in tone.items():
                near = [lum[q] for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if q in lum]
                if near:
                    local = sum(near) / len(near)
                    shift = 1 if lum[x, y] > local + cp.HIGHPASS else -1 if lum[x, y] < local - cp.HIGHPASS else 0
                    tone[x, y] = min(LIGHT, max(DEEP, t + shift))
        folded = cp.fold_lone_steps(tone, base)
        foot = cfg["foot_px"] * m_px
        for p, t in folded.items():
            if p not in ground and p not in soft and px[p]["height"] < foot:
                folded[p] = max(DEEP, t - 1)
        depth = {p: info["depth"] for p, info in px.items()}
        lines = cp.inner_lines(depth, cfg["line_jump_px"] * m_px, cfg["deep_jump_px"] * m_px)
        folded.update((p, t) for p, t in lines.items() if p in folded and p not in soft)
        art = Image.new("RGBA", size, (0, 0, 0, 0))
        out = art.load()
        for p, info in px.items():
            out[p] = (self.band if info["glow"] else self.ramp(base[p])[folded[p]]) + (255,)
        if cfg.get("fire"):
            self._burn(out, px, depth, cfg["line_jump_px"] * m_px)
        if cfg.get("inner_glow") and not effect:
            self._light_from_inside(out, px, depth, lines, cfg["line_jump_px"] * m_px)
        self._outline(out, px, size, m_px, ground, soft, body)
        return art

    def _burn(self, out, px: dict, depth: dict, line: float) -> None:
        """Fire (character.json cplus "fire": the albedo `key` that marks it, how far a colour may lie
        from it, and `heats`: [colour, width in px] from a flame's rim inward, the last one its heart):
        every flame is layered by how deep a pixel lies inside it, whatever the light. A flame's rim is
        where the fire ends and where a nearer flame stands in front of it."""
        cfg = self.cfg["fire"]
        key = tuple(cfg["key"])
        fire = {p for p, info in px.items() if not info["glow"] and _dist(info["albedo"], key) <= cfg["tolerance"]}
        deep, front = {}, []
        for (x, y) in fire:
            near = ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))
            if any(q not in fire or depth[x, y] - depth[q] > line for q in near):
                deep[x, y] = 0
                front.append((x, y))
        while front:
            reached = []
            for (x, y) in front:
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if q in fire and q not in deep:
                        deep[q] = deep[x, y] + 1
                        reached.append(q)
            front = reached
        steps = [tuple(colour) for colour, width in cfg["heats"] for _ in range(width)]
        for p, d in deep.items():
            out[p] = steps[min(d, len(steps) - 1)] + (255,)

    def _light_from_inside(self, out, px: dict, depth: dict, lines: dict, line: float) -> None:
        """Numbered crystals lit from inside (see the module notes): a pixel's step of the "ramp" is its painted
        facet's ("luma" cuts) plus how deep it lies inside its crystal ("heart" widths); a crystal's rim is where
        its number ends and where a nearer surface stands in front of it. Its inner lines stay the darkest step."""
        cfg = self.cfg["inner_glow"]
        ramp = [tuple(c) for c in cfg["ramp"]]
        ids = {p: info["glow_id"] for p, info in px.items() if info.get("glow_id") and not info["glow"]}
        deep, front = {}, []
        for (x, y), own in ids.items():
            near = ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))
            if any(ids.get(q) != own or depth[x, y] - depth[q] > line for q in near):
                deep[x, y] = 0
                front.append((x, y))
        while front:
            reached = []
            for (x, y) in front:
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if ids.get(q) == ids[x, y] and q not in deep:
                        deep[q] = deep[x, y] + 1
                        reached.append(q)
            front = reached
        for p in ids:
            if p in lines:
                out[p] = ramp[0] + (255,)
                continue
            step = bisect.bisect_right(cfg["luma"], cp.luma(px[p]["albedo"]))
            out[p] = ramp[min(len(ramp) - 1, step + bisect.bisect_right(cfg["heart"], deep.get(p, 0)))] + (255,)

    def _outline(self, out, px: dict, size: tuple[int, int], m_px: float, ground: set, soft: set,
                 body: dict | None) -> None:
        w, h = size
        line = self.cfg["line_jump_px"] * m_px
        contact = {p for p, info in px.items()
                   if info["height"] < (self.cfg["ground_part_px"] if p in ground else self.cfg["ground_px"]) * m_px}
        ring: dict = {}
        for (x, y) in px:
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= q[0] < w and 0 <= q[1] < h and q not in px:
                    ring.setdefault(q, []).append((x, y))
        for q, touching in ring.items():
            if all(p in contact for p in touching):
                continue  # where the layer meets the ground it stands in it
            if all(p in soft for p in touching):
                continue  # dust has no contour
            if body and q in body and min(px[p]["depth"] for p in touching) > body[q]["depth"] - line:
                continue  # the body is in front here: the effect hides behind it without a contour
            out[q] = self.outline + (255,)
        if body:  # the body's contour over an effect behind it
            for (x, y), info in px.items():
                for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if q in body and q not in px and body[q]["depth"] < info["depth"] - line:
                        out[x, y] = self.outline + (255,)
                        break


def _dist(a, b) -> int:
    return sum((i - j) ** 2 for i, j in zip(a, b))


def _texels(path: Path) -> list[tuple]:
    """The opaque texels' colours of a terrain texture."""
    return [p[:3] for p in Image.open(path).convert("RGBA").get_flattened_data() if p[3]]


def _dust_look(char: dict, ground_set: str | None) -> tuple[tuple, tuple] | None:
    """(marker band colour, ramp base of the ground set's dust) when the character has dust clouds."""
    dust = char.get("fx_ground", {}).get("dust")
    if not dust or not ground_set:
        return None
    tone = _dust_colour(ground_set, ground_set in dust.get("from_side", []), dust["lighten"])
    return tuple(char["fx_bands"][dust["band"]]), cp.material_base(tone)


def _dust_colour(ground_set: str, side: bool, lighten: float) -> tuple:
    """The dust of a ground: the mean colour of its top texture (side: of its side texture), brightened by
    `lighten` (its value that share of the way to full) with most of its colour kept."""
    top, side_texture = terrain_sets.textures(ground_set)
    texels = _texels(side_texture if side else top)
    h, s, v = colorsys.rgb_to_hsv(*(sum(t[i] for t in texels) / len(texels) / 255.0 for i in range(3)))
    dust = colorsys.hsv_to_rgb(h, s * (1.0 - DUST_SATURATION_LOSS * lighten), v + (1.0 - v) * lighten)
    return tuple(round(c * 255.0) for c in dust)


def _terrain_colours(ground_set: str) -> list[tuple]:
    colours = set()
    for path in terrain_sets.textures(ground_set):
        colours |= set(_texels(path))
    return sorted(colours)


# ------------------------------------------------------------------ derive
def derive(character: str) -> dict:
    """From the rest pose (all directions; the static render of a figure without a rig): the body materials (median cut of the normalised albedo into
    "clusters" materials, base = the median-luma member leaned like a C+ prop material), the body cuts (light
    quantiles at world_props.CUTS, fixed from then on) and, when a look uses the creature post, its palette
    (median cut of the toon frames plus the bands)."""
    path = TOOLS / "characters" / character / "character.json"
    char = json.loads(path.read_text())
    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    raws = REPO / "build" / "sprites" / character / "renders" / "raw"
    raw = raws / REST_CLIP
    if not (raw / "manifest.json").exists() and "rig_setup" not in char:
        raw = raws / STATIC_CLIP   # no rig, no stance clip: the model gate's static render is the rest pose
    man = json.loads((raw / "manifest.json").read_text())
    frame = Frame(char, profile, man["data"])
    albedo, light, toon = [], [], []
    for d, paths in man["frames"].items():
        px = frame.reduce(REPO / paths[0], REPO / man["data"]["frames"][d][0], profile["frame_anchor"][1])
        albedo += [i["albedo"] for i in px.values() if not i["glow"]]
        light += [i["light"] for i in px.values() if not i["glow"]]
        toon += [p[:3] for p in Image.open(REPO / paths[0]).convert("RGBA").get_flattened_data()
                 if p[3] >= pixelpost.OPAQUE and p[:3] != frame.band]
    cfg = char["cplus"]
    strip = Image.new("RGB", (len(albedo), 1))
    strip.putdata([cp.normalised(c) for c in albedo])
    quant = strip.quantize(colors=cfg["clusters"], method=Image.Quantize.MEDIANCUT)
    pal = quant.getpalette()
    members: dict[int, list] = {}
    for c, k in zip(albedo, quant.get_flattened_data()):
        members.setdefault(k, []).append(c)
    materials = []
    for k in sorted(members):
        ms = sorted(members[k], key=cp.luma)
        materials.append({"key": list(pal[k * 3:k * 3 + 3]), "base": list(cp.material_base(ms[len(ms) // 2]))})
    light.sort()
    cuts = [round(light[int(len(light) * q)], 3) for q in cp.CUTS]
    import creature_layers  # here: creature_layers imports this module
    result = {"materials": materials, "cuts": cuts}
    if any(v["post"] == creature_layers.POST_CREATURE for v in creature_layers.looks(char).values()):
        result["palette"] = palette_from_pixels(char, toon, profile["palette_limit"])  # the creature looks' palette
    return result


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("command", choices=["derive"])
    ap.add_argument("character")
    ap.add_argument("--write", action="store_true", help="store the result in character.json")
    a = ap.parse_args()
    result = derive(a.character)
    print(json.dumps({"materials": len(result["materials"]), "cuts": result["cuts"],
                      "palette": len(result.get("palette", []))}))
    if a.write:
        path = TOOLS / "characters" / a.character / "character.json"
        raw = path.read_text()
        char = json.loads(raw)
        char["cplus"]["materials"], char["cplus"]["cuts"] = result["materials"], result["cuts"]
        if "palette" in result:
            char["palette"] = result["palette"]
        path.write_text(json.dumps(char, indent=2, ensure_ascii=raw.isascii()) + "\n")


if __name__ == "__main__":
    main()
