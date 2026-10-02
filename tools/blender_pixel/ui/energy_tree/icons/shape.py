"""Icons of the Shape branch (example nodes): stone the rift tool draws, its edges still glowing."""
from icon_kit import Icon


def stairs(i: Icon) -> None:
    for k in range(3):
        x, top = 3 + k * 5, 12 - k * 4
        i.rect((x, top, x + 4, 16), "c")
        i.rect((x, top, x + 4, top + 1), "e")
        i.line([(x, top + 2), (x + 4, top + 2)], "5")
        i.line([(x + 4, top + 3), (x + 4, 16)], "b")
    i.px(3, 12, "d")
    i.outline()
    i.ground()
    i.spark(16, 1)
    i.px(11, 5, "5")
    i.px(6, 9, "4")


def ramp(i: Icon) -> None:
    i.poly([(2, 16), (18, 16), (18, 5)], "c")
    i.line([(2, 16), (18, 5)], "e")
    i.line([(4, 16), (18, 7)], "5")
    i.line([(18, 6), (18, 16)], "b")
    i.line([(9, 16), (17, 16)], "b")
    i.outline()
    i.ground()
    i.spark(13, 4)
    i.px(6, 10, "5")


def wall(i: Icon) -> None:
    i.rect((3, 5, 17, 16), "c")
    i.rect((3, 5, 17, 6), "e")
    for y in (9, 13):
        i.line([(3, y), (17, y)], "b")
    for x, y0 in ((8, 7), (13, 7), (5, 10), (11, 10), (15, 10), (8, 14), (13, 14)):
        i.line([(x, y0), (x, y0 + 1 if y0 != 14 else 16)], "b")
    i.line([(3, 7), (3, 16)], "d")
    i.rows(9, 7, ["5", "6", "5", " 5", " 5", "5", "4"])   # the rift seam the wall grew from
    i.outline()
    i.ground()
    i.spark(10, 2)


def level(i: Icon) -> None:
    i.rect((2, 13, 18, 16), "c")
    i.rect((2, 13, 18, 13), "e")
    i.line([(2, 14), (18, 14)], "5")
    i.line([(18, 15), (18, 16)], "b")
    i.outline()
    i.ground()
    for x in (5, 10, 15):   # the old bumps pressed flat
        i.line([(x, 3), (x, 9)], "4")
        i.rows(x - 2, 8, ["5 5 5", " 565 ", "  6  "])
    i.px(10, 2, "5")


def bridge(i: Icon) -> None:
    i.rect((1, 6, 19, 9), "c")
    i.rect((1, 6, 19, 6), "e")
    i.line([(1, 7), (19, 7)], "d")
    for x in (2, 15):
        i.rect((x, 10, x + 3, 17), "c")
        i.line([(x, 10), (x, 17)], "d")
        i.line([(x + 3, 10), (x + 3, 17)], "b")
    i.rows(6, 10, ["ccc   ccc", "c       c"])
    i.outline()
    i.line([(7, 10), (13, 10)], "5")   # the span still glowing underneath
    i.line([(8, 11), (12, 11)], "4")
    i.rows(7, 15, ["3 3 3 3", " 2 2 2 "])
    i.spark(10, 3)


def pillar(i: Icon) -> None:
    i.rect((8, 5, 12, 15), "c")
    i.line([(8, 5), (8, 15)], "e")
    i.line([(9, 5), (9, 15)], "d")
    i.line([(12, 5), (12, 15)], "b")
    for y0, y1 in ((3, 4), (16, 17)):
        i.rect((6, y0, 14, y1), "d")
        i.line([(6, y0), (14, y0)], "e")
        i.line([(14, y0), (14, y1)], "b")
    i.outline()
    i.rows(7, 9, ["5555555", "4 6 5 4"])   # a band of energy round the shaft
    i.px(6, 9, "4")
    i.px(14, 9, "4")
    i.ground(4, 16, 19)
    i.spark(16, 6)
    i.px(4, 12, "5")


ICONS = {"stairs": stairs, "ramp": ramp, "wall": wall, "level": level, "bridge": bridge, "pillar": pillar}
