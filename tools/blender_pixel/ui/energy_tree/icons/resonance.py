"""Icons of the Resonance branch: sensing and discovering the world's old traces."""
from icon_kit import Icon


def _pressed(i: Icon, x: int, y: int, rows: list[str]) -> None:
    """A shape pressed into stone: its dark bed ringed by a glowing rim."""
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        i.rows(x + dx, y + dy, [r.replace("b", "4") for r in rows])
    i.rows(x, y, rows)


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


def trace(i: Icon) -> None:
    i.rect((2, 2, 18, 17), "c")   # the stone slab
    i.rect((2, 2, 18, 3), "e")
    i.line([(2, 4), (2, 17)], "d")
    i.line([(18, 4), (18, 17)], "b")
    i.line([(3, 17), (18, 17)], "b")
    i.outline()
    _pressed(i, 5, 5, ["bb  bbb  bb", "bb  bbb  bb", " bbbbbbbbb ", " bbbbbbbbb ", "  bbbbbbb  ",
                       "  bbbbbbb  ", "  bbbbbbb  ", "   bbbbb   ", "   bbbbb   ", "    bbb    "])
    i.ground()
    i.spark(16, 5)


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


def whisper(i: Icon) -> None:
    i.poly([(10, 2), (13, 6), (13, 12), (10, 16), (7, 12), (7, 6)], "c")   # the floating shard
    i.line([(10, 2), (7, 6), (7, 12)], "e")
    i.line([(8, 6), (8, 12)], "d")
    i.line([(13, 6), (13, 12), (10, 16)], "b")
    i.outline()
    i.rows(10, 5, ["5", "6", "5", "4", "5", "6", "4"])   # the light vein inside
    i.rows(15, 3, ["55 ", "   ", "555", "   ", " 44"])   # rune dashes drifting out
    i.rows(2, 9, [" 55", "   ", "44 "])
    i.ground(6, 14, 18)
    i.spark(3, 4)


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


ICONS = {"sense": sense, "trace": trace, "map": map_sight, "echo": echo, "whisper": whisper, "luck": luck}
