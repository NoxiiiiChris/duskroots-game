"""The colour morphs of the Duskroot fish kinds (user 2026-10-23: 2-3 per kind from real colour variants;
third round: each kind carries one element, its morphs stay colour variants within it).

Every morph starts from a real variant of its species (`source`) and turns it into the kind's element: the
brown trout's red spots become embers, the perch's bars slate, the pike's beans hoar frost, the rudd's red
fins poppy petals with the poppy's black base. Colours are flat sRGB tones the C+ post lights into five-tone
ramps; the growths of `duskroot.py` take their tones from `growths`. Only kinds whose element glows (flame,
frost, sun, moon, star) have a "glow" tone, in their element's glow colour (game ElementMatrix.PALETTES).
Marking sizes are shares of SL chosen for the sprite: at the player's density (0.0177 m per px) a 35 cm fish
is about 17 px from snout to caudal base, a 1.4 m one about 60 px, so a mark is at least a pixel wide.
"""
from __future__ import annotations

from looks import Band, Bars, Dots, FinLook, Lines, Morph, Mottle, Patches, Scales, Spots, Zones

# The glow colour of each glowing element (game/scripts/entities/element_matrix.gd PALETTES "glow").
GLOW = {"flame": (255, 171, 110), "frost": (189, 240, 255), "sun": (255, 217, 120), "moon": (228, 230, 255),
        "star": (242, 228, 255)}


def _plain(membrane: str, **kw) -> dict:
    return {"*": FinLook(membrane, **kw)}


# ---------------------------------------------------------------- Glutforelle (trout, flame)
def trout() -> list[Morph]:
    glow = GLOW["flame"]
    slag = Morph(
        "slag", "Schlacke", source="brown trout (Salmo trutta fario): its red spots with pale halos become "
        "embers in a crust, the olive back basalt, the golden flank ash-brown",
        colours={"back": (40, 34, 38), "flank": (98, 72, 58), "belly": (176, 124, 88), "glow": glow,
                 "crust": (58, 48, 50), "black": (24, 20, 24), "fin": (72, 48, 42), "iris": (200, 120, 70),
                 "pupil": (16, 14, 18)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.4), (1.0, 0.25)], [(0.0, -0.45), (1.0, -0.55)]),
              Spots("black", 0.026, 0.09, 0.1, 0.7, 0.3, 0.9, share=0.45, seed=11),
              Spots("glow", 0.028, 0.1, 0.25, 0.9, -0.3, 0.3, share=0.6, seed=12, halo="crust", halo_width=0.02),
              Lines(gill="black", mouth="black")],
        fins={"*": FinLook("fin", rim="glow", rim_width=0.14), "adipose": FinLook("glow")},
        growths={"slag": "crust", "slag_side": "crust"}, iris="iris", pupil="pupil", glow=("glow",))
    spark = Morph(
        "spark", "Funkenband", source="rainbow trout (Oncorhynchus mykiss): the pink lateral band glows as a "
        "seam of embers on an ash-silver flank, the fine black spots stay on back and tail",
        colours={"back": (52, 56, 62), "flank": (162, 156, 150), "belly": (226, 220, 210), "glow": glow,
                 "crust": (70, 62, 64), "black": (30, 28, 32), "fin": (120, 112, 108), "iris": (210, 150, 100),
                 "pupil": (16, 14, 18)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.42), (1.0, 0.32)], [(0.0, -0.45), (1.0, -0.55)]),
              Band("glow", [(0.0, 0.0), (0.4, -0.02), (1.0, 0.05)], 0.22, 0.16, 0.98),
              Spots("black", 0.024, 0.08, 0.14, 1.0, 0.25, 0.95, share=0.55, seed=21),
              Lines(gill="crust", mouth="crust")],
        fins={"*": FinLook("fin"), "caudal": FinLook("fin", spots="black", spot_grid=(4, 2)),
              "dorsal": FinLook("fin", spots="black", spot_grid=(3, 2))},
        growths={"slag": "crust", "slag_side": "crust"}, iris="iris", pupil="pupil", glow=("glow",))
    gold = Morph(
        "goldglow", "Goldglut", source="golden trout (O. m. aguabonita): golden flanks with dark parr marks, "
        "a red belly; its white fin tips glow as embers",
        colours={"back": (120, 92, 46), "flank": (230, 172, 70), "belly": (200, 82, 50), "parr": (92, 66, 40),
                 "glow": glow, "crust": (84, 62, 44), "black": (36, 30, 26), "fin": (214, 128, 62),
                 "iris": (220, 170, 80), "pupil": (16, 14, 18)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.5), (1.0, 0.35)], [(0.0, -0.5), (1.0, -0.6)]),
              Bars("parr", [0.3, 0.42, 0.54, 0.66, 0.78, 0.9], 0.05, 0.3, -0.25, taper=0.85),
              Lines(gill="crust", mouth="crust")],
        fins={"*": FinLook("fin"), "dorsal": FinLook("fin", rim="glow", rim_width=0.22),
              "anal": FinLook("fin", rim="glow", rim_width=0.22), "pelvic": FinLook("fin", lead="glow")},
        growths={"slag": "crust", "slag_side": "crust"}, iris="iris", pupil="pupil", glow=("glow",))
    return [slag, spark, gold]


# ---------------------------------------------------------------- Schieferbarsch (perch, earth)
BARS = [0.36, 0.47, 0.57, 0.67, 0.78, 0.88]


def perch() -> list[Morph]:
    slate = Morph(
        "slate", "Schiefer", source="European perch (Perca fluviatilis): the dark bars become slate layers, the "
        "spiny dorsal flint, its black blotch stays; the orange lower fins rust",
        colours={"back": (58, 72, 60), "flank": (128, 140, 106), "belly": (220, 216, 196), "bar": (40, 46, 46),
                 "plate": (92, 100, 96), "flint": (62, 64, 74), "fin_grey": (118, 122, 112), "black": (24, 24, 28),
                 "rust": (194, 92, 52), "iris": (230, 160, 60), "pupil": (16, 14, 18)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.5), (1.0, 0.4)], [(0.0, -0.4), (1.0, -0.5)]),
              Bars("bar", BARS, 0.07, 1.0, -0.45, taper=0.3, lean=0.03),
              Lines(gill="bar", mouth="bar")],
        fins={"*": FinLook("fin_grey"), "dorsal_spiny": FinLook("fin_grey", ray="flint", blotch="black"),
              "pelvic": FinLook("rust"), "anal": FinLook("rust"), "caudal": FinLook("fin_grey", base="rust")},
        growths={"slate": "plate"}, iris="iris", pupil="pupil")
    sandstone = Morph(
        "sandstone", "Sandstein", source="the golden (xanthic) perch: sandstone body with ochre layers, red "
        "sandstone plates, deep orange fins",
        colours={"back": (160, 112, 66), "flank": (214, 170, 104), "belly": (240, 226, 196), "bar": (136, 92, 56),
                 "plate": (186, 124, 84), "flint": (110, 80, 60), "fin": (220, 168, 96), "black": (60, 40, 32),
                 "rust": (224, 110, 52), "iris": (236, 176, 60), "pupil": (16, 14, 18)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.5), (1.0, 0.4)], [(0.0, -0.4), (1.0, -0.5)]),
              Bars("bar", BARS, 0.06, 0.95, -0.35, taper=0.3, lean=0.03),
              Lines(gill="bar", mouth="bar")],
        fins={"*": FinLook("fin"), "dorsal_spiny": FinLook("fin", ray="flint", blotch="black"),
              "pelvic": FinLook("rust"), "anal": FinLook("rust"), "caudal": FinLook("fin", base="rust")},
        growths={"slate": "plate"}, iris="iris", pupil="pupil")
    return [slate, sandstone]


# ---------------------------------------------------------------- Frosthecht (pike, frost)
def pike() -> list[Morph]:
    glow = GLOW["frost"]
    fins = {"*": FinLook("fin", ray="ice_dark", rim="ice", rim_width=0.28)}
    common = {"back": (60, 84, 108), "flank": (146, 180, 196), "belly": (226, 236, 242), "fin": (150, 186, 208),
              "ice": (214, 240, 252), "ice_dark": (96, 136, 168), "glow": glow, "iris": (200, 230, 244),
              "pupil": (16, 20, 30), "gill": (54, 74, 96)}
    rime = Morph(
        "rime", "Raureif", source="pike (Esox lucius): its rows of pale bean spots become hoar frost on a "
        "blue-grey flank; the crest's crystals glow",
        colours={**common, "bean": (230, 246, 252)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.55), (1.0, 0.45)], [(0.0, -0.45), (1.0, -0.5)]),
              Spots("bean", 0.012, 0.034, 0.3, 0.98, -0.45, 0.6, share=0.75, seed=41, stretch=1.9),
              Lines(gill="gill", mouth="gill")],
        fins=fins, growths={"crystal": "glow", "crystal_side": "ice"}, iris="iris", pupil="pupil", glow=("glow",))
    banded = Morph(
        "banded", "Eisband", source="the barred pike pattern: pale oblique bars of ice on the flank",
        colours={**common, "bar": (210, 232, 244)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.55), (1.0, 0.45)], [(0.0, -0.45), (1.0, -0.5)]),
              Bars("bar", [0.32 + 0.045 * i for i in range(15)], 0.016, 0.55, -0.45, taper=1.0, lean=0.03),
              Lines(gill="gill", mouth="gill")],
        fins=fins, growths={"crystal": "glow", "crystal_side": "ice"}, iris="iris", pupil="pupil", glow=("glow",))
    glacier = Morph(
        "glacier", "Gletscher", source="the silver pike mutation: one glacier blue-grey without spots, a darker "
        "back, the crest's crystals glow",
        colours={**common, "back": (52, 70, 90), "flank": (118, 148, 170), "belly": (204, 222, 232),
                 "faint": (150, 178, 196)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.5), (1.0, 0.4)], [(0.0, -0.45), (1.0, -0.5)]),
              Spots("faint", 0.011, 0.05, 0.4, 0.95, -0.3, 0.45, share=0.35, seed=43, stretch=1.8),
              Lines(gill="gill", mouth="gill")],
        fins=fins, growths={"crystal": "glow", "crystal_side": "ice"}, iris="iris", pupil="pupil", glow=("glow",))
    return [rime, banded, glacier]


# ---------------------------------------------------------------- Moosrücken (carp, nature)
def carp() -> list[Morph]:
    moss = {"moss": "moss", "moss_side": "moss_dark", "sprout": "sprout"}
    mossy = {"moss": (96, 140, 70), "moss_dark": (64, 104, 58), "sprout": (156, 196, 92)}
    wild = Morph(
        "moss", "Moos", source="wild carp (Cyprinus carpio): the dark bronze back grown over with moss, "
        "golden-bronze flanks, reddish lower fins",
        colours={"back": (62, 70, 46), "flank": (170, 140, 76), "belly": (224, 204, 148), "fin": (100, 98, 70),
                 "fin_red": (184, 112, 66), "barbel": (190, 162, 108), "iris": (206, 168, 80), "pupil": (16, 14, 18),
                 "gill": (80, 72, 44), **mossy},
        body=[Zones("back", "flank", "belly", [(0.0, 0.55), (1.0, 0.4)], [(0.0, -0.4), (1.0, -0.5)]),
              Lines(gill="gill", mouth="gill")],
        fins={"*": FinLook("fin"), "pelvic": FinLook("fin_red"), "anal": FinLook("fin_red"),
              "pectoral": FinLook("fin_red")},
        growths=moss, iris="iris", pupil="pupil", barbel="barbel")
    mirror = Morph(
        "mirror", "Steinspiegel", source="mirror carp: its few large scales are flat river stones set into "
        "leathery skin, moss between them",
        colours={"back": (64, 70, 54), "flank": (128, 116, 78), "belly": (214, 194, 142), "scale": (156, 154, 142),
                 "scale_rim": (70, 72, 70), "fin": (100, 96, 70), "fin_red": (176, 108, 66), "barbel": (186, 158, 106),
                 "iris": (206, 168, 80), "pupil": (16, 14, 18), "gill": (72, 66, 46), **mossy},
        body=[Zones("back", "flank", "belly", [(0.0, 0.55), (1.0, 0.4)], [(0.0, -0.4), (1.0, -0.5)]),
              Scales("scale", "scale_rim", [(0.78, 0.36, 0.78, 6), (0.05, 0.4, 0.62, 3), (-0.05, 0.75, 0.95, 2)],
                     0.032, rim_width=0.3),
              Lines(gill="gill", mouth="gill")],
        fins={"*": FinLook("fin"), "pelvic": FinLook("fin_red"), "anal": FinLook("fin_red"),
              "pectoral": FinLook("fin_red")},
        growths=moss, iris="iris", pupil="pupil", barbel="barbel")
    autumn = Morph(
        "autumn", "Herbstkoi", source="koi Kohaku: white with red patches over the back; the patches autumn "
        "red like fallen leaves, the moss a pale spring green",
        colours={"white": (238, 232, 220), "red": (198, 62, 40), "fin": (230, 224, 214), "barbel": (224, 208, 192),
                 "iris": (60, 54, 60), "pupil": (16, 14, 18), "gill": (212, 196, 190),
                 "moss": (132, 168, 88), "moss_dark": (98, 136, 74), "sprout": (176, 206, 104)},
        body=[Zones("white", "white", "white"),
              Patches("red", [(0.1, 90.0, 0.07, 38.0), (0.36, 80.0, 0.12, 62.0), (0.42, 120.0, 0.08, 44.0),
                              (0.62, 96.0, 0.09, 58.0), (0.84, 76.0, 0.07, 40.0)]),
              Lines(gill="gill")],
        fins=_plain("fin"), growths=moss, iris="iris", pupil="pupil", barbel="barbel")
    gold = Morph(
        "goldleaf", "Goldlaub", source="koi Yamabuki Ogon: one golden yellow like autumn leaves, the edges of "
        "the fins paler",
        colours={"gold": (234, 190, 70), "gold_dark": (200, 152, 52), "belly": (244, 218, 128), "fin": (238, 200, 96),
                 "fin_edge": (246, 226, 164), "barbel": (232, 200, 118), "iris": (80, 64, 40), "pupil": (16, 14, 18),
                 "gill": (198, 152, 54), **mossy},
        body=[Zones("gold_dark", "gold", "belly", [(0.0, 0.75), (1.0, 0.65)], [(0.0, -0.5), (1.0, -0.6)]),
              Lines(gill="gill")],
        fins=_plain("fin", rim="fin_edge"), growths=moss, iris="iris", pupil="pupil", barbel="barbel")
    return [wild, mirror, autumn, gold]


# ---------------------------------------------------------------- Nebelwels (wels, water)
# water veins: two thin wavy lines along the flank (the Ruinenkrebs' water veins, here without glow)
VEINS = [Band("vein", [(0.12, 0.25), (0.25, 0.32), (0.4, 0.22), (0.55, 0.3), (0.7, 0.2), (0.85, 0.26)], 0.07, 0.12, 0.9),
         Band("vein", [(0.2, -0.1), (0.35, -0.02), (0.5, -0.12), (0.65, -0.04), (0.8, -0.12), (0.95, -0.05)], 0.07, 0.2, 0.97)]


def wels() -> list[Morph]:
    deep = Morph(
        "deep", "Tiefe", source="wels catfish (Silurus glanis): the dark marbling in deep teal, pale water "
        "veins along the flank, the long fins fraying into mist",
        colours={"dark": (32, 50, 56), "mid": (56, 86, 90), "light": (98, 132, 130), "belly": (196, 212, 208),
                 "vein": (126, 196, 204), "fin": (46, 70, 76), "mist": (190, 216, 220), "barbel": (44, 62, 66),
                 "iris": (140, 170, 160), "pupil": (16, 14, 18), "gill": (28, 42, 48)},
        body=[Mottle(["dark", "mid", "light"], 0.05, seed=51, back_bias=0.55),
              Zones("dark", None, "belly", [(0.0, 0.8), (1.0, 0.7)], [(0.0, -0.55), (1.0, -0.65)]),
              *VEINS, Lines(gill="gill", mouth="gill")],
        fins=_plain("fin", rim="mist", rim_width=0.3), iris="iris", pupil="pupil", barbel="barbel")
    mist = Morph(
        "mist", "Nebel", source="the leucistic wels: pale mist-grey with a faint marbling, blue veins, white "
        "mist on the fins, dark eyes",
        colours={"dark": (150, 168, 170), "mid": (190, 202, 200), "light": (218, 226, 222), "belly": (238, 242, 238),
                 "vein": (130, 176, 196), "fin": (196, 210, 212), "mist": (244, 248, 248), "barbel": (196, 206, 206),
                 "iris": (60, 60, 70), "pupil": (16, 14, 18), "gill": (150, 160, 166)},
        body=[Mottle(["dark", "mid", "light"], 0.05, seed=52, back_bias=0.45),
              Zones("dark", None, "belly", [(0.0, 0.85), (1.0, 0.8)], [(0.0, -0.55), (1.0, -0.65)]),
              *VEINS, Lines(gill="gill", mouth="gill")],
        fins=_plain("fin", rim="mist", rim_width=0.3), iris="iris", pupil="pupil", barbel="barbel")
    return [deep, mist]


# ---------------------------------------------------------------- Sonnensegel (grayling, sun)
def grayling() -> list[Morph]:
    glow = GLOW["sun"]
    dusk = Morph(
        "dusk", "Abendrot", source="spawning male grayling (Thymallus thymallus): the violet sail with dark "
        "spot rows and a red margin, here a sunset fan whose margin glows",
        colours={"back": (64, 64, 104), "flank": (164, 138, 156), "belly": (236, 226, 226), "black": (30, 28, 40),
                 "sail": (122, 62, 98), "sail_spot": (54, 36, 64), "glow": glow, "ray": (214, 150, 86),
                 "fin": (136, 108, 124), "pelvic": (160, 76, 104), "iris": (220, 190, 140), "pupil": (16, 14, 18),
                 "gill": (60, 60, 92)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.45), (1.0, 0.35)], [(0.0, -0.4), (1.0, -0.5)]),
              Spots("black", 0.024, 0.07, 0.18, 0.42, -0.1, 0.5, share=0.5, seed=61),
              Lines(gill="gill", mouth="gill")],
        fins={"*": FinLook("fin"), "dorsal": FinLook("sail", rim="glow", rim_width=0.2, spots="sail_spot",
                                                     spot_grid=(7, 3), spot_size=0.24, ray="ray"),
              "pelvic": FinLook("pelvic", ray="sail_spot")},
        iris="iris", pupil="pupil", glow=("glow",))
    noon = Morph(
        "noon", "Mittag", source="the grayling outside spawning: silver-gold flank, the sail gold with dark "
        "spot rows and a glowing margin",
        colours={"back": (96, 100, 88), "flank": (204, 198, 170), "belly": (240, 238, 228), "black": (36, 34, 34),
                 "sail": (206, 166, 92), "sail_spot": (110, 84, 50), "glow": glow, "ray": (236, 200, 120),
                 "fin": (170, 160, 130), "iris": (214, 196, 150), "pupil": (16, 14, 18), "gill": (84, 88, 78)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.45), (1.0, 0.35)], [(0.0, -0.4), (1.0, -0.5)]),
              Spots("black", 0.022, 0.08, 0.18, 0.4, -0.1, 0.5, share=0.4, seed=62),
              Lines(gill="gill", mouth="gill")],
        fins={"*": FinLook("fin"), "dorsal": FinLook("sail", rim="glow", rim_width=0.16, spots="sail_spot",
                                                     spot_grid=(7, 3), spot_size=0.2, ray="ray")},
        iris="iris", pupil="pupil", glow=("glow",))
    return [dusk, noon]


# ---------------------------------------------------------------- Mohnfeder (rudd, nature)
def rudd() -> list[Morph]:
    petals = {"*": FinLook("poppy", base="poppy_base"), "dorsal": FinLook("fin"), "pectoral": FinLook("fin")}
    wild = Morph(
        "poppy", "Mohn", source="rudd (Scardinius erythrophthalmus): its blood-red fins cut into poppy petals "
        "with the poppy's black base, on an olive and brass body",
        colours={"back": (84, 92, 60), "flank": (204, 190, 140), "belly": (242, 238, 226), "poppy": (214, 44, 36),
                 "poppy_base": (40, 30, 34), "fin": (150, 92, 64), "iris": (226, 170, 60), "pupil": (16, 14, 18),
                 "gill": (110, 104, 70)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.45), (1.0, 0.35)], [(0.0, -0.35), (1.0, -0.45)]),
              Lines(gill="gill")],
        fins=petals, iris="iris", pupil="pupil")
    gold = Morph(
        "goldpoppy", "Goldmohn", source="the golden rudd: a golden-orange body under the same poppy fins",
        colours={"back": (204, 122, 50), "flank": (238, 166, 66), "belly": (248, 214, 150), "poppy": (206, 36, 34),
                 "poppy_base": (44, 28, 30), "fin": (220, 92, 48), "iris": (232, 170, 70), "pupil": (16, 14, 18),
                 "gill": (196, 118, 50)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.5), (1.0, 0.4)], [(0.0, -0.35), (1.0, -0.45)]),
              Lines(gill="gill")],
        fins=petals, iris="iris", pupil="pupil")
    return [wild, gold]


# ---------------------------------------------------------------- Mondsteinstör (sturgeon, moon)
def sturgeon() -> list[Morph]:
    glow = GLOW["moon"]
    night = Morph(
        "night", "Nacht", source="sterlet (Acipenser ruthenus): grey-brown turned night blue, the whitish "
        "scutes moonstone, the back row glowing",
        colours={"back": (56, 60, 82), "flank": (116, 120, 140), "belly": (212, 212, 220), "snout": (150, 152, 170),
                 "fin": (70, 72, 92), "fin_edge": (184, 186, 206), "stone": (206, 210, 232), "glow": glow,
                 "barbel": (196, 196, 210), "iris": (190, 192, 214), "pupil": (16, 14, 18), "gill": (46, 48, 68)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.45), (1.0, 0.35)], [(0.0, -0.3), (1.0, -0.4)]),
              Patches("snout", [(0.0, 90.0, 0.11, 70.0), (0.0, 270.0, 0.11, 70.0)]),
              Lines(gill="gill")],
        fins=_plain("fin", rim="fin_edge", rim_width=0.15),
        growths={"scute_dorsal": "glow", "scute_lateral": "stone", "scute_ventral": "stone"},
        iris="iris", pupil="pupil", barbel="barbel", glow=("glow",))
    pale = Morph(
        "pale", "Mondbleich", source="the albino sterlet: creamy pink-white, pearl scutes, red eyes; the back "
        "row glows",
        colours={"back": (226, 212, 206), "flank": (238, 228, 222), "belly": (248, 242, 236), "fin": (228, 190, 184),
                 "fin_edge": (240, 216, 210), "stone": (246, 244, 250), "glow": glow, "barbel": (236, 204, 198),
                 "iris": (206, 90, 92), "pupil": (150, 40, 50), "gill": (220, 176, 172)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.45), (1.0, 0.35)], [(0.0, -0.3), (1.0, -0.4)]),
              Lines(gill="gill")],
        fins=_plain("fin", rim="fin_edge", rim_width=0.15),
        growths={"scute_dorsal": "glow", "scute_lateral": "stone", "scute_ventral": "stone"},
        iris="iris", pupil="pupil", barbel="barbel", glow=("glow",))
    return [night, pale]


# ---------------------------------------------------------------- Kieselgroppe (bullhead, earth)
def bullhead() -> list[Morph]:
    brook = Morph(
        "brook", "Bachkiesel", source="bullhead (Cottus gobio): brown mottling with dark saddles, banded fins, "
        "a dark first dorsal with a pale rim; river pebbles bedded into head and back",
        colours={"dark": (52, 42, 32), "mid": (108, 86, 58), "light": (156, 132, 92), "belly": (220, 210, 186),
                 "fin": (150, 126, 90), "band": (62, 50, 38), "rim": (206, 160, 92), "pebble": (158, 150, 134),
                 "pebble_dark": (118, 112, 102), "iris": (196, 164, 100), "pupil": (16, 14, 18), "gill": (60, 48, 36)},
        body=[Mottle(["dark", "mid", "light"], 0.07, seed=71, back_bias=0.6, saddles=[0.42, 0.6, 0.78], saddle_width=0.05),
              Zones(None, None, "belly", [(0.0, 2.0), (1.0, 2.0)], [(0.0, -0.45), (1.0, -0.55)]),
              Lines(gill="gill")],
        fins={"*": FinLook("fin", bands="band", band_at=(0.35, 0.7), band_width=0.16),
              "dorsal_spiny": FinLook("dark", rim="rim", rim_width=0.25)},
        growths={"pebble": "pebble_dark", "pebble_top": "pebble"}, iris="iris", pupil="pupil")
    gravel = Morph(
        "gravel", "Kies", source="bullheads of pale gravel beds: grey-beige mottling, grey saddles, pale "
        "pebbles",
        colours={"dark": (88, 86, 82), "mid": (130, 126, 116), "light": (176, 170, 152), "belly": (226, 222, 208),
                 "fin": (166, 160, 144), "band": (96, 92, 86), "rim": (214, 206, 180), "pebble": (204, 198, 186),
                 "pebble_dark": (160, 156, 148), "iris": (186, 176, 150), "pupil": (16, 14, 18), "gill": (90, 88, 82)},
        body=[Mottle(["dark", "mid", "light"], 0.07, seed=72, back_bias=0.55, saddles=[0.42, 0.6, 0.78], saddle_width=0.045),
              Zones(None, None, "belly", [(0.0, 2.0), (1.0, 2.0)], [(0.0, -0.45), (1.0, -0.55)]),
              Lines(gill="gill")],
        fins={"*": FinLook("fin", bands="band", band_at=(0.35, 0.7), band_width=0.16),
              "dorsal_spiny": FinLook("dark", rim="rim", rim_width=0.25)},
        growths={"pebble": "pebble_dark", "pebble_top": "pebble"}, iris="iris", pupil="pupil")
    return [brook, gravel]


# ---------------------------------------------------------------- Kristallsalmler (cave tetra, frost)
# where the eyes were: skin grown over the orbits (species.CAVE_TETRA eye_s, eye_theta), crystals out of it
ORBITS = Patches("orbit", [(0.09, 36.0, 0.022, 16.0), (0.09, 144.0, 0.022, 16.0)])


def cave_tetra() -> list[Morph]:
    glow = GLOW["frost"]
    pink = Morph(
        "rose", "Rosenquarz", source="blind cave tetra (Astyanax mexicanus, cave form): no eyes, no pigment, "
        "pink where the blood shows, red gills; crystals grow where its eyes were and glow",
        colours={"body": (236, 202, 196), "gill": (218, 132, 134), "belly": (244, 222, 214), "fin": (242, 230, 226),
                 "orbit": (214, 176, 176), "quartz": (240, 196, 214), "glow": glow},
        body=[Zones("body", "body", "belly", [(0.0, 2.0), (1.0, 2.0)], [(0.0, -0.4), (1.0, -0.5)]),
              Lines(gill="gill", gill_width=0.02), ORBITS],
        fins=_plain("fin"), growths={"crystal_eye": "glow", "crystal_crown": "quartz"},
        iris="orbit", pupil="orbit", glow=("glow",))
    pearl = Morph(
        "pearl", "Perlquarz", source="paler cave tetras of cold pools: pearl white, faint pink gills, clear "
        "crystals",
        colours={"body": (240, 236, 226), "gill": (230, 186, 184), "belly": (248, 246, 240), "fin": (246, 244, 238),
                 "orbit": (222, 214, 206), "quartz": (220, 234, 242), "glow": glow},
        body=[Zones("body", "body", "belly", [(0.0, 2.0), (1.0, 2.0)], [(0.0, -0.4), (1.0, -0.5)]),
              Lines(gill="gill", gill_width=0.02), ORBITS],
        fins=_plain("fin"), growths={"crystal_eye": "glow", "crystal_crown": "quartz"},
        iris="orbit", pupil="orbit", glow=("glow",))
    return [pink, pearl]


# ---------------------------------------------------------------- Tropfsteinschmerle (cave loach, earth)
def cave_loach() -> list[Morph]:
    rose = Morph(
        "rose", "Rosensinter", source="Danube cave loach (Barbatula, found 2015): pale with a rose tint, "
        "reduced eyes, long barbels; knobs of dripstone along the back",
        colours={"body": (232, 196, 186), "back": (222, 180, 170), "belly": (242, 222, 214), "gill": (214, 140, 138),
                 "fin": (238, 214, 206), "barbel": (236, 206, 196), "sinter": (240, 232, 214), "iris": (150, 80, 82),
                 "pupil": (90, 36, 44)},
        body=[Zones("back", "body", "belly", [(0.0, 0.6), (1.0, 0.5)], [(0.0, -0.45), (1.0, -0.5)]),
              Lines(gill="gill", gill_width=0.018)],
        fins=_plain("fin"), growths={"dripstone": "sinter"}, iris="iris", pupil="pupil", barbel="barbel")
    ochre = Morph(
        "ochre", "Ockersinter", source="cave loaches with pigment left (as the stone loach they come from, much "
        "paler): pale ochre with ghost saddles, ochre dripstone",
        colours={"body": (224, 200, 150), "ghost": (192, 164, 112), "belly": (240, 228, 200), "gill": (206, 150, 120),
                 "fin": (230, 212, 172), "barbel": (226, 204, 164), "sinter": (214, 186, 132), "iris": (120, 80, 60),
                 "pupil": (40, 28, 26)},
        body=[Zones("body", "body", "belly", [(0.0, 2.0), (1.0, 2.0)], [(0.0, -0.45), (1.0, -0.5)]),
              Bars("ghost", [0.33, 0.5, 0.66, 0.82], 0.07, 1.0, 0.0, taper=0.6),
              Lines(gill="gill", gill_width=0.018)],
        fins=_plain("fin"), growths={"dripstone": "sinter"}, iris="iris", pupil="pupil", barbel="barbel")
    return [rose, ochre]


# ---------------------------------------------------------------- Mondschleier (veil, moon)
def veil() -> list[Morph]:
    glow = GLOW["moon"]
    royal = Morph(
        "royal", "Nachtblau", source="the royal-blue veiltail betta: deep blue-violet body and fins with darker "
        "roots; the moonlight lies on the fins' rim",
        colours={"body": (70, 54, 132), "back": (54, 42, 104), "belly": (110, 92, 168), "fin": (112, 72, 170),
                 "fin_root": (70, 44, 120), "glow": glow, "iris": (60, 50, 90), "pupil": (16, 14, 18), "gill": (44, 34, 86)},
        body=[Zones("back", "body", "belly", [(0.0, 0.5), (1.0, 0.4)], [(0.0, -0.45), (1.0, -0.5)]),
              Lines(gill="gill")],
        fins={"*": FinLook("fin", base="fin_root", rim="glow", rim_width=0.1, ray="fin_root"),
              "pectoral": FinLook("fin")},
        iris="iris", pupil="pupil", glow=("glow",))
    moon = Morph(
        "moon", "Mondweiß", source="the platinum-white betta: pale silver-blue body, translucent white fins "
        "with the moonlit rim",
        colours={"body": (200, 206, 224), "back": (172, 178, 204), "belly": (226, 230, 240), "fin": (222, 224, 238),
                 "fin_root": (190, 194, 216), "glow": glow, "iris": (90, 96, 120), "pupil": (16, 14, 18),
                 "gill": (170, 160, 196)},
        body=[Zones("back", "body", "belly", [(0.0, 0.5), (1.0, 0.4)], [(0.0, -0.45), (1.0, -0.5)]),
              Lines(gill="gill")],
        fins={"*": FinLook("fin", base="fin_root", rim="glow", rim_width=0.1, ray="fin_root"),
              "pectoral": FinLook("fin")},
        iris="iris", pupil="pupil", glow=("glow",))
    return [royal, moon]


# ---------------------------------------------------------------- Sternlaterne (lanternfish, star)
# the photophores as on a myctophid: PO along the throat to the pelvic, VO to the anal fin, AO along the
# anal base to the tail, Prc at the caudal base, and the Dn light before the eye
ORGANS = Dots("glow", [(0.2, 0.4, -0.8, 3), (0.47, 0.56, -0.78, 2), (0.62, 0.9, -0.62, 4), (0.97, 0.97, -0.3, 1),
                       (0.035, 0.035, 0.35, 1)], 0.04)


def lantern() -> list[Morph]:
    glow = GLOW["star"]
    blue = Morph(
        "night", "Nachthimmel", source="lanternfish (Myctophidae): blue-black back, silvery blue flanks, a very "
        "large eye, rows of photophores along belly and tail, the stars of the kind",
        colours={"back": (30, 32, 60), "flank": (120, 128, 172), "belly": (172, 176, 210), "glow": glow,
                 "fin": (70, 72, 110), "iris": (160, 166, 214), "pupil": (16, 14, 18), "gill": (40, 42, 80)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.4), (1.0, 0.3)], [(0.0, -0.45), (1.0, -0.5)]),
              Lines(gill="gill", mouth="back"), ORGANS],
        fins=_plain("fin"), iris="iris", pupil="pupil", glow=("glow",))
    silver = Morph(
        "silver", "Silberlicht", source="the silvery lanternfish forms: grey-blue back, silver white flanks, "
        "the same star rows",
        colours={"back": (54, 56, 76), "flank": (196, 198, 212), "belly": (228, 228, 238), "glow": glow,
                 "fin": (130, 132, 152), "iris": (176, 178, 200), "pupil": (16, 14, 18), "gill": (70, 72, 96)},
        body=[Zones("back", "flank", "belly", [(0.0, 0.4), (1.0, 0.3)], [(0.0, -0.45), (1.0, -0.5)]),
              Lines(gill="gill", mouth="back"), ORGANS],
        fins=_plain("fin"), iris="iris", pupil="pupil", glow=("glow",))
    return [blue, silver]


MORPHS = {"trout": trout, "perch": perch, "pike": pike, "carp": carp, "wels": wels, "grayling": grayling,
          "rudd": rudd, "sturgeon": sturgeon, "bullhead": bullhead, "cave_tetra": cave_tetra,
          "cave_loach": cave_loach, "veil": veil, "lantern": lantern}
