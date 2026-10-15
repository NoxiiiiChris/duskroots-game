"""Icons of the Dissolve branch: the rift tool dissolves ground into matter, the cuts still glowing."""
from icon_kit import Icon


def cut(i: Icon) -> None:
    i.slab((3, 8, 17, 16))
    i.chunk(7, 4)
    i.chunk(12, 2)
    i.outline()
    i.rows(9, 8, ["363", "363", "353", "353", "252", "242", " 4 ", " 3 "])   # the cut, white-hot at the lip
    i.ground()
    i.spark(16, 5)


def harvest(i: Icon) -> None:
    i.slab((2, 9, 8, 16))   # the stump
    i.rows(2, 9, ["eeeeeee", "edddddb"])   # its cut face
    i.line([(6, 12), (6, 16)], "b")   # the bark
    i.rows(1, 16, ["c"])   # the roots
    i.rows(9, 16, ["c"])
    i.slab((10, 12, 18, 16))   # the log
    i.rows(16, 13, ["ed", "dc", "cb"])   # its end grain
    i.rows(12, 10, ["dcc", "cbb"])   # the rock chunk on it
    i.chunk(4, 6)
    i.chunk(15, 7)
    i.outline()
    for x, y, tone in ((6, 4, "4"), (8, 3, "5"), (12, 4, "5"), (14, 5, "4")):   # fragments turning to energy
        i.px(x, y, tone)
    i.ground()
    i.spark(10, 2)


def sieve(i: Icon) -> None:
    i.slab((2, 13, 18, 16))
    for x, y in ((2, 3), (15, 2), (2, 9), (17, 7), (5, 11), (14, 11)):   # the crumbs falling
        i.px(x, y, "d")
        i.px(x + 1, y, "c")
    i.px(6, 6, "c")
    i.px(16, 5, "c")
    i.outline()
    i.poly([(10, 2), (14, 7), (10, 12), (6, 7)], "4")   # the essence crystal
    i.line([(6, 7), (10, 2), (14, 7)], "5")
    i.line([(6, 7), (10, 12)], "3")
    i.rows(9, 4, ["66", "6"])
    i.line([(5, 13), (15, 13)], "3")
    i.px(10, 12, "5")
    i.ground()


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


def fine(i: Icon) -> None:
    i.slab((3, 12, 17, 16))
    i.slab((3, 6, 17, 7))
    i.outline()
    i.line([(5, 9), (15, 9)], "3")
    i.line([(4, 10), (16, 10)], "5")
    for x in (7, 10, 13):
        i.px(x, 10, "6")
    i.ground()
    i.spark(16, 2)


def burst(i: Icon) -> None:
    i.slab((2, 12, 18, 16))
    i.chunk(4, 6)
    i.chunk(9, 2, 3)
    i.chunk(14, 6)
    i.outline()
    i.line([(10, 12), (7, 16)], "3")
    i.line([(10, 12), (13, 16)], "3")
    i.line([(10, 13), (10, 16)], "3")
    i.arc((4, 6, 16, 18), 180, 360, "5")
    i.arc((6, 8, 14, 16), 210, 330, "4")
    i.rows(9, 6, ["666"])
    i.px(10, 12, "6")
    i.ground()


ICONS = {"cut": cut, "harvest": harvest, "sieve": sieve, "tunnel": tunnel, "fine": fine, "burst": burst}
