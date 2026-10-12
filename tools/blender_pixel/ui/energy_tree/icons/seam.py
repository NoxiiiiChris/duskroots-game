"""Seam icons: each joins two neighbouring branches and sits inside the diamond tile (|x-10| + |y-10| <= 9)."""
from icon_kit import Icon


BLOCK_TOP, BLOCK_BOTTOM = 7, 13


def _block_half(i: Icon, x0: int, x1: int) -> None:
    """The solid half of the Shape branch's stone block."""
    i.rect((x0, BLOCK_TOP, x1, BLOCK_BOTTOM), "c")
    i.rect((x0, BLOCK_TOP, x1, BLOCK_TOP + 1), "e")
    i.line([(x0, BLOCK_TOP + 2), (x0, BLOCK_BOTTOM)], "d")
    i.line([(x0 + 1, BLOCK_BOTTOM), (x1, BLOCK_BOTTOM)], "b")


def reshape(i: Icon) -> None:
    _block_half(i, 5, 10)
    i.rows(11, 7, ["dc  ", "cb  ", "  dc", "  cb", "c   ", "   c", " b  "])   # the half crumbling
    i.outline()
    i.arc((4, 4, 16, 16), 195, 350, "4")   # the particles curving round to re-form it
    i.px(16, 10, "3")
    i.rows(3, 8, ["5 ", "65"])
    i.ground(6, 14, 15)


def shard_burst(i: Icon) -> None:
    i.rows(5, 13, ["eeeeeeeeeee", " ccccccccb ", "  cccccbb  ", "   bbbbb   "])   # the cracked ground
    chips = ((3, 10), (6, 6), (10, 3), (13, 6), (16, 10))
    for x, y in chips:   # the shards in a fan
        i.rows(x, y, ["dc", "cb"])
    i.outline()
    for x, y in chips:   # their streaks out of the crack
        vx, vy = x + 0.5 - 10, y + 0.5 - 13
        i.line([(round(10 + vx * 0.4), round(13 + vy * 0.4)), (round(10 + vx * 0.65), round(13 + vy * 0.65))], "4")
    i.rows(9, 12, [" 6 ", "565", " 5 "])


def rift_shield(i: Icon) -> None:
    i.poly([(7, 5), (13, 5), (16, 10), (13, 15), (7, 15), (4, 10)], "c")   # the rim
    i.line([(4, 10), (7, 5), (13, 5)], "e")
    i.line([(4, 10), (7, 15)], "d")
    i.line([(16, 10), (13, 15), (7, 15)], "b")
    i.outline()
    i.poly([(8, 7), (12, 7), (14, 10), (12, 13), (8, 13), (6, 10)], "4")   # the energy fill
    i.line([(6, 10), (8, 7), (12, 7)], "5")
    i.line([(14, 10), (12, 13), (8, 13)], "3")
    i.px(9, 8, "6")
    i.rows(17, 8, ["5", " ", "6", " ", "5"])   # the impact tick on the right side


def trail(i: Icon) -> None:
    i.disc((10, 10), 6, "c")   # the packed earth of the trail
    i.arc((4, 4, 16, 16), 180, 270, "d")
    i.arc((4, 4, 16, 16), 0, 90, "b")
    i.rows(6, 7, ["bbb", "bbb", "bbb", " bb", "bbb", "bbb"])   # the boot print
    i.rows(11, 7, ["  b  ", "b   b", " bbb ", " bbb ", " bbb "])   # the paw print
    i.outline()
    i.rows(6, 8, [" 4 ", "   ", "   ", " 3 "])   # the residue glowing in the prints
    i.rows(12, 10, [" 4 ", "3  "])
    i.px(13, 7, "5")


def soul_call(i: Icon) -> None:
    i.disc((10, 13), 3, "c")   # the creature
    i.rows(8, 9, ["c   c", "c   c"])   # its ear points
    i.arc((7, 10, 13, 16), 180, 270, "d")
    i.outline()
    i.px(9, 12, "5")   # its called eyes
    i.px(11, 12, "5")
    i.arc((5, 7, 15, 17), 140, 220, "4")   # the pulse ring
    i.arc((5, 7, 15, 17), -40, 40, "4")
    i.rows(9, 3, [" 5 ", "565", "565", " 4 "])   # the tiny shard above
    i.px(10, 8, "3")


def remembered(i: Icon) -> None:
    _block_half(i, 5, 10)
    i.px(11, 9, "c")   # the broken face
    i.px(11, 12, "c")
    i.outline()
    i.rect((12, 8, 15, 13), "2")   # the ghost blueprint of the missing half
    for x in (12, 14):
        i.px(x, 7, "5")
        i.px(x, 13, "5")
    for y in (9, 11):
        i.px(15, y, "5")
    i.px(13, 10, "3")
    i.ground(6, 14, 15)


ICONS = {"shape|dissolve": reshape, "dissolve|fight": shard_burst, "fight|body": rift_shield,
         "body|bind": trail, "bind|resonance": soul_call, "resonance|shape": remembered}
