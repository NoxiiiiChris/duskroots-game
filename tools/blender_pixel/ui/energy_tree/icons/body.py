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


def swim(i: Icon) -> None:
    i.rows(2, 11, ["  55    55    55 ", "44  4444  4444  4", "33333333333333333",
                   "33333333333333333", "22222222222222222", " 222222222222222 "])
    i.rows(6, 4, ["          dc", "         cc ", "dcc     cc  ", "ccb    cc   ", "cbb   cc    ",
                  "ccccccccc   ", " bc6ccb     "])
    i.rows(3, 12, ["bb"])                # the trailing feet under the surface
    i.outline(only="abcde")
    i.spark(3, 7)


def climb(i: Icon) -> None:
    i.rect((12, 2, 18, 17), "c")        # the cliff face
    i.rect((12, 2, 18, 2), "e")
    i.line([(12, 3), (12, 17)], "d")
    i.line([(18, 3), (18, 17)], "b")
    i.line([(14, 8), (17, 8)], "b")
    i.line([(13, 13), (16, 13)], "b")
    i.rows(4, 4, ["    d", "    c", "    c", "    c", "    c", " dccc", " ccbc", " cbbc", "ccccc",
                  "bc6cb", "bcccb", " bbb ", " b b ", " b b "])
    i.outline()
    i.ground()
    i.line([(10, 15), (10, 4)], "4")    # the upward streak
    i.line([(10, 4), (10, 9)], "5")
    i.rows(9, 3, [" 6 ", "5 5"])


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


ICONS = {"pullup": pullup, "swim": swim, "climb": climb, "leap": leap, "glide": glide, "foot": foot}
