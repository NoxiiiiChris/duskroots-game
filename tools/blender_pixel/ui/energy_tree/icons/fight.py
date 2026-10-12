"""Icons of the Fight branch: crescent slashes of rift energy, the thread, the shards and the calm focus."""
from icon_kit import Icon


def _slash(i: Icon, x: int, y: int, tones: str) -> None:
    """A small hand-placed crescent, 3 wide and 7 tall, bulging right; tones = inner, mid, edge."""
    a, b, c = tones
    i.rows(x, y, [f"{a}{b} ", f" {b}{c}", f"  {c}", f"  {c}", f"  {c}", f" {b}{c}", f"{a}{b} "])


def _shard(i: Icon, root: tuple, tip: tuple, half: float) -> None:
    """A pointed energy shard from root to tip, `half` wide at the root, its upper edge lit."""
    dx, dy = tip[0] - root[0], tip[1] - root[1]
    n = (dx * dx + dy * dy) ** 0.5
    px, py = -dy / n * half, dx / n * half
    a, b = (root[0] + px, root[1] + py), (root[0] - px, root[1] - py)
    lit, dark = (a, b) if a[1] < b[1] else (b, a)
    i.poly([a, tip, b], "4")
    i.line([lit, tip], "5")
    i.line([dark, tip], "3")
    i.px(*tip, "6")


def strike(i: Icon) -> None:
    i.slab((2, 14, 18, 17))
    i.outline()
    _slash(i, 3, 4, "234")
    _slash(i, 8, 4, "345")
    _slash(i, 13, 4, "456")
    i.spark(17, 2)


def force(i: Icon) -> None:
    i.slab((2, 14, 18, 17))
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


def thread(i: Icon) -> None:
    i.rows(11, 8, [" dcc ", "dcccb", "dccbb", " cbb "])   # the stone blob caught
    i.outline()
    i.line([(1, 19), (3, 15), (6, 11), (9, 7), (12, 5)], "4")   # the thread from the lower left
    i.line([(6, 11), (9, 7), (12, 5)], "5")
    i.arc((8, 4, 19, 15), 270, 100, "5")   # curling round the blob
    i.arc((8, 4, 19, 15), 330, 60, "6")
    i.px(12, 15, "6")
    i.spark(3, 4)


def shard(i: Icon) -> None:
    i.focus(1, 13)   # the small crystal they fly from
    i.outline()
    _shard(i, (6, 9), (8, 1), 1.3)
    _shard(i, (8, 12), (17, 3), 1.3)
    _shard(i, (9, 15), (19, 11), 1.3)
    i.px(5, 11, "3")   # the trails
    i.px(7, 14, "3")
    i.px(8, 17, "3")


def breath(i: Icon) -> None:
    i.focus(8, 7)
    i.outline()
    i.ring((10, 10), 5, "4")   # the soft rings
    i.ring((10, 10), 8, "3")
    i.arc((5, 5, 15, 15), 190, 260, "5")
    i.arc((2, 2, 18, 18), 200, 250, "4")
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


ICONS = {"strike": strike, "force": force, "thread": thread, "shard": shard, "breath": breath, "blade": blade}
