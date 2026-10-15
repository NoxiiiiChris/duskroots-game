"""Icons of the Resonance branch: sensing and discovering the world's old traces."""
from icon_kit import Icon


def sense(i: Icon) -> None:
    i.poly([(4, 10), (8, 7), (12, 7), (16, 10), (12, 13), (8, 13)], "c")   # eye-shaped shard
    i.line([(4, 10), (8, 7), (12, 7)], "e")
    i.line([(5, 10), (8, 8), (11, 8)], "d")
    i.line([(16, 10), (12, 13), (8, 13)], "b")
    i.outline()
    i.rows(8, 9, ["45554", "45654", "45554"])   # the pupil of light
    i.arc((4, 4, 16, 16), 235, 305, "4")       # pulse rings
    i.arc((4, 4, 16, 16), 55, 125, "4")
    i.arc((1, 1, 19, 19), 245, 295, "3")
    i.arc((1, 1, 19, 19), 65, 115, "3")


def eager(i: Icon) -> None:
    i.rows(2, 10, ["ed             dc", "edddd       ddddc", "edcccddd dddcccdc", "ddddddddbddddddcc",
                   "dcccccccbcccccccb", " bbbbbbbbbbbbbbb "])   # the open book, a line of script on each page
    i.outline()
    i.rows(10, 9, ["3", "4", "5", "4"])   # the glow rising out of the fold
    i.spark(10, 6)
    i.ground(4, 16, 18)


def map_sight(i: Icon) -> None:
    i.rect((3, 3, 17, 17), "d")   # the parchment
    i.rect((3, 3, 17, 3), "e")
    i.line([(3, 4), (3, 17)], "e")
    i.line([(17, 4), (17, 17)], "c")
    i.line([(4, 17), (17, 17)], "c")
    i.rows(13, 5, [" b ", "b b"])   # map marks: a peak and a river
    i.rows(4, 13, ["bb  ", "  bb"])
    i.outline()
    i.disc((10, 10), 3, "3")   # the revealed circle
    i.ring((10, 10), 4, "5")
    i.rows(9, 9, [" 6 ", "5 5"])


def echo(i: Icon) -> None:
    i.poly([(5, 6), (7, 10), (5, 14), (3, 10)], "c")   # the small crystal
    i.line([(5, 6), (3, 10)], "e")
    i.px(4, 10, "d")
    i.line([(7, 10), (5, 14)], "b")
    i.outline()
    i.px(5, 10, "5")
    i.px(5, 9, "4")
    for r, tone in ((4, "5"), (7, "4"), (10, "3")):   # the arcs spreading right
        i.arc((5 - r, 10 - r, 5 + r, 10 + r), -50, 50, tone)


CRUCIBLE = ["edddddc", "d     c", "dcccccb", "dcccccb", " ccccb ", "  bbb  "]   # its content row left open


def fusion(i: Icon) -> None:
    i.rows(2, 10, CRUCIBLE)
    i.rows(3, 11, ["bbbbb"])              # the cold ore in the left bowl
    i.rows(12, 10, CRUCIBLE)
    i.rows(13, 11, ["45654"])             # the glowing melt in the right bowl
    i.outline()
    i.spark(10, 11)                       # the glint between the two
    i.rows(9, 7, [" 3 ", "   ", " 4 "])   # the heat rising over it
    i.rows(14, 7, [" 3", "4 "])
    i.ground(2, 18, 17)


def luck(i: Icon) -> None:
    i.poly([(2, 17), (4, 12), (8, 10), (13, 10), (17, 12), (18, 17)], "c")   # the lump of rock
    i.line([(2, 17), (4, 12), (8, 10)], "e")
    i.line([(4, 13), (7, 11)], "d")
    i.line([(17, 12), (18, 17)], "b")
    i.line([(6, 17), (18, 17)], "b")
    i.disc((10, 10), 4, "b")   # the socket
    i.poly([(10, 4), (14, 8), (10, 13), (6, 8)], "3")   # the gem
    i.poly([(6, 8), (10, 4), (10, 8)], "5")
    i.poly([(10, 4), (14, 8), (10, 8)], "4")
    i.line([(6, 8), (14, 8)], "5")
    i.px(10, 4, "6")
    i.px(10, 5, "6")
    i.outline()
    i.ground()
    i.spark(16, 4)
    i.spark(3, 7)


ICONS = {"luck": luck, "map": map_sight, "eager": eager, "fusion": fusion, "echo": echo, "sense": sense}
