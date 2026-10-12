"""Icons of the Shape branch: stone the rift tool draws, its edges still glowing."""
from icon_kit import Icon


def _dots(i: Icon, box: tuple, start: float, end: float, tone: str) -> None:
    """A dotted arc: every other pixel of the arc, on a checker so diagonals stay dotted."""
    scratch = Icon()
    scratch.arc(box, start, end, tone)
    for y, row in enumerate(scratch.tone_rows()):
        for x, t in enumerate(row):
            if t != "." and (x + y) % 2 == 0:
                i.px(x, y, t)


def reach(i: Icon) -> None:
    i.focus(1, 8)
    i.rect((14, 8, 18, 16), "c")   # the far block
    i.rect((14, 8, 18, 8), "e")
    i.line([(14, 9), (14, 16)], "d")
    i.line([(18, 9), (18, 16)], "b")
    i.outline()
    i.line([(6, 11), (12, 11)], "5")   # the long beam
    i.line([(7, 10), (11, 10)], "3")
    i.line([(7, 12), (11, 12)], "3")
    i.px(13, 11, "6")
    i.px(6, 11, "6")
    i.ground()
    i.spark(16, 4)


def lasso(i: Icon) -> None:
    i.rect((2, 10, 18, 15), "c")   # four ground tiles
    i.rect((2, 10, 18, 10), "e")
    i.line([(2, 11), (2, 15)], "d")
    i.line([(18, 11), (18, 15)], "b")
    for x in (6, 10, 14):
        i.line([(x, 11), (x, 15)], "b")
    i.outline()
    i.arc((3, 5, 17, 14), 295, 245, "3")   # the loop, open at the top
    _dots(i, (3, 5, 17, 14), 295, 245, "5")
    i.px(13, 5, "6")
    i.px(7, 5, "6")
    i.ground()
    i.spark(17, 2)


def arch(i: Icon) -> None:
    i.rect((2, 4, 18, 16), "c")
    i.rect((2, 4, 18, 4), "e")
    i.line([(2, 5), (2, 16)], "d")
    i.line([(18, 5), (18, 16)], "b")
    for x0, x1 in ((3, 5), (15, 17)):
        i.line([(x0, 8), (x1, 8)], "b")
        i.line([(x0, 12), (x1, 12)], "b")
    i.disc((10, 10), 4, "5")   # the glowing rim
    i.rect((6, 10, 14, 16), "5")
    i.disc((10, 10), 3, "a")   # the opening
    i.rect((7, 10, 13, 16), "a")
    i.rows(9, 6, ["666"])
    i.outline()
    i.ground()
    i.spark(16, 2)


def span(i: Icon) -> None:
    i.rect((2, 4, 6, 16), "c")   # the pillar
    i.rect((2, 4, 6, 4), "e")
    i.line([(2, 5), (2, 16)], "d")
    i.line([(6, 5), (6, 16)], "b")
    i.rect((6, 6, 17, 8), "c")   # the plate jutting out
    i.rect((6, 6, 17, 6), "e")
    i.line([(17, 7), (17, 8)], "b")
    i.outline()
    i.line([(8, 10), (17, 10)], "5")   # the glow holding it up
    i.line([(10, 11), (16, 11)], "4")
    i.px(13, 12, "3")
    i.ground()
    i.spark(15, 3)


def layers(i: Icon) -> None:
    for y0, y1, fill, side in ((3, 6, "e", "d"), (8, 11, "d", "c"), (13, 16, "c", "b")):   # pale, mid, dark stone
        i.rect((5, y0, 15, y1), fill)
        i.line([(15, y0 + 1), (15, y1)], side)
    i.line([(5, 14), (5, 16)], "d")
    i.outline()
    for y in (7, 12):   # the seams between the layers
        i.line([(5, y), (15, y)], "5")
        i.px(4, y, "4")
        i.px(16, y, "4")
        i.rows(8, y, ["6 6 6"])
    i.ground()
    i.spark(18, 2)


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


ICONS = {"reach": reach, "lasso": lasso, "arch": arch, "span": span, "layers": layers, "bridge": bridge}
