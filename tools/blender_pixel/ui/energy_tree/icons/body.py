"""Icons of the Body branch: Rifthollow's movement, the rift still glowing in its cracks."""
from icon_kit import Icon


def pullup(i: Icon) -> None:
    i.rect((2, 2, 18, 5), "b")          # the ledge, its underside in shadow
    i.rect((2, 2, 18, 2), "e")
    i.line([(2, 3), (2, 5)], "c")
    i.rows(3, 5, ["4455444554445544"])  # the rift seam the ledge was drawn from
    i.rows(7, 2, ["b     b", "c     c", "c     c", "c     c", "c     c", "c dcc c", "c ccb c",
                  "c cbb c", "ccccccc", " bc6cb ", " bcccb ", "  bbb  ", "  b b  ", "  b b  "])
    i.outline()
    i.ground(4, 16, 19)
    i.spark(17, 9)


def tough(i: Icon) -> None:
    i.rows(2, 2, ["        dcc      ", "       dcccb     ", "       dcccb     ", "       cccbb     ",
                  "        cbb      ", "        ccc      ", "    dcccccccccb  ", "   dcc3ccccc3ccb ",
                  "  dcccc3ccc3ccccb", " dccccccc5cccccb ", " cccccc45654cccbb", " ccccccc454ccccbb",
                  " ccccc3cc3cc3cccb", " bccc3ccccccc3ccb", " bbbbbbbbbbbbbbb "])   # the bust, its core lit
    i.outline()                         # the cracks run from the core out to the shoulders
    i.ground(4, 16, 19)
    i.spark(17, 4)


def reserve(i: Icon) -> None:
    i.rows(4, 1, ["    edddd    ", "    dcccb    ", "   edcccbb   ", "     dab     ", "     dab     ",
                  "    daaab    ", "   daaaaab   ", "  d6555554b  ", " e555444444b ", " e544444444b ",
                  " e444444443b ", " d444443333b ", " d433333332b ", " d333322222b ", " d322222222b ",
                  " b222222222b ", "  bbbbbbbbb  "])   # the stoppered vial, full to the shoulder
    i.outline()
    i.ground(5, 15, 19)
    i.spark(17, 4)


def leap(i: Icon) -> None:
    i.rows(6, 2, ["   dcc   ", "   ccb   ", "   cbb   ", "d  ccc  d", " ccc6ccc ", "   ccb   ",
                  "   bbb   ", "  b   b  ", "  b   b  "])
    i.outline()
    i.ground()
    i.arc((5, 14, 15, 22), 200, 340, "3")   # the springy trail, bouncing out
    for start, tone in ((190, "3"), (224, "4"), (258, "5"), (292, "4"), (328, "3")):
        i.arc((3, 12, 17, 22), start, start + 22, tone)
    i.spark(16, 4)


def glide(i: Icon) -> None:
    i.rows(4, 9, ["     dcc     ", "     ccb     ", "dcccccccccccd", "    bc6cb    ", "    bcccb    ",
                  "     bbb     ", "     b b     ", "     b b     "])
    i.outline()
    i.arc((2, 4, 18, 14), 180, 360, "4")    # the canopy
    i.arc((2, 4, 18, 14), 200, 260, "5")
    i.arc((4, 6, 16, 14), 200, 340, "3")    # its underside
    i.px(10, 4, "6")
    i.line([(2, 10), (4, 12)], "3")
    i.line([(18, 10), (16, 12)], "3")
    for x, y in ((4, 2), (8, 1), (13, 2), (17, 1)):   # drifting trail
        i.px(x, y, "3")
    i.px(8, 2, "4")
    i.ground(5, 15, 19)


def foot(i: Icon) -> None:
    i.rect((9, 3, 14, 10), "c")         # shaft
    i.rect((9, 3, 14, 3), "e")
    i.line([(9, 4), (9, 10)], "d")
    i.line([(14, 4), (14, 14)], "b")
    i.line([(11, 5), (11, 8)], "b")     # lace
    i.rect((5, 10, 13, 14), "c")        # foot
    i.line([(5, 10), (8, 10)], "d")
    i.rows(4, 11, ["d", "c", "b"])
    i.line([(5, 14), (13, 14)], "b")
    for cx, r in ((5, 1.5), (10, 2), (15, 1.5)):      # snow lumps
        i.disc((cx, 17), r, "d")
        i.px(cx - 1, 16, "e")
    i.outline()
    i.line([(5, 15), (13, 15)], "5")    # the energy under the sole
    i.px(6, 15, "6")
    i.ground(3, 17, 19)
    i.spark(17, 5)


ICONS = {"pullup": pullup, "foot": foot, "leap": leap, "tough": tough, "reserve": reserve, "glide": glide}
