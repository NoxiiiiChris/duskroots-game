"""Icons of the Dissolve branch: the rift tool dissolves ground into matter, the cuts still glowing."""
from icon_kit import Icon


def _block(i: Icon, box: tuple) -> None:
    """A stone block lit from the top left: highlight row, light left face, dark right face."""
    x0, y0, x1, y1 = box
    i.rect(box, "c")
    i.rect((x0, y0, x1, y0), "e")
    i.line([(x0, y0 + 1), (x0, y1)], "d")
    i.line([(x1, y0 + 1), (x1, y1)], "b")


def _chunk(i: Icon, x: int, y: int, w: int = 2) -> None:
    """A loose stone fragment, w wide and 2 tall."""
    i.rect((x, y, x + w - 1, y + 1), "c")
    i.rect((x, y, x + w - 1, y), "d")
    i.px(x, y, "e")


def cut(i: Icon) -> None:
    _block(i, (3, 8, 17, 16))
    _chunk(i, 7, 4)
    _chunk(i, 12, 2)
    i.outline()
    i.rows(9, 8, ["363", "363", "353", "353", "252", "242", " 4 ", " 3 "])   # the cut, white-hot at the lip
    i.ground()
    i.spark(16, 5)


def wide(i: Icon) -> None:
    _block(i, (2, 10, 18, 16))
    i.outline()
    i.rect((4, 10, 16, 10), "3")
    i.rect((4, 11, 16, 11), "2")
    i.rect((4, 12, 16, 12), "4")
    i.rows(7, 12, ["5556555"])
    i.px(6, 8, "4")
    i.ground()
    i.spark(16, 6)


def fine(i: Icon) -> None:
    _block(i, (3, 12, 17, 16))
    _block(i, (3, 6, 17, 7))
    i.outline()
    i.line([(5, 9), (15, 9)], "3")
    i.line([(4, 10), (16, 10)], "5")
    for x in (7, 10, 13):
        i.px(x, 10, "6")
    i.ground()
    i.spark(16, 2)


def tunnel(i: Icon) -> None:
    i.poly([(2, 16), (5, 8), (10, 4), (15, 8), (18, 16)], "c")
    i.line([(2, 16), (5, 8), (10, 4)], "e")
    i.line([(3, 16), (6, 9)], "d")
    i.line([(10, 4), (15, 8), (18, 16)], "b")
    i.disc((10, 12), 5, "5")
    i.rect((5, 12, 15, 16), "5")
    i.disc((10, 12), 4, "a")
    i.rect((6, 12, 14, 16), "a")
    i.rows(8, 7, ["56665"])
    i.outline()
    i.ground()
    i.spark(16, 3)


def siphon(i: Icon) -> None:
    for x, y in ((2, 2), (15, 2), (16, 15), (2, 15)):   # the big fragments far out
        _chunk(i, x, y, 3)
        i.px(x, y + 2, "c")
        i.px(x + 1, y + 2, "b")
    for x, y in ((6, 6), (13, 4), (14, 13), (5, 14)):   # the small ones nearly in
        i.px(x, y, "d")
        i.px(x + 1, y, "c")
    i.outline()
    i.arc((5, 4, 15, 14), 180, 320, "4")
    i.arc((5, 6, 15, 16), 0, 140, "4")
    i.arc((2, 3, 16, 17), 230, 320, "3")
    i.arc((4, 3, 18, 17), 50, 140, "3")
    i.disc((10, 10), 2, "5")
    i.rows(9, 9, ["565", "666", "565"])


def burst(i: Icon) -> None:
    _block(i, (2, 12, 18, 16))
    _chunk(i, 4, 6)
    _chunk(i, 9, 2, 3)
    _chunk(i, 14, 6)
    i.outline()
    i.line([(10, 12), (7, 16)], "3")
    i.line([(10, 12), (13, 16)], "3")
    i.line([(10, 13), (10, 16)], "3")
    i.arc((4, 6, 16, 18), 180, 360, "5")
    i.arc((6, 8, 14, 16), 210, 330, "4")
    i.rows(9, 6, ["666"])
    i.px(10, 12, "6")
    i.ground()


ICONS = {"cut": cut, "wide": wide, "fine": fine, "tunnel": tunnel, "siphon": siphon, "burst": burst}
