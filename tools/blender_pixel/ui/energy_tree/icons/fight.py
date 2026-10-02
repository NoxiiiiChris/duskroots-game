"""Icons of the Fight branch: crescent slashes of rift energy and the rift shield."""
from icon_kit import Icon


def _slab(i: Icon, box: tuple) -> None:
    """A stone slab lit from the top left."""
    x0, y0, x1, y1 = box
    i.rect(box, "c")
    i.rect((x0, y0, x1, y0), "e")
    i.line([(x0, y0 + 1), (x0, y1)], "d")
    i.line([(x1, y0 + 1), (x1, y1)], "b")


def _crescent(i: Icon, centre: tuple, r: float, shift: tuple, tone: str) -> None:
    """A slash crescent: a disc minus the same disc moved by `shift`, so the bulge faces away from the shift."""
    scratch = Icon()
    scratch.disc(centre, r, tone)
    scratch.disc((centre[0] + shift[0], centre[1] + shift[1]), r, ".")
    i.rows(0, 0, [row.replace(".", " ") for row in scratch.tone_rows()])


def _slash(i: Icon, x: int, y: int, tones: str) -> None:
    """A small hand-placed crescent, 3 wide and 7 tall, bulging right; tones = inner, mid, edge."""
    a, b, c = tones
    i.rows(x, y, [f"{a}{b} ", f" {b}{c}", f"  {c}", f"  {c}", f"  {c}", f" {b}{c}", f"{a}{b} "])


def _shield(i: Icon, cx: int, cy: int, w: int, h: int) -> None:
    """A rift shield: a stone rim round a hexagon with its point down, lit from the top left."""
    top, bottom = (cx, cy - h), (cx, cy + h)
    tl, tr, bl, br = (cx - w, cy - h // 2), (cx + w, cy - h // 2), (cx - w, cy + h // 2), (cx + w, cy + h // 2)
    i.poly([top, tr, br, bottom, bl, tl], "c")
    i.line([tl, bl, bottom], "d")
    i.line([top, tl], "e")
    i.line([top, tr], "d")
    i.line([tr, br, bottom], "b")


def strike(i: Icon) -> None:
    _slab(i, (2, 14, 18, 17))
    i.outline()
    _slash(i, 3, 4, "234")
    _slash(i, 8, 4, "345")
    _slash(i, 13, 4, "456")
    i.spark(17, 2)


def reach(i: Icon) -> None:
    _slab(i, (2, 14, 18, 17))
    i.outline()
    _crescent(i, (10, 17), 8, (0, 1), "3")   # the motion trail
    _crescent(i, (10, 14), 9, (0, 2), "5")
    i.arc((1, 5, 19, 23), 250, 290, "6")
    i.spark(17, 3)


def force(i: Icon) -> None:
    _slab(i, (2, 14, 18, 17))
    i.rows(14, 2, ["dcc", "ccb", "cbb"])   # the chunk knocked away
    i.rows(11, 4, ["dc"])
    i.outline()
    i.rows(3, 6, ["     4     ", "   3 5 3   ", "    555    ", "   45654   ", " 4556 6554 ", "   45654   ",
                  "    555    ", "   3 5 3   ", "     4     "])
    i.px(8, 10, "6")
    i.line([(14, 8), (17, 8)], "4")
    i.line([(15, 10), (18, 10)], "4")
    i.line([(14, 12), (17, 12)], "3")
    i.ground()


def guard(i: Icon) -> None:
    _shield(i, 10, 10, 7, 8)
    i.outline()
    i.poly([(10, 5), (14, 7), (14, 12), (10, 15), (6, 12), (6, 7)], "4")
    i.line([(6, 12), (6, 7), (10, 5)], "5")
    i.px(7, 7, "6")
    i.px(8, 6, "6")
    i.line([(14, 12), (10, 15)], "3")
    i.spark(17, 3)


def blade(i: Icon) -> None:
    i.line([(3, 12), (7, 16)], "d")   # the crossguard
    i.line([(3, 12), (4, 13)], "e")
    i.px(7, 16, "b")
    i.rows(2, 15, ["  dc", " dc ", "dc  ", "ed  "])   # grip and pommel
    i.outline()
    i.poly([(5, 13), (7, 15), (18, 4), (19, 2), (17, 1)], "4")
    i.line([(5, 13), (17, 1)], "6")
    i.line([(6, 14), (18, 2)], "5")
    i.line([(7, 15), (18, 4)], "3")
    i.spark(3, 4)


def counter(i: Icon) -> None:
    _shield(i, 6, 10, 4, 5)
    i.outline()
    i.poly([(6, 7), (8, 8), (8, 12), (6, 14), (4, 12), (4, 8)], "4")
    i.line([(4, 12), (4, 8), (6, 7)], "5")
    _crescent(i, (11, 10), 7, (-2, 0), "5")   # the slash thrown back
    _crescent(i, (11, 10), 7, (-1, 0), "6")
    i.spark(16, 2)


ICONS = {"strike": strike, "reach": reach, "force": force, "guard": guard, "blade": blade, "counter": counter}
