"""Icons of the spells: rift energy acting on ground, water, roots and stone, with a matter anchor each."""
import math

from icon_kit import Icon


def _crystal(i: Icon, cx: int, cy: int) -> None:
    """The focus: a small floating octahedron, 5 wide and 7 tall, lit from the top left."""
    i.poly([(cx, cy - 3), (cx + 2, cy), (cx, cy + 3), (cx - 2, cy)], "c")
    i.line([(cx, cy - 3), (cx - 2, cy)], "e")
    i.px(cx - 1, cy, "d")
    i.line([(cx + 2, cy), (cx, cy + 3)], "b")


def root_grip(i: Icon) -> None:
    i.slab((1, 14, 6, 17))
    i.slab((13, 14, 19, 17))
    i.rows(1, 3, ["      ddddd        ", "    ddcccccdd      ", "   dcc     ccb     ", "  dcc       ccb    ",
                  "  cc         cb    ", " dcc         cb    ", " cc          cb  dd", " cc          cbd  b",
                  " cc          cbc  b", "dcc          dcccb ", "ccc           bbbb "])   # the root: along the ground,
    i.outline()                                                                        # over the gap, curled at its tip
    i.rect((7, 15, 12, 17), "2")         # the gap it bridges, glowing
    i.line([(7, 14), (12, 14)], "3")
    i.rows(17, 10, ["56", "55"])         # the bud the curl grips
    i.px(7, 2, "5")                      # fresh tips on the arch
    i.px(11, 2, "5")
    i.ground(1, 19, 18)


def earth_thrust(i: Icon) -> None:
    i.slab((1, 13, 6, 17))
    i.slab((14, 13, 19, 17))
    i.rect((7, 13, 13, 17), "b")         # the torn hole
    i.slab((8, 3, 12, 15))             # the block thrust up
    i.chunk(3, 5)
    i.chunk(15, 4)
    i.outline()
    i.line([(7, 13), (7, 15)], "5")      # the seam of energy where it broke free
    i.line([(13, 13), (13, 15)], "5")
    i.rows(8, 16, ["24442"])
    for x0, x1 in ((5, 2), (15, 18)):    # shock lines at its sides
        i.line([(x0, 10), (x1, 8)], "5")
        i.line([(x0, 12), (x1 + (1 if x1 < 10 else -1), 12)], "4")
    i.spark(13, 1)
    i.ground(1, 19, 18)


def scoop(i: Icon) -> None:
    i.rows(2, 12, ["dc             cb", "dcc           ccb", " dcc         ccb ", "  dcccc   ccccb  ",
                   "   bcccccccccb   ", "     bbbbbbb     "])     # the basin
    i.rect((5, 13, 15, 14), "b")        # the hollow inside
    i.rows(9, 15, ["bbb"])
    i.outline()
    i.line([(5, 13), (15, 13)], "4")    # the water left in the basin
    i.line([(6, 14), (14, 14)], "3")
    i.rows(9, 15, ["333"])
    i.arc((5, 5, 19, 19), 180, 300, "4")    # the wave lifted out of it in an arc, crest to the right
    i.arc((6, 6, 18, 18), 180, 300, "5")
    i.arc((7, 7, 17, 17), 185, 295, "4")
    i.arc((8, 8, 16, 16), 190, 280, "3")
    i.rows(11, 5, ["666"])
    i.rows(16, 6, ["5 ", "45", " 3"])       # the curling crest
    i.px(18, 4, "5")                    # a drop flung off
    i.px(19, 9, "4")
    i.ground()


def ember_breath(i: Icon) -> None:
    _crystal(i, 4, 10)
    i.rect((3, 16, 18, 17), "b")        # scorched ground
    i.line([(3, 16), (18, 16)], "c")
    i.outline()
    i.px(4, 10, "5")
    i.poly([(7, 10), (12, 5), (14, 2), (15, 6), (19, 4), (17, 8), (19, 10), (17, 12), (19, 15), (14, 14), (11, 15)], "3")
    i.poly([(7, 10), (11, 7), (13, 5), (14, 8), (17, 7), (15, 10), (17, 12), (13, 12), (10, 13)], "4")
    i.poly([(7, 10), (10, 8), (13, 9), (14, 10), (12, 11), (9, 12)], "5")
    i.line([(7, 10), (12, 10)], "6")
    i.rows(5, 15, ["2 2  2 2 2"])       # embers on the ground
    i.px(16, 15, "2")


def frost_breath(i: Icon) -> None:
    i.ellipse((2, 9, 18, 15), "c")                                # the stone pool: rim and body
    i.rect((2, 12, 18, 16), "c")
    i.arc((2, 9, 18, 15), 180, 300, "e")
    i.line([(2, 12), (2, 15)], "d")
    i.line([(18, 12), (18, 16)], "b")
    i.line([(3, 16), (17, 16)], "b")
    i.ellipse((3, 10, 17, 14), "a")                               # the water
    i.outline()
    i.ellipse((5, 10, 15, 14), "4")                               # the ice sheet forming on it
    i.arc((5, 10, 15, 14), 180, 300, "5")
    i.arc((5, 10, 15, 14), 0, 120, "3")
    i.rows(6, 3, ["    6    ", "   565   ", "   555   ", " 6 555 6 ", " 5 555 5 ", " 5 555 5 ", " 5 555 5 "])   # prisms
    i.arc((1, 1, 19, 19), 140, 40, "3")                             # the cold aura round it
    i.ground(4, 16, 18)


def light_seed(i: Icon) -> None:
    i.slab((2, 12, 18, 17))
    i.rect((8, 12, 12, 16), "b")         # the planting hole
    i.rows(8, 7, ["  d  ", " dcc ", "dcccb", "dcccb", " cccb", " ccb ", "  b  "])   # the bulb
    i.outline()
    i.line([(10, 2), (10, 5)], "5")      # the rays of light it gives off
    i.px(10, 1, "4")
    for sx in (-1, 1):
        i.line([(10 + sx * 4, 3), (10 + sx * 2, 5)], "5")
        i.px(10 + sx * 5, 2, "4")
        i.line([(10 + sx * 5, 8), (10 + sx * 7, 8)], "4")
        i.line([(10 + sx * 4, 10), (10 + sx * 6, 11)], "3")
    i.px(10, 6, "6")
    i.px(7, 12, "4")                     # the glow at the hole's rim
    i.px(13, 12, "4")
    i.ground()


def home_call(i: Icon) -> None:
    i.slab((7, 10, 13, 17))            # the slate stele
    i.rows(7, 10, ["e", "e"])
    i.line([(9, 13), (11, 13)], "b")     # slate layers
    i.line([(8, 15), (10, 15)], "b")
    i.rows(8, 5, ["  d  ", " dcc ", "dcccb", " ccb ", "  b  "])   # the crystal on top
    i.outline()
    i.px(10, 7, "5")
    i.line([(7, 1), (10, 4)], "5")       # the homing arrow coming down onto it
    i.line([(13, 1), (10, 4)], "5")
    i.rows(9, 1, ["454", " 4 "])
    i.px(10, 4, "6")
    i.arc((3, 2, 17, 16), 200, 250, "3")    # the call's rings
    i.arc((3, 2, 17, 16), 290, 340, "3")
    i.ground(4, 16, 18)


SPIRAL_STEPS, SPIRAL_STEP, SPIRAL_R0, SPIRAL_DR, SPIRAL_START = 44, 0.165, 8.5, 0.115, -2.6


def _spiral(k: int) -> tuple:
    """The k-th point of the pull spiral: a bit over one turn, tightening from r 8.5 to the core."""
    ang, r = SPIRAL_START + k * SPIRAL_STEP, SPIRAL_R0 - k * SPIRAL_DR
    return 10 + r * math.cos(ang), 10 + r * math.sin(ang)


def matter_pull(i: Icon) -> None:
    points = [_spiral(k) for k in range(SPIRAL_STEPS)]
    for k, (a, b) in enumerate(zip(points, points[1:])):
        i.line([a, b], "3" if k < 18 else "4" if k < 36 else "5")
    for k, w in ((0, 3), (14, 2), (27, 1)):         # fragments riding it in, smaller the closer they get
        x, y = round(points[k][0]) - 1, round(points[k][1]) - 1
        i.chunk(x, y, w) if w > 1 else i.px(x + 1, y + 1, "d")
    i.px(2, 7, "c")
    i.px(3, 7, "b")
    i.outline(only="abcde")
    i.disc((10, 10), 2.5, "4")
    i.disc((10, 10), 1.5, "5")
    i.rows(9, 9, [" 6 ", "666", " 6 "])


ICONS = {"root_grip": root_grip, "earth_thrust": earth_thrust, "scoop": scoop, "ember_breath": ember_breath,
         "frost_breath": frost_breath, "light_seed": light_seed, "home_call": home_call, "matter_pull": matter_pull}
