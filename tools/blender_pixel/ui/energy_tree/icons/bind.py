"""Icons of the Bind branch: creatures caught and bonded with a circle of rift energy."""
from icon_kit import Icon


FOX = [" b     b ", " cc   cc ", "dcccccccb", "dccacaccb", "ccccccccb", " bcccccb ", "  bbbbb  "]
PAW = ["    dcc dcc    ", "    ccb ccb    ", "dcc cbb cbb dcc", "ccb         ccb", "cbb         cbb",
       "               ", "    dcccccc    ", "   dcccccccb   ", "   dcccccccb   ", "   ccccccccb   ",
       "    bbbbbbb    "]

def circle(i: Icon) -> None:
    i.rows(6, 7, FOX)
    i.outline()
    i.arc((2, 2, 18, 18), 300, 240, "4")    # the ring, still open at the top
    i.arc((2, 2, 18, 18), 190, 240, "5")
    i.arc((2, 2, 18, 18), 20, 80, "3")
    i.px(6, 3, "6")
    i.px(14, 3, "6")


def calm(i: Icon) -> None:
    i.rows(3, 8, ["dc              ", "dcc dc          ", " dccdcc       dc", "  dcccccc    dcc",
                  "   cccccccccccc ", "    bbbbbbbbbccc", "              bb"])   # a cupped hand, fingers left
    i.outline()
    i.disc((10, 7), 3, "3")              # the calm glow over the palm
    i.disc((10, 7), 2, "4")
    i.disc((10, 7), 1, "5")
    i.px(10, 7, "6")


def lure(i: Icon) -> None:
    i.rows(4, 10, ["edd", "ddc", " cb"])  # the bait
    i.ring((5, 11), 3, "3")
    for r, tone in ((5, "5"), (8, "4"), (11, "3")):      # the call spreading right
        i.arc((5 - r, 11 - r, 5 + r, 11 + r), 315, 45, tone)
    i.rows(12, 8, FOX)
    i.outline(only="abcde")
    i.ground()


def bond(i: Icon) -> None:
    i.rows(3, 5, PAW)
    i.outline()
    i.arc((1, 2, 19, 18), 0, 360, "4")   # the thread looping round the print
    i.arc((1, 2, 19, 18), 190, 260, "5")
    i.arc((1, 2, 19, 18), 20, 90, "3")
    i.px(16, 16, "6")                    # the knot where the loop closes
    i.px(17, 15, "5")


def quick(i: Icon) -> None:
    loops = ((4, 7, 18, 11), (4, 10, 18, 14))
    for box in loops:                     # the loops' far ends, slipping behind the creature
        i.arc(box, 190, 225, "3")
        i.arc(box, 315, 350, "3")
    i.rows(7, 5, FOX)
    i.outline(only="abcde")
    for box in loops:                     # their near halves, tight round it
        i.arc(box, 0, 180, "4")
        i.arc(box, 110, 160, "5")
    i.px(5, 10, "6")
    i.px(18, 12, "6")
    for y, tone in ((7, "3"), (10, "4"), (13, "3")):   # motion ticks
        i.line([(1, y), (2, y)], tone)
    i.ground(5, 17, 18)


def gift(i: Icon) -> None:
    i.rows(3, 7, PAW)
    i.outline()
    i.spark(10, 3, 2)                     # the bright star over the print
    for x, y in ((9, 2), (11, 2), (9, 4), (11, 4)):
        i.px(x, y, "4")
    i.px(6, 5, "3")
    i.px(14, 5, "3")
    i.ground(3, 17, 19)


ICONS = {"circle": circle, "quick": quick, "calm": calm, "bond": bond, "gift": gift, "lure": lure}
