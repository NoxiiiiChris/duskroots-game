"""The fish palette's 13 species as anatomy tables (plain Python; user 2026-10-23, list approved in the
second question round: nine fresh-water fish, two cave fish, two magic-biome fish).

Every number is a share of the standard length SL (snout to caudal base) unless it ends in _m; `length_m`
is the total length the user decided ("readable exaggerated": small fish about 25 cm, raised to 35 cm at the
review, middle 40-70 cm, large 1-1.5 m). Body position s runs from the snout (0) to the caudal base (1); theta round a section from
the left flank (0) over the back (90) to the belly (270). Proportions follow the species' standard
morphometrics (body depth, head length, fin origins as shares of SL; eye size against the head), and each
species keeps what tells it apart at a glance: the pike's duck-bill and far-back fins, the carp's high back
and long dorsal, the wels' broad head and endless anal fin, the grayling's sail, the sturgeon's rostrum,
scutes and shark tail, the bullhead's flat head and fan pectorals.
"""
from __future__ import annotations

from anatomy import Anatomy, Barbel, Fin, Scutes


# The small kinds' total length (user 2026-10-23, review: 35 cm instead of 25 so they read at ~17 px).
SMALL_M = 0.35


# ---------------------------------------------------------------- fin helpers
def caudal(fork: float, lobe: float, spread: float = 28.0, upper: float = 1.0, rays: int = 18,
           sag: float = 0.0, notch: float = 0.0) -> Fin:
    """A caudal fin: lobe length (share of SL) at its foot and top, `fork` = the middle ray's share of a
    lobe (below 1: forked, 1: truncate, above 1: rounded); `upper` lengthens the upper lobe (heterocercal)."""
    return Fin("caudal", "caudal", 1.0, 1.0,
               length=[(0.0, lobe), (0.5, lobe * fork), (1.0, lobe * upper)],
               angle=[(0.0, -spread), (0.5, 0.0), (1.0, spread * (1.0 if upper <= 1.0 else 0.7))],
               rays=rays, sag=sag, notch=notch)


def median(name: str, kind: str, s0: float, s1: float, length: list, angle: list, rays: int = 10,
           notch: float = 0.0, sag: float = 0.0) -> Fin:
    return Fin(name, kind, s0, s1, length=length, angle=angle, rays=rays, notch=notch, sag=sag)


def adipose(s0: float, s1: float, height: float) -> Fin:
    """The small fleshy fin of the salmonids, tetras and lanternfish: no rays, a rounded hump."""
    return Fin("adipose", "dorsal", s0, s1, length=[(0.0, height * 0.6), (0.5, height), (1.0, height * 0.5)],
               angle=[(0.0, 55.0), (1.0, 25.0)], rays=0, inset=0.1, columns=3)


def pectoral(s: float, theta: float, length: float, yaw: float, pitch: float, rays: int = 12,
             root: float = 0.02, rounded: bool = False, drop: float = 18.0) -> Fin:
    """A pectoral fin rooted low on the flank behind the gill cover; `rounded` gives a fan. The root runs
    `root` back and `drop` degrees down the flank: a steep root holds the fin upright beside the body, a long
    flat one (bottom fish) spreads it level like a wing."""
    shape = ([(0.0, length * 0.75), (0.45, length), (1.0, length * 0.7)] if rounded
             else [(0.0, length), (0.35, length * 0.95), (1.0, length * 0.45)])
    return Fin("pectoral", "paired", s, s + root, length=shape, angle=[(0.0, 22.0), (1.0, -26.0)],
               theta0=theta, theta1=theta - drop, yaw=yaw, pitch=pitch, rays=rays)


def pelvic(s: float, length: float, yaw: float = 18.0, pitch: float = 40.0, theta: float = -72.0,
           rays: int = 9) -> Fin:
    return Fin("pelvic", "paired", s, s + 0.03, length=[(0.0, length), (0.4, length * 0.9), (1.0, length * 0.45)],
               angle=[(0.0, 14.0), (1.0, -16.0)], theta0=theta, theta1=theta - 6.0, yaw=yaw, pitch=pitch, rays=rays)


# ---------------------------------------------------------------- fresh water
TROUT = Anatomy(
    "trout", length_m=0.40,
    top=[(0.0, 0.0), (0.03, 0.045), (0.12, 0.085), (0.3, 0.115), (0.42, 0.12), (0.7, 0.085), (0.88, 0.05), (1.0, 0.045)],
    bottom=[(0.0, 0.0), (0.03, 0.04), (0.12, 0.07), (0.35, 0.1), (0.5, 0.1), (0.75, 0.07), (0.88, 0.045), (1.0, 0.045)],
    width=[(0.0, 0.0), (0.03, 0.03), (0.15, 0.06), (0.4, 0.065), (0.75, 0.04), (1.0, 0.018)],
    fins=[median("dorsal", "dorsal", 0.40, 0.54, [(0.0, 0.14), (0.3, 0.145), (1.0, 0.06)], [(0.0, 64.0), (1.0, 26.0)], rays=12),
          adipose(0.82, 0.87, 0.04),
          median("anal", "anal", 0.69, 0.78, [(0.0, 0.12), (0.3, 0.12), (1.0, 0.05)], [(0.0, 60.0), (1.0, 24.0)], rays=10),
          pelvic(0.50, 0.11), pectoral(0.22, -28.0, 0.15, 24.0, 30.0),
          caudal(fork=0.86, lobe=0.19)],
    eye_s=0.075, eye_theta=34.0, eye_radius=0.024, head=0.24, mouth=(0.13, -0.18))

PERCH = Anatomy(
    "perch", length_m=0.30,
    top=[(0.0, 0.0), (0.03, 0.05), (0.12, 0.1), (0.28, 0.17), (0.38, 0.175), (0.6, 0.12), (0.85, 0.06), (1.0, 0.05)],
    bottom=[(0.0, 0.0), (0.03, 0.04), (0.15, 0.09), (0.35, 0.13), (0.5, 0.125), (0.75, 0.08), (0.9, 0.05), (1.0, 0.05)],
    width=[(0.0, 0.0), (0.04, 0.035), (0.2, 0.07), (0.4, 0.072), (0.75, 0.04), (1.0, 0.018)],
    fins=[median("dorsal_spiny", "dorsal", 0.30, 0.56, [(0.0, 0.1), (0.2, 0.16), (0.55, 0.14), (1.0, 0.05)],
                 [(0.0, 76.0), (1.0, 52.0)], rays=14, notch=0.32),
          median("dorsal", "dorsal", 0.58, 0.73, [(0.0, 0.12), (0.4, 0.115), (1.0, 0.05)], [(0.0, 62.0), (1.0, 28.0)], rays=13),
          median("anal", "anal", 0.68, 0.79, [(0.0, 0.11), (0.3, 0.11), (1.0, 0.05)], [(0.0, 62.0), (1.0, 26.0)], rays=9),
          pelvic(0.33, 0.13, theta=-74.0), pectoral(0.29, -20.0, 0.14, 22.0, 18.0),
          caudal(fork=0.72, lobe=0.2, spread=32.0)],
    eye_s=0.085, eye_theta=40.0, eye_radius=0.03, head=0.31, mouth=(0.1, -0.12))

PIKE = Anatomy(
    "pike", length_m=1.20,
    top=[(0.0, 0.0), (0.03, 0.018), (0.1, 0.03), (0.2, 0.05), (0.32, 0.068), (0.55, 0.075), (0.75, 0.06), (0.9, 0.04), (1.0, 0.036)],
    bottom=[(0.0, 0.0), (0.03, 0.012), (0.1, 0.022), (0.22, 0.045), (0.4, 0.07), (0.6, 0.075), (0.8, 0.055), (1.0, 0.036)],
    width=[(0.0, 0.0), (0.02, 0.03), (0.1, 0.042), (0.22, 0.05), (0.45, 0.055), (0.8, 0.035), (1.0, 0.016)],
    upper_round=2.3,
    fins=[median("dorsal", "dorsal", 0.70, 0.83, [(0.0, 0.08), (0.5, 0.095), (1.0, 0.07)], [(0.0, 50.0), (1.0, 28.0)], rays=17),
          median("anal", "anal", 0.73, 0.85, [(0.0, 0.08), (0.5, 0.09), (1.0, 0.065)], [(0.0, 50.0), (1.0, 28.0)], rays=14),
          pelvic(0.53, 0.07), pectoral(0.29, -34.0, 0.08, 26.0, 24.0),
          caudal(fork=0.7, lobe=0.15, spread=30.0)],
    eye_s=0.16, eye_theta=48.0, eye_radius=0.017, head=0.31, mouth=(0.16, -0.2))

CARP = Anatomy(
    "carp", length_m=0.70,
    top=[(0.0, 0.0), (0.03, 0.05), (0.12, 0.1), (0.25, 0.17), (0.38, 0.195), (0.55, 0.17), (0.78, 0.1), (0.92, 0.065), (1.0, 0.06)],
    bottom=[(0.0, 0.0), (0.03, 0.04), (0.12, 0.08), (0.3, 0.13), (0.5, 0.14), (0.7, 0.1), (0.88, 0.065), (1.0, 0.06)],
    width=[(0.0, 0.0), (0.04, 0.04), (0.18, 0.075), (0.4, 0.085), (0.75, 0.05), (1.0, 0.022)],
    fins=[median("dorsal", "dorsal", 0.39, 0.79, [(0.0, 0.14), (0.1, 0.15), (0.3, 0.08), (1.0, 0.055)],
                 [(0.0, 70.0), (0.2, 48.0), (1.0, 30.0)], rays=20),
          median("anal", "anal", 0.75, 0.84, [(0.0, 0.12), (0.3, 0.11), (1.0, 0.05)], [(0.0, 64.0), (1.0, 28.0)], rays=7),
          pelvic(0.50, 0.12), pectoral(0.27, -32.0, 0.15, 24.0, 28.0),
          caudal(fork=0.64, lobe=0.22, spread=32.0)],
    eye_s=0.085, eye_theta=36.0, eye_radius=0.019, head=0.27, mouth=(0.035, -0.32),
    barbels=[Barbel("barbel_lip", 0.02, -25.0, 0.04, 0.005, [(0.2, 0.4, 0.8), (0.4, 0.3, 0.7)]),
             Barbel("barbel_corner", 0.045, -35.0, 0.06, 0.006, [(0.3, 0.5, 0.7), (0.5, 0.4, 0.6), (0.6, 0.2, 0.6)])])

WELS = Anatomy(
    "wels", length_m=1.50,
    top=[(0.0, 0.0), (0.02, 0.04), (0.08, 0.06), (0.2, 0.075), (0.32, 0.085), (0.55, 0.07), (0.8, 0.05), (1.0, 0.035)],
    bottom=[(0.0, 0.0), (0.02, 0.035), (0.1, 0.06), (0.25, 0.075), (0.4, 0.075), (0.65, 0.055), (0.9, 0.035), (1.0, 0.03)],
    width=[(0.0, 0.0), (0.02, 0.06), (0.08, 0.095), (0.16, 0.1), (0.3, 0.075), (0.55, 0.045), (0.8, 0.028), (1.0, 0.014)],
    lower_round=2.6,
    fins=[median("dorsal", "dorsal", 0.30, 0.34, [(0.0, 0.05), (0.5, 0.05), (1.0, 0.03)], [(0.0, 65.0), (1.0, 40.0)], rays=4),
          median("anal", "anal", 0.40, 0.985, [(0.0, 0.035), (0.1, 0.06), (0.8, 0.065), (1.0, 0.06)],
                 [(0.0, 48.0), (1.0, 18.0)], rays=40),
          pelvic(0.38, 0.06, theta=-70.0), pectoral(0.18, -42.0, 0.1, 50.0, 14.0, root=0.05, rounded=True, drop=3.0),
          caudal(fork=0.95, lobe=0.09, spread=34.0, upper=1.1, rays=16)],
    eye_s=0.07, eye_theta=40.0, eye_radius=0.008, head=0.22, mouth=(0.07, -0.05),
    barbels=[Barbel("barbel_long", 0.035, 5.0, 0.36, 0.008,
                    [(-0.1, 1.0, 0.1), (0.2, 1.0, 0.2), (0.5, 0.8, 0.4), (0.7, 0.5, 0.5), (0.8, 0.3, 0.6), (0.85, 0.2, 0.5)]),
             Barbel("barbel_chin_a", 0.04, -70.0, 0.06, 0.004, [(0.2, 0.3, 0.9), (0.4, 0.3, 0.8)]),
             Barbel("barbel_chin_b", 0.07, -78.0, 0.05, 0.004, [(0.3, 0.2, 0.9), (0.5, 0.2, 0.8)])])

GRAYLING = Anatomy(
    "grayling", length_m=0.45,
    top=[(0.0, 0.0), (0.03, 0.035), (0.12, 0.075), (0.3, 0.11), (0.42, 0.115), (0.7, 0.08), (0.88, 0.05), (1.0, 0.04)],
    bottom=[(0.0, 0.0), (0.03, 0.03), (0.12, 0.065), (0.35, 0.1), (0.5, 0.1), (0.75, 0.07), (0.9, 0.042), (1.0, 0.04)],
    width=[(0.0, 0.0), (0.03, 0.025), (0.15, 0.055), (0.4, 0.06), (0.75, 0.036), (1.0, 0.016)],
    fins=[median("dorsal", "dorsal", 0.29, 0.60, [(0.0, 0.1), (0.25, 0.17), (0.7, 0.21), (1.0, 0.16)],
                 [(0.0, 74.0), (0.6, 50.0), (1.0, 30.0)], rays=20),
          adipose(0.83, 0.88, 0.035),
          median("anal", "anal", 0.71, 0.80, [(0.0, 0.11), (0.3, 0.1), (1.0, 0.05)], [(0.0, 60.0), (1.0, 24.0)], rays=12),
          pelvic(0.49, 0.12), pectoral(0.21, -28.0, 0.14, 24.0, 30.0),
          caudal(fork=0.55, lobe=0.21, spread=32.0)],
    eye_s=0.075, eye_theta=38.0, eye_radius=0.026, head=0.2, mouth=(0.045, -0.3))

RUDD = Anatomy(
    "rudd", length_m=SMALL_M,
    top=[(0.0, 0.0), (0.03, 0.05), (0.15, 0.11), (0.4, 0.16), (0.55, 0.15), (0.78, 0.09), (0.92, 0.055), (1.0, 0.05)],
    bottom=[(0.0, 0.0), (0.03, 0.04), (0.15, 0.1), (0.4, 0.16), (0.55, 0.15), (0.75, 0.09), (0.9, 0.05), (1.0, 0.05)],
    width=[(0.0, 0.0), (0.04, 0.03), (0.2, 0.05), (0.45, 0.052), (0.75, 0.032), (1.0, 0.015)],
    lower_round=1.55,
    fins=[median("dorsal", "dorsal", 0.56, 0.67, [(0.0, 0.16), (0.3, 0.15), (1.0, 0.06)], [(0.0, 68.0), (1.0, 28.0)], rays=10),
          median("anal", "anal", 0.67, 0.80, [(0.0, 0.13), (0.3, 0.11), (1.0, 0.05)], [(0.0, 60.0), (1.0, 24.0)], rays=11),
          pelvic(0.47, 0.13, theta=-80.0), pectoral(0.25, -30.0, 0.14, 22.0, 30.0),
          caudal(fork=0.6, lobe=0.22, spread=32.0)],
    eye_s=0.085, eye_theta=34.0, eye_radius=0.032, head=0.24, mouth=(0.03, 0.35))

STURGEON = Anatomy(
    "sturgeon", length_m=1.40,
    top=[(0.0, 0.0), (0.04, 0.008), (0.1, 0.018), (0.18, 0.04), (0.3, 0.065), (0.45, 0.072), (0.7, 0.055), (0.88, 0.03), (1.0, 0.02)],
    bottom=[(0.0, 0.0), (0.04, 0.006), (0.12, 0.016), (0.22, 0.04), (0.4, 0.06), (0.6, 0.055), (0.85, 0.028), (1.0, 0.018)],
    width=[(0.0, 0.0), (0.04, 0.012), (0.12, 0.028), (0.25, 0.06), (0.45, 0.068), (0.75, 0.035), (1.0, 0.012)],
    upper_round=1.7, lower_round=2.8,
    fins=[median("dorsal", "dorsal", 0.73, 0.82, [(0.0, 0.08), (0.3, 0.075), (1.0, 0.03)], [(0.0, 56.0), (1.0, 24.0)], rays=12),
          median("anal", "anal", 0.75, 0.83, [(0.0, 0.07), (0.3, 0.065), (1.0, 0.03)], [(0.0, 56.0), (1.0, 24.0)], rays=10),
          pelvic(0.63, 0.07, pitch=25.0), pectoral(0.24, -48.0, 0.12, 56.0, 8.0, root=0.06, drop=3.0),
          Fin("caudal", "caudal", 1.0, 1.0, length=[(0.0, 0.1), (0.35, 0.07), (0.7, 0.16), (1.0, 0.28)],
              angle=[(0.0, -34.0), (0.35, -8.0), (0.7, 8.0), (1.0, 14.0)], rays=20)],
    eye_s=0.17, eye_theta=46.0, eye_radius=0.011, head=0.26, mouth=(0.16, -0.95),
    barbels=[Barbel("barbel_a", 0.105, -78.0, 0.05, 0.004, [(0.1, 0.05, 1.0), (0.3, 0.05, 0.9)]),
             Barbel("barbel_b", 0.105, -86.0, 0.05, 0.004, [(0.1, 0.0, 1.0), (0.3, 0.0, 0.9)])],
    scutes=[Scutes("scute_dorsal", 0.24, 0.71, 90.0, 13, 0.016, paired=False),
            Scutes("scute_lateral", 0.27, 0.95, 8.0, 30, 0.009),
            Scutes("scute_ventral", 0.32, 0.60, -42.0, 11, 0.011)])

BULLHEAD = Anatomy(
    "bullhead", length_m=SMALL_M,
    top=[(0.0, 0.0), (0.03, 0.05), (0.12, 0.08), (0.25, 0.09), (0.4, 0.075), (0.7, 0.05), (1.0, 0.04)],
    bottom=[(0.0, 0.0), (0.03, 0.035), (0.12, 0.055), (0.3, 0.06), (0.5, 0.05), (0.8, 0.04), (1.0, 0.04)],
    width=[(0.0, 0.0), (0.03, 0.07), (0.12, 0.125), (0.22, 0.12), (0.4, 0.075), (0.7, 0.04), (1.0, 0.016)],
    upper_round=2.2, lower_round=3.2,
    fins=[median("dorsal_spiny", "dorsal", 0.33, 0.45, [(0.0, 0.05), (0.4, 0.075), (1.0, 0.04)], [(0.0, 68.0), (1.0, 40.0)], rays=7),
          median("dorsal", "dorsal", 0.47, 0.80, [(0.0, 0.08), (0.5, 0.09), (1.0, 0.06)], [(0.0, 62.0), (1.0, 32.0)], rays=17),
          median("anal", "anal", 0.53, 0.80, [(0.0, 0.07), (0.5, 0.08), (1.0, 0.055)], [(0.0, 58.0), (1.0, 30.0)], rays=12),
          pelvic(0.30, 0.09, yaw=36.0, pitch=20.0, theta=-78.0, rays=4),
          pectoral(0.25, -14.0, 0.24, 64.0, 6.0, rays=15, root=0.08, rounded=True, drop=4.0),
          caudal(fork=1.12, lobe=0.13, spread=26.0, rays=13)],
    eye_s=0.1, eye_theta=62.0, eye_radius=0.024, head=0.32, mouth=(0.09, -0.1))

# ---------------------------------------------------------------- caves
CAVE_TETRA = Anatomy(
    "cave_tetra", length_m=SMALL_M,
    top=[(0.0, 0.0), (0.03, 0.05), (0.15, 0.11), (0.4, 0.15), (0.55, 0.14), (0.8, 0.075), (0.92, 0.05), (1.0, 0.048)],
    bottom=[(0.0, 0.0), (0.03, 0.04), (0.15, 0.09), (0.38, 0.14), (0.55, 0.13), (0.8, 0.08), (0.92, 0.05), (1.0, 0.048)],
    width=[(0.0, 0.0), (0.04, 0.03), (0.2, 0.06), (0.45, 0.06), (0.8, 0.035), (1.0, 0.016)],
    fins=[median("dorsal", "dorsal", 0.46, 0.57, [(0.0, 0.15), (0.3, 0.14), (1.0, 0.06)], [(0.0, 66.0), (1.0, 28.0)], rays=10),
          adipose(0.84, 0.88, 0.035),
          median("anal", "anal", 0.62, 0.84, [(0.0, 0.11), (0.15, 0.1), (1.0, 0.04)], [(0.0, 60.0), (1.0, 22.0)], rays=22),
          pelvic(0.45, 0.1), pectoral(0.25, -30.0, 0.13, 22.0, 30.0),
          caudal(fork=0.52, lobe=0.24, spread=32.0)],
    eye_s=0.09, eye_theta=36.0, eye_radius=0.0, head=0.27, mouth=(0.05, -0.1))

CAVE_LOACH = Anatomy(
    "cave_loach", length_m=SMALL_M,
    top=[(0.0, 0.0), (0.03, 0.04), (0.12, 0.065), (0.35, 0.08), (0.6, 0.07), (0.85, 0.06), (1.0, 0.055)],
    bottom=[(0.0, 0.0), (0.03, 0.03), (0.12, 0.055), (0.35, 0.07), (0.6, 0.06), (0.85, 0.055), (1.0, 0.05)],
    width=[(0.0, 0.0), (0.03, 0.04), (0.12, 0.062), (0.35, 0.065), (0.7, 0.04), (1.0, 0.018)],
    lower_round=2.4,
    fins=[median("dorsal", "dorsal", 0.42, 0.55, [(0.0, 0.12), (0.4, 0.13), (1.0, 0.07)], [(0.0, 64.0), (1.0, 34.0)], rays=9),
          median("anal", "anal", 0.71, 0.79, [(0.0, 0.1), (0.4, 0.1), (1.0, 0.06)], [(0.0, 60.0), (1.0, 30.0)], rays=7),
          pelvic(0.47, 0.1, yaw=30.0, pitch=26.0), pectoral(0.21, -42.0, 0.13, 50.0, 10.0, root=0.04, rounded=True, drop=3.0),
          caudal(fork=0.96, lobe=0.15, spread=26.0, rays=16)],
    eye_s=0.1, eye_theta=48.0, eye_radius=0.011, head=0.22, mouth=(0.05, -0.75),
    barbels=[Barbel("barbel_front", 0.015, -40.0, 0.07, 0.004, [(-0.2, 0.3, 0.6), (0.1, 0.5, 0.6), (0.3, 0.5, 0.5)]),
             Barbel("barbel_mid", 0.03, -55.0, 0.08, 0.004, [(0.0, 0.6, 0.6), (0.3, 0.6, 0.5), (0.5, 0.4, 0.5)]),
             Barbel("barbel_corner", 0.045, -50.0, 0.09, 0.004, [(0.2, 0.8, 0.4), (0.5, 0.7, 0.4), (0.7, 0.4, 0.4)])])

# ---------------------------------------------------------------- magic biome
VEIL = Anatomy(
    "veil", length_m=0.40,
    top=[(0.0, 0.0), (0.03, 0.05), (0.15, 0.1), (0.4, 0.13), (0.6, 0.12), (0.85, 0.08), (1.0, 0.07)],
    bottom=[(0.0, 0.0), (0.03, 0.04), (0.15, 0.09), (0.4, 0.13), (0.6, 0.12), (0.85, 0.08), (1.0, 0.07)],
    width=[(0.0, 0.0), (0.04, 0.035), (0.2, 0.065), (0.45, 0.065), (0.8, 0.04), (1.0, 0.02)],
    fins=[median("dorsal", "dorsal", 0.50, 0.80, [(0.0, 0.18), (0.4, 0.34), (1.0, 0.4)], [(0.0, 70.0), (1.0, 20.0)],
                 rays=12, sag=0.06),
          median("anal", "anal", 0.38, 0.88, [(0.0, 0.12), (0.4, 0.38), (1.0, 0.45)], [(0.0, 64.0), (1.0, 18.0)],
                 rays=26, sag=0.1),
          Fin("pelvic", "paired", 0.38, 0.40, length=[(0.0, 0.34), (0.5, 0.3), (1.0, 0.2)], angle=[(0.0, 4.0), (1.0, -4.0)],
              theta0=-76.0, theta1=-80.0, yaw=10.0, pitch=58.0, rays=3, columns=8),
          pectoral(0.27, -20.0, 0.11, 30.0, 20.0, rays=10, rounded=True),
          caudal(fork=1.18, lobe=0.55, spread=46.0, rays=24, sag=0.12)],
    eye_s=0.085, eye_theta=36.0, eye_radius=0.035, head=0.25, mouth=(0.035, 0.4))

LANTERN = Anatomy(
    "lantern", length_m=0.35,
    top=[(0.0, 0.0), (0.03, 0.06), (0.15, 0.1), (0.35, 0.11), (0.6, 0.09), (0.85, 0.05), (1.0, 0.04)],
    bottom=[(0.0, 0.0), (0.03, 0.05), (0.15, 0.095), (0.35, 0.11), (0.6, 0.09), (0.85, 0.05), (1.0, 0.04)],
    width=[(0.0, 0.0), (0.04, 0.035), (0.2, 0.055), (0.45, 0.052), (0.8, 0.03), (1.0, 0.014)],
    lower_round=1.8,
    fins=[median("dorsal", "dorsal", 0.42, 0.56, [(0.0, 0.13), (0.3, 0.13), (1.0, 0.05)], [(0.0, 64.0), (1.0, 26.0)], rays=12),
          adipose(0.83, 0.87, 0.03),
          median("anal", "anal", 0.58, 0.80, [(0.0, 0.1), (0.2, 0.1), (1.0, 0.04)], [(0.0, 58.0), (1.0, 22.0)], rays=18),
          pelvic(0.41, 0.1), pectoral(0.27, -5.0, 0.13, 22.0, 16.0),
          caudal(fork=0.55, lobe=0.21, spread=30.0)],
    eye_s=0.11, eye_theta=32.0, eye_radius=0.055, head=0.31, mouth=(0.18, -0.25))

SPECIES = {a.name: a for a in (TROUT, PERCH, PIKE, CARP, WELS, GRAYLING, RUDD, STURGEON, BULLHEAD,
                               CAVE_TETRA, CAVE_LOACH, VEIL, LANTERN)}
