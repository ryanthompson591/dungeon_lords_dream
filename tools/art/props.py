"""Sculpts dungeon props and weapons that don't bend. Run: python props.py [names...]"""
import os
import sys

import mesh
from sdf import *

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "%s", "%s.glb")

IRON = dict(wear=1.2, dirt=.7, blotch=.3)


def rusty(amount):
    return lambda p, n, c: tint(c, "7a3d1c", amount * smoothstep(-.1, .5, noise(p, 17, 7) + .5 * noise(p, 45, 8)))


def grain(axis, h="3a2414"):
    """Wood grain running along an axis."""
    def f(p, n, c):
        s = [38., 38., 38.]
        s[axis] = 2.5
        return tint(c, h, .5 + .7 * noise(p, s, 12))
    return f


def wood(p, axis, k=.006):
    s = [34., 34., 34.]
    s[axis] = 2.2
    return k * noise(p, s, 12) + k * .7 * noise(p, 7, 13)


# Rusty dagger: blade up +y, held at the origin

def blade(p):
    y = p[:, 1]
    w = .027 * smoothstep(.43, .3, y) ** .6 + .001 + .0035 * noise(p, 40, 3)
    x = np.abs(p[:, 0] - .01 * smoothstep(.2, .43, y))
    d = np.maximum(x + np.abs(p[:, 2]) * 2.2 - w, np.maximum(.07 - y, y - .43)) * .42
    # Nicks along one edge.
    for at, r in ((.17, .010), (.255, .007), (.33, .012)):
        d = cut(.003, d, length(p[:, :2] - vec(.032, at)) - r)
    return d


def hilt(p):
    grip = np.hypot(p[:, 0], p[:, 2] * 1.25) - .0165 - .003 * np.sin(p[:, 1] * 330 + np.arctan2(p[:, 0], p[:, 2]))
    return np.maximum(grip, np.abs(p[:, 1]) - .068) * .7


def guard(p):
    d = path(p, [(-.062, .062, 0), (0, .076, 0), (.064, .079, 0)], [.011, .014, .009])
    return join(.012, np.minimum(d, ellipsoid(p, (0, -.08, 0), (.024, .02, .02))), cone(p, (0, .07, 0), (0, .09, 0), .016, .01))


# What the village's people carry, held at the origin like the dagger

def shaft(p, low, high, r=.0165):
    return (np.maximum(np.hypot(p[:, 0], p[:, 2]) - r - .003 * noise(p * vec(1, .2, 1), 30, 3), np.maximum(low - p[:, 1], p[:, 1] - high))) * .9


def hammer_head(p):
    d = box(p - vec(0, .30, 0), (.082, .040, .040), .010)
    d = cut(.006, d, np.abs(np.abs(p[:, 0]) - .045) - .006 + 9 * np.maximum(0, .034 - np.maximum(np.abs(p[:, 1] - .30), np.abs(p[:, 2]))))
    return np.minimum(d, cylinder(p - vec(0, .345, 0), .017, .010, .004)) + .002 * noise(p, 40, 4)


# What the Warrens carry

def cleaver_blade(p):
    """A slab of iron sharpened on one side, with a hook at the end."""
    x, y = p[:, 0], p[:, 1]
    edge = .098 + .026 * smoothstep(.30, .52, y) - .20 * np.maximum(0, y - .55) + .003 * noise(p, 45, 21)
    outline_ = np.maximum(np.maximum(x - edge, -.020 - x - .10 * np.maximum(0, y - .45)), np.maximum(.095 - y, y - .60 + .45 * np.maximum(0, .05 - x)))
    thick = .0095 * smoothstep(.0, .055, edge - x) + .0012
    d = np.maximum(outline_, np.abs(p[:, 2]) - thick) * .6
    for at, r in ((.21, .013), (.36, .009), (.47, .015)):
        d = cut(.003, d, length(p[:, :2] - vec(.112 + .015 * (at > .4), at)) - r)
    return cut(.003, d, length(p[:, :2] - vec(.030, .53)) - .014)


def spear_head(p):
    """Chipped stone, lashed into a split pole."""
    y = p[:, 1]
    w = np.minimum(.052 * smoothstep(1.17, .98, y) ** .75, .018 + .30 * np.maximum(0, y - .86)) + .001
    near, second, _ = cells(p * vec(1, 1, .4), 26, 22)
    d = np.maximum(np.abs(p[:, 0]) + np.abs(p[:, 2]) * 2.0 - w, np.maximum(.86 - y, y - 1.17)) * .45
    return d + .0035 * smoothstep(.0, .5, near) - .001


def club_wood(p):
    """The root end of a young tree."""
    y = p[:, 1]
    d = path(p, [(0, -.24, 0), (.006, .20, 0), (-.010, .55, .006), (.004, .86, 0)], [.021, .027, .060, .082]) + wood(p, 1, .006)
    for a, h in ((20, .84), (150, .74), (265, .90), (85, .60)):
        x, z = np.sin(np.radians(a)), np.cos(np.radians(a))
        d = join(.03, d, cone(p, (.04 * x, h, .04 * z), (.125 * x, h + .045, .125 * z), .034, .016))
    return d * .85


def club_iron(p):
    d = np.maximum(np.abs(np.hypot(p[:, 0], p[:, 2]) - .060 - .14 * np.maximum(0, p[:, 1] - .47)) - .009, np.abs(p[:, 1] - .50) - .022)
    return np.minimum(d, np.min([cone(p, (.05 * x, h, .05 * z), (.135 * x, h + .01, .135 * z), .012, .001) for x, z, h in ((.7, .7, .68), (-.8, .5, .82), (-.2, -1, .70), (.95, -.3, .78))], 0)) * .8


def lashing(p):
    d = np.hypot(p[:, 0], p[:, 2] * 1.05) - .0235 - .004 * np.sin((y := p[:, 1]) * 380 + np.arctan2(p[:, 0], p[:, 2]))
    return np.maximum(d, np.abs(y - .865) - .045) * .7


def leather_wrap(p):
    return np.maximum(np.hypot(p[:, 0], p[:, 2]) - .0205 - .002 * np.sin(p[:, 1] * 300 + np.arctan2(p[:, 0], p[:, 2])), np.abs(p[:, 1] + .02) - .065) * .8


MUG = vec(.075, .0, 0)  # The hand holds the handle.


def mug_wood(p):
    q = p - MUG
    a = np.arctan2(q[:, 0], q[:, 2])
    r = np.hypot(q[:, 0], q[:, 2]) - .052 + .06 * (q[:, 1] + .07) * .25 + .003 * smoothstep(.25, .0, np.abs(np.sin(a * 5)))
    d = np.maximum(r, np.abs(q[:, 1]) - .072)
    d = np.maximum(d, -np.maximum(r + .010, .056 - q[:, 1]))
    return np.minimum(d, path(p, [(.030, .045, 0), (-.012, .038, 0), (-.018, -.005, 0), (-.008, -.040, 0), (.030, -.045, 0)], [.010, .011, .011, .011, .010]))


def mug_iron(p):
    q = p - MUG
    r = np.hypot(q[:, 0], q[:, 2]) - .0545 + .06 * (q[:, 1] + .07) * .25
    return np.maximum(np.abs(r) - .003, np.abs(np.abs(q[:, 1]) - .042) - .009)


def foam(p):
    q = p - MUG
    return ellipsoid(q, (0, .064, 0), (.045, .020, .045)) + .006 * noise(q, 55, 5)


def staff_wood(p):
    y = p[:, 1]
    q = p.copy()
    q[:, 0] += .010 * np.sin(y * 5)
    d = shaft(q, -.78, .62, .017 + .006 * smoothstep(.2, .6, y))
    d = d - .006 * smoothstep(.5, .9, noise(p * vec(1, .4, 1), 14, 6))
    # The top splits into three roots that close around a stone.
    for a in (0, 120, 240):
        x, z = np.sin(np.radians(a)), np.cos(np.radians(a))
        d = join(.012, d, path(q, [(0, .58, 0), (.050 * x, .66, .050 * z), (.056 * x, .75, .056 * z), (.020 * x, .82, .020 * z)], [.020, .014, .011, .004]))
    return d


def staff_stone(p):
    q = p + vec(.010 * np.sin(3.55), -.725, 0)
    near, second, _ = cells(q, 42, 6)
    return length(q) - .040 + .003 * smoothstep(.12, .0, second - near)


def violet(p, n, ao, edge):
    return mix(hexcol("3a4ab8"), hexcol("a8d8ff"), smoothstep(-.5, .6, noise(p, 30, 5))[:, None])


def bow_wood(p):
    pts, radii = [], []
    for t in np.linspace(-1, 1, 15):
        pts.append((0, t * .62, .02 - .20 * abs(t) ** 1.7 + .075 * max(0, abs(t) - .82) / .18))
        radii.append(.0165 - .0095 * abs(t))
    return path(p, pts, radii)


def bow_string(p):
    return cone(p, (0, -.60, -.100), (0, .60, -.100), .0022, .0022)


def old_sword(p):
    """A long blade the grave has been at."""
    y = p[:, 1]
    w = .040 * smoothstep(1.02, .80, y) ** .7 + .001 + .005 * noise(p, 26, 13)
    d = np.maximum(np.abs(p[:, 0]) + np.abs(p[:, 2]) * 2.4 - w, np.maximum(.08 - y, y - 1.02)) * .4
    for at, r_, side in ((.27, .016, 1), (.41, .010, -1), (.56, .020, 1), (.72, .012, -1), (.83, .014, 1)):
        d = cut(.004, d, np.hypot(p[:, 0] - side * .046, y - at) - r_)
    return d


def old_guard(p):
    d = path(p, [(-.125, .100, 0), (-.05, .078, 0), (.05, .078, 0), (.125, .062, 0)], [.012, .016, .016, .010])
    return np.minimum(d, ellipsoid(p, (0, -.105, 0), (.027, .027, .024))) + .002 * noise(p, 40, 4)


def old_grip(p):
    return np.maximum(np.hypot(p[:, 0], p[:, 2]) - .0185 - .002 * np.sin(p[:, 1] * 260 + np.arctan2(p[:, 0], p[:, 2])), np.abs(p[:, 1]) - .09) * .8


# Round shield: its face is +z, held at the origin

def shield_dome(p):
    return np.abs(length(p + vec(0, 0, .70)) - .86)


def shield_wood(p):
    r = np.hypot(p[:, 0], p[:, 1])
    d = np.maximum(shield_dome(p) - .014, np.maximum(r - .40 - .006 * noise(p, 22, 3), -p[:, 2]))
    plank_ = smoothstep(.010, .003, np.abs(np.mod(p[:, 0] + .055, .11) - .055))
    d = d * .9 + .005 * plank_
    return cut(.006, d, ellipsoid(p, (.30, .30, .05), (.09, .07, .2)))


def shield_iron(p):
    r = np.hypot(p[:, 0], p[:, 1])
    rim = np.maximum(shield_dome(p) - .021, np.abs(r - .392) - .022)
    band = np.maximum(shield_dome(p) - .020, np.maximum(np.abs(p[:, 1]) - .026, r - .39))
    d = np.minimum(np.maximum(rim, -p[:, 2]), np.maximum(band, -p[:, 2]))
    d = cut(.006, d, ellipsoid(p, (.31, .31, .05), (.085, .065, .2)))
    boss = np.maximum(ellipsoid(p, (0, 0, .165), (.088, .088, .075)), .13 - p[:, 2])
    a = np.arctan2(p[:, 1], p[:, 0])
    k = np.round(a / (np.pi / 5)) * (np.pi / 5)
    c = np.stack([np.cos(k) * .392, np.sin(k) * .392, np.full(len(p), .085, F)], 1).astype(F)
    return np.min([d, boss, ellipsoid(p - c, (0, 0, 0), (.014, .014, .014))], 0) + .003 * noise(p, 24, 4)


def axe_head(p):
    x, y = p[:, 0], p[:, 1] - .62
    m = np.abs(x)
    edge = np.hypot(m - .02, y) - .165
    d = np.maximum(edge, np.abs(y) - .035 - .42 * np.maximum(0, m - .02))
    d = np.maximum(d, np.abs(p[:, 2]) - .024 + .125 * m)
    d = np.minimum(d * .8, box(p - vec(0, .62, 0), (.030, .055, .028), .008))
    return np.minimum(d, cone(p, (0, .68, 0), (0, .80, 0), .014, .002)) + .0015 * noise(p, 45, 4)


# Wall torch: hangs on a wall behind it at z = 0, the flame is above (0, .62, .3)

def torch_iron(p):
    plate = box(p - vec(0, .1, .02), (.09, .2, .02), .015) + .006 * noise(p, 14, 2)
    arm = path(p, [(0, .02, .03), (0, -.02, .14), (0, .08, .24), (0, .2, .27)], [.026, .022, .022, .024])
    d = join(.03, plate, arm)
    d = np.minimum(d, torus(p - vec(0, .24, .275), .062, .017))
    cage = np.abs(np.hypot(p[:, 0], p[:, 2] - .295) - .06 - .13 * np.clip(p[:, 1] - .3, 0, .3)) - .008
    a = np.arctan2(p[:, 2] - .295, p[:, 0])
    bars = np.abs(np.sin(a * 2.5)) * np.hypot(p[:, 0], p[:, 2] - .295) / 2.5 - .012
    d = np.minimum(d, np.maximum(np.maximum(cage, bars), np.abs(p[:, 1] - .42) - .13) * .7)
    d = np.minimum(d, torus(p - vec(0, .55, .295), .092, .015))
    for y in (.23, -.04):
        d = np.minimum(d, ellipsoid(p, (0, y, .042), (.022, .022, .014)))
    return d


def torch_shaft(p):
    return cone(p, (0, .02, .25), (0, .4, .295), .03, .042) + wood(p, 1)


def torch_coal(p):
    return ellipsoid(p, (0, .49, .295), (.078, .07, .078)) + .014 * noise(p, 22, 5)


def ember(p, n, ao, edge):
    return mix(hexcol("ff7a18"), hexcol("ffe9a0"), smoothstep(-.4, .5, noise(p, 22, 5))[:, None])


# Timber frame that props up a tunnel: spans x, 3 m clear between the posts

def beams(p):
    d = np.full(len(p), 9, F)
    for x, tilt, w in ((-1.56, 2, .16), (1.54, -3, .15)):
        q = rotate(p, (x, 1.05, 0), z=tilt)
        d = np.minimum(d, box(q, (w, 1.12, .15), .035) + wood(p + x, 1, .016))
    q = rotate(p, (.02, 2.22, .0), z=1.6)
    d = np.minimum(d, box(q, (1.93, .15, .17), .04) + wood(p, 0, .016))
    for s in (-1, 1):
        d = np.minimum(d, cone(p, (s * 1.5, 1.55, 0), (s * .95, 2.13, 0), .085, .075) + wood(p, 1, .01))
    return d


def nails(p):
    q = mirror(p)
    d = np.full(len(p), 9, F)
    for x, y in ((1.5, 2.17), (1.62, 2.24), (1.0, 2.2), (1.46, 1.62)):
        d = np.minimum(d, ellipsoid(q, (x, y, .19), (.035, .035, .025)))
    strap = np.abs(box(q - vec(1.55, 1.9, 0), (.19, .05, .18), .03)) - .012
    return np.minimum(d, strap)


# Chest: faces +z. The lid is its own piece, turning about HINGE.

HINGE = (0, .58, -.4)


def lid_round(p, r):
    return np.hypot((p[:, 1] - .58) * 1.05, p[:, 2]) - r


def plank(t, w):
    return .012 * smoothstep(.016, .004, np.abs(np.mod(t, w) - w / 2))


def base_wood(p):
    d = box(p - vec(0, .3, 0), (.6, .28, .38), .03) + plank(p[:, 1], .19) * (p[:, 1] < .5)
    return cut(.01, d, box(p - vec(0, .5, 0), (.52, .2, .31), .02)) + wood(p, 0, .008)


def lid_wood(p):
    d = np.maximum(np.maximum(lid_round(p, .4), .59 - p[:, 1]), np.abs(p[:, 0]) - .6)
    d = np.maximum(d, -np.maximum(lid_round(p, .33), np.abs(p[:, 0]) - .54))
    return d + plank(np.arctan2(p[:, 1] - .58, p[:, 2]) * .4 + .1, .21) + wood(p, 0, .008)


def bands(p):
    ax = np.abs(p[:, 0])
    return np.minimum(np.abs(ax - .57) - .062, np.abs(ax - .24) - .045)


def rivets(p, points):
    q = mirror(p)
    return np.min([ellipsoid(q, (x, y, z), (.026, .026, .022)) for x in (.57, .24) for y, z in points], 0)


def base_iron(p):
    y = p[:, 1]
    shell = np.maximum(box(p - vec(0, .3, 0), (.625, .3, .405), .03), y - .582)
    shell = np.maximum(shell, -box(p - vec(0, .5, 0), (.53, .25, .32), .02))
    d = np.maximum(shell, np.minimum(np.minimum(bands(p), np.abs(y - .55) - .032), y - .085)) + .004 * noise(p, 20, 4)
    return np.minimum(d, rivets(p, ((.2, .405), (.42, .405))))


def lid_iron(p):
    y = p[:, 1]
    shell = np.maximum(np.maximum(lid_round(p, .428), .59 - y), np.abs(p[:, 0]) - .625)
    shell = np.maximum(shell, -np.maximum(lid_round(p, .345), np.abs(p[:, 0]) - .55))
    d = np.maximum(shell, np.minimum(bands(p), y - .65)) + .004 * noise(p, 20, 4)
    return np.minimum(d, rivets(p, ((.8, .37), (.96, .2))))


def lock(p):
    d = box(p - vec(0, .6, .425), (.1, .12, .03), .025)
    d = join(.02, d, ellipsoid(p, (0, .59, .45), (.07, .075, .02)))
    d = cut(.006, d, ellipsoid(p, (0, .61, .475), (.02, .02, .03)))
    return cut(.006, d, cone(p, (0, .6, .475), (0, .54, .475), .009, .016))


def coins(p):
    """A heap of coins, each cell of a jittered pattern being one tilted coin."""
    heap = ellipsoid(p, (0, .4, 0), (.6, .2, .4))
    near, second, ident = cells(p, 13, 41)
    d = heap - .022 * (ident - .5) - .014 * smoothstep(.0, .25, second - near)
    return np.maximum(d, box(p - vec(0, .45, 0), (.53, .3, .32), .02))


# Bones of someone who came before

def bones(p):
    d = np.full(len(p), 9, F)
    for a, b in (((-.35, .03, .1), (.1, .04, .28)), ((-.1, .07, .3), (.3, .03, .02)), ((.15, .03, -.25), (.42, .04, -.02))):
        q = vec(*b) - vec(*a)
        q = q / np.sqrt(q @ q)
        side = vec(-q[2], 0, q[0]) * F(.026)
        one = cone(p, a, b, .021, .019)
        for e in (vec(*a), vec(*b)):
            one = join(.02, one, length(p - e - side) - .032, length(p - e + side) - .03)
        d = np.minimum(d, one)
    for i in range(4):
        z = -.3 + i * .075
        d = np.minimum(d, path(p, [(-.4, .02, z), (-.36, .13 + .01 * i, z + .01), (-.22, .18, z + .02), (-.1, .12, z + .01), (-.09, .02, z)], [.012, .016, .017, .015, .01]))
    s = rotate(p, (.05, .13, -.08), y=30, x=12)
    m = mirror(s)
    k = ellipsoid(s, (0, .03, -.02), (.115, .115, .14))
    k = join(.03, k, box(s - vec(0, -.065, .055), (.055, .045, .05), .02))
    k = cut(.015, k, ellipsoid(m, (.045, .01, .11), (.031, .033, .05)))
    k = cut(.008, k, ellipsoid(s, (0, -.035, .12), (.014, .022, .04)))
    k = k + .004 * (np.abs(m[:, 0] - .0) < .05) * (np.sin(s[:, 0] * 260) > .5) * smoothstep(-.06, -.07, s[:, 1])
    return np.minimum(d, k) + .003 * noise(p, 30, 5)


# Stairs between the levels of the dungeon. They climb towards -x, along a wall behind them at -z. Those going down are the
# same flight sunk into the floor, in a shaft with a kerb around it. DungeonView leaves a hole in the floor for that.

STEPS, RISE, RUN, WIDE = 7, .30, .357, .55
SUNK_RISE = .18  # Less steep, or the edge of the shaft would hide the lower steps from above.


def flight(p, RISE=RISE):
    d = np.full(len(p), 9, F)
    for i in range(STEPS):
        right, top = STEPS * RUN / 2 - i * RUN, (i + 1) * RISE
        middle = (right - STEPS * RUN / 2) / 2
        lean = .012 * np.sin(i * 2.4)
        d = np.minimum(d, box(p - vec(middle, top - RISE / 2 + lean, 0), (right - middle + .02, RISE / 2, WIDE), .03))
    # Worn hollow in the middle by many feet, and cracked.
    near, second, _ = cells(p * vec(1, 1, 1.3), 3.4, 21)
    return d + .014 * smoothstep(.45, .0, np.abs(p[:, 2])) + .012 * smoothstep(.07, .0, second - near) + .010 * noise(p, 9, 22) + .004 * noise(p, 38, 23)


def sunk_flight(p):
    return flight(p + vec(0, STEPS * SUNK_RISE, 0), SUNK_RISE)


def shaft_wall(p):
    """Rough blocks lining the shaft, their tops making the kerb. The end where the steps begin has none."""
    q = p - vec(0, -.62, 0)
    end = STEPS * RUN / 2
    kerb = box(q, (end + .17, .74, WIDE + .17), .03)
    d = np.maximum(kerb, -box(q - vec(-.10, .2, 0), (end + .10, 1.2, WIDE - .02), .01))
    d = np.maximum(d, -box(p - vec(-end - .1, .6, 0), (.2, .62, WIDE + .02), .01))
    near, second, ident = cells(p * vec(1, 1.5, 1), 2.6, 24)
    return d + .016 * smoothstep(.07, .0, second - near) - .016 * (ident - .5) + .006 * noise(p, 11, 25)


def sooty(p, n, c):
    """Darker the deeper it goes."""
    return tint(c, "0c0a10", smoothstep(-.25, -1.15, p[:, 1]) * .9)


# Mushrooms that glow in the second level

SHROOMS = ((0, .34, 0, .15), (.19, .20, .07, .10), (-.17, .24, .06, .115), (.07, .13, .20, .07), (-.09, .11, .21, .055), (.25, .10, -.08, .05))


def stalks(p):
    d = np.full(len(p), 9, F)
    for x, y, z, r in SHROOMS:
        d = np.minimum(d, path(p, [(x * .72, -.03, z * .72), (x * .8, y * .5, z * .85), (x, y, z)], [r * .30, r * .20, r * .18]))
    return d + .003 * noise(p * vec(1, .2, 1), 60, 31)


def caps(p):
    d = np.full(len(p), 9, F)
    for x, y, z, r in SHROOMS:
        q = rotate(p, (x, y, z), x=z * 60, z=-x * 60)
        cap = np.maximum(ellipsoid(q, (0, 0, 0), (r, r * .72, r)), -.006 - q[:, 1])
        d = np.minimum(d, cut(.01, cap, ellipsoid(q, (0, -r * .28, 0), (r * .86, r * .5, r * .86))))
    return d + .003 * noise(p, 30, 32)


def foxfire(p, n, ao, edge):
    spots = smoothstep(.30, .16, cells(p, 26, 33)[0])
    return mix(hexcol("0c5a50"), hexcol("7af0c0"), np.clip(.25 + .35 * noise(p, 16, 34) + .6 * spots, 0, 1)[:, None])


STAIR = paint("7a7068", wear=.7, dirt=.8, blotch=.25, extra=sooty)
WOOD = paint("6d4a2c", wear=.6, dirt=.75, blotch=.2, extra=grain(1))
WOOD_X = paint("6d4a2c", wear=.6, dirt=.75, blotch=.2, extra=grain(0))
METAL = paint("5d5a58", extra=rusty(.6), **IRON)

CHEST_WOOD = paint("74441f", wear=.6, dirt=.75, blotch=.2, extra=grain(0))
CHEST_IRON = paint("625c56", extra=rusty(.35), **IRON)
GOLD = paint("d39a2a", wear=.8, dirt=.7)
BONE = paint("c4b48f", wear=.35, dirt=.8, blotch=.2, extra=lambda p, n, c: tint(c, "5c4a33", .5 * smoothstep(.1, .0, p[:, 1]) + .3 * noise(p, 12, 6)))
STILL = (0, 0, 0)

# A patchwork blanket over somebody asleep on their back. In metres / BED, with the bed's middle at 0 and the head at -z.
BED = 3.0


def smoothmax(a, b, k=.11):
    h = np.clip(.5 + .5 * (a - b) / k, 0, 1)
    return b + (a - b) * h + k * h * (1 - h)


def blanket_height(x, z):
    """How high the cloth lies over the body beneath it."""
    def bump(cx, half, top, soft=1.0):
        return top - ((x - cx) / half) ** 2 * .16 * soft
    down = smoothstep(-.35, .95, z)
    h = np.full(len(x), .70, F)
    h = smoothmax(h, np.where(z < .35, bump(0, .30, .965 - .05 * smoothstep(-.3, .2, z)), 0))
    for s in (-1, 1):
        h = smoothmax(h, bump(s * (.11 + .02 * down), .17, .925 - .06 * down) - smoothstep(.95, 1.10, z) * .3 - smoothstep(.1, -.2, z) * .3)
        h = smoothmax(h, .99 - ((x - s * .17) / .13) ** 2 * .12 - np.abs(z - .97) * .9)          # Toes
    h = h + .012 * noise(np.stack([x * 1.5, z * 0, z * .8], 1).astype(F), 4, 3) + .010 * np.sin(x * 21 + z * 6 + 3 * noise(np.stack([x, 0 * x, z], 1).astype(F), 2, 4)) * smoothstep(.0, .5, np.abs(x) + .2)
    return h


def blanket(p):
    q = p * F(BED)
    x, z = q[:, 0], q[:, 2]
    over = np.maximum(np.abs(x) - .72, 0)
    h = blanket_height(np.clip(x, -.72, .72), z)
    sheet = np.maximum(q[:, 1] - h, h - .11 - q[:, 1]) * .7
    sheet = np.maximum(sheet, np.abs(x) - .76)
    hang = np.maximum(np.abs(np.abs(x) - .775 - .012 * np.sin(z * 17 + np.sign(x)) * smoothstep(.7, .45, q[:, 1])) - .022, np.maximum(q[:, 1] - .70, .40 + .02 * np.sin(z * 5) - q[:, 1]))
    d = np.maximum(join(.05, sheet, hang), np.maximum(-.37 + .02 * np.sin(x * 7) - z, z - 1.27))
    fold = np.maximum(np.abs(q[:, 1] - h - .022) - .024, np.maximum(np.abs(z + .28 + .02 * np.sin(x * 5)) - .10, np.abs(x) - .77))
    return np.minimum(d, fold * .7) / F(BED)


def pillow(p):
    """Stuffed with straw, and dented by her head."""
    q = p * F(BED) - vec(0, .74, -.95)
    u, w = np.abs(q[:, 0]) / .60, np.abs(q[:, 2]) / .31
    fat = .125 * np.sqrt(np.clip(1 - np.maximum(u, 0) ** 4, 0, 1) * np.clip(1 - w ** 4, 0, 1)) + .012 - .055 * np.exp(-((q[:, 0] / .20) ** 2 + ((q[:, 2] - .03) / .19) ** 2)) * (q[:, 1] > 0)
    d = np.maximum((np.abs(q[:, 1]) - fat) * .55, np.maximum(np.abs(q[:, 0]) - .62, np.abs(q[:, 2]) - .33))
    return (d + .008 * noise(q, 7, 8) + .004 * np.sin(q[:, 0] * 30 + 6 * noise(q, 4, 9))) / F(BED)


def spread_hair():
    """Laura's hair, lying loose on the pillow to either side of her head."""
    rng = np.random.default_rng(12)
    locks = []
    for a in np.concatenate([np.linspace(-172, -12, 40), np.linspace(12, 172, 40)]):
        side, way = np.sign(a), np.radians(a + rng.uniform(-6, 6))
        long, wave, spread = rng.uniform(.30, .44), rng.uniform(0, 6), rng.uniform(.10, .55)
        x, z, pts, r = np.sin(way) * .075, -.90 - np.cos(way) * .075, [], []
        for k in np.linspace(0, 1, 11):
            out = np.hypot(x, z + .90)
            pts.append((x, .835 + .035 * min(1, (out / .22) ** 2) - .11 * smoothstep(-.72, -.58, np.float32(z)) + rng.uniform(-.002, .002), z))
            r.append(.0150 * (1 - k ** 2) ** .7 + .0025)
            # They set out from the head, then turn down towards the shoulders.
            turn = mix(way, side * (np.pi - spread), min(1, k * 1.9)) + .28 * np.sin(wave + k * 8) * k
            x, z = x + np.sin(turn) * long / 10, z - np.cos(turn) * long / 10
            if k > .2 and abs(x) < .115:
                x = side * .115
        locks.append((pts, r))

    def f(p):
        q = p * F(BED)
        d = np.full(len(p), 9, F)
        for pts, r in locks:
            d = join(.016, d, path(q, pts, r))
        return (d + .003 * noise(q * vec(1, .3, 1), 60, 10)) / F(BED)
    return f


def patchwork(p, n, c):
    q = p * F(BED)
    u, v = q[:, 0] / .26 + 20.5, q[:, 2] / .26 + 20.3
    i, j = np.floor(u), np.floor(v)
    cloths = np.array([hexcol(h) for h in ("6e2a30", "7d3a2c", "4a4a35", "8a6a44", "5a2630", "3f4450", "7a5236")])
    c = cloths[((i * 5 + j * 3 + i * j) % len(cloths)).astype(int)].astype(F)
    edge = np.minimum(.5 - np.abs(u - i - .5), .5 - np.abs(v - j - .5))
    c = c * (1 + .12 * noise(q, 30, 5) + .10 * noise(q, 7, 6))[:, None]
    c = tint(c, "1d1512", smoothstep(.05, .015, edge) * .6)
    stitch = (np.abs(edge - .10) < .018) & (np.mod((np.where(np.abs(u - i - .5) > np.abs(v - j - .5), v, u)) * 7, 1) < .55)
    c = tint(c, "b9a27a", stitch * .55)
    linen = (q[:, 2] < -.16) & (q[:, 1] > .70)
    return tint(c, "b3a688", (linen & (q[:, 2] < -.165 + .02 * np.sin(q[:, 0] * 5))) * .92)

# Helmets, made around where the hero's eyes are. HeroGear hangs them from the bone of his head, which is in his neck.

EYES = vec(0, .212, .02)
SKULL = vec(0, .040, -.030)


def shell(q, grow, thick):
    """A skin round the hair."""
    r = .134 + grow
    return np.abs(ellipsoid(q, tuple(SKULL), (r, r * 1.10, r * 1.13))) - thick


def brim(q):
    """How low it comes: to the brow in front, and lower behind."""
    return -.062 + .115 * smoothstep(-.05, .06, q[:, 2])


def cap(p):
    q = p - EYES
    seams = smoothstep(.006, .0, np.abs(q[:, 0])) + smoothstep(.006, .0, np.abs(q[:, 2] + .03))
    return np.maximum(shell(q, 0, .006), brim(q) - q[:, 1]) + .003 * seams + .002 * noise(p, 40, 51)


def cap_band(p):
    q = p - EYES
    flaps = np.maximum(np.abs(ellipsoid(q, (0, -.01, -.025), (.130, .20, .127))) - .007, box(mirror(q) - vec(.12, -.055, -.014), (.06, .075, .042), .02))
    return np.minimum(np.maximum(shell(q, .006, .008), np.abs(q[:, 1] - brim(q) - .012) - .014), flaps)


def helm(p):
    q = p - EYES
    cheeks = np.maximum(np.abs(ellipsoid(q, (0, -.02, -.015), (.132, .22, .128))) - .006, box(mirror(q) - vec(.105, -.055, .010), (.050, .090, .070), .015))
    nape = np.maximum(np.maximum(np.abs(ellipsoid(q, (0, -.05, -.040), (.138, .20, .150))) - .006, q[:, 2] + .06), np.abs(q[:, 1] + .075) - .055)
    return np.minimum(np.minimum(np.maximum(shell(q, .003, .006), brim(q) - q[:, 1]), cheeks), nape) + .0015 * noise(p, 30, 52)


def helm_trim(p):
    q = p - EYES
    ridge = np.maximum(np.maximum(shell(q, .012, .010), np.abs(q[:, 0]) - .011), .045 - q[:, 1])
    brow = np.maximum(shell(q, .009, .008), np.abs(q[:, 1] - .056) - .010)
    nose = box(q - vec(0, .012, .126), (.011, .048, .007), .004)
    return np.minimum(np.minimum(ridge, brow), nose)


MODELS = {
    "bedding": ("props", [
        ("blanket", [Part(blanket, paint("6e2a30", wear=.5, dirt=.5, blotch=.12, extra=patchwork), None, .95)], (-.30, .10, -.16), (.30, .37, .44), .006, 3000, 1024, STILL),
        ("pillow", [Part(pillow, paint("a3977d", wear=.4, dirt=.6, blotch=.10), None, .95), Part(spread_hair(), paint("17131a", wear=.6, dirt=.65, blotch=.10), None, .75)],
         (-.23, .18, -.45), (.23, .33, -.13), .0030, 3200, 512, STILL)]),
    "dagger_rusty": ("weapons", [
        ("dagger_rusty", [Part(blade, paint("8d8f92", wear=1.0, dirt=.4, blotch=.25, extra=rusty(.75)), rough=.5, metal=.6), Part(hilt, paint("4c3020", wear=.8), rough=.8), Part(guard, METAL, rough=.55, metal=.6)],
         (-.09, -.12, -.05), (.09, .46, .05), .0025, 1400, 512, STILL)]),
    "sword_old": ("weapons", [
        ("sword_old", [Part(old_sword, paint("8d8f92", wear=1.0, dirt=.4, blotch=.25, extra=rusty(.8)), rough=.5, metal=.5), Part(old_grip, paint("3c281c", wear=.8), rough=.8), Part(old_guard, METAL, rough=.55, metal=.5)],
         (-.15, -.15, -.05), (.15, 1.05, .05), .0045, 1500, 512, STILL)]),
    "shield_old": ("weapons", [
        ("shield_old", [Part(shield_wood, paint("4d5a6a", wear=.7, dirt=.75, blotch=.25, extra=grain(1))), Part(shield_iron, METAL, rough=.55, metal=.5)],
         (-.44, -.44, -.03), (.44, .44, .27), .008, 2500, 512, STILL)]),
    "smith_hammer": ("weapons", [
        ("smith_hammer", [Part(hammer_head, METAL, rough=.5, metal=.6), Part(lambda p: shaft(p, -.10, .33), WOOD), Part(leather_wrap, paint("4c3020", wear=.8), rough=.8)],
         (-.10, -.12, -.06), (.10, .38, .06), .0032, 900, 512, STILL)]),
    "mug": ("weapons", [
        ("mug", [Part(mug_wood, WOOD), Part(mug_iron, METAL, rough=.5, metal=.6), Part(foam, paint("b8a888", wear=.3))], (-.04, -.09, -.07), (.14, .10, .07), .0028, 1000, 512, STILL)]),
    "staff": ("weapons", [
        ("staff", [Part(staff_wood, WOOD), Part(staff_stone, violet, glow=True)], (-.09, -.80, -.09), (.09, .85, .09), .005, 1400, 512, STILL)]),
    "bow": ("weapons", [
        ("bow", [Part(bow_wood, WOOD), Part(leather_wrap, paint("4c3020", wear=.8), rough=.8), Part(bow_string, paint("b0a484"))], (-.03, -.66, -.25), (.03, .66, .06), .003, 1000, 512, STILL)]),
    "axe_war": ("weapons", [
        ("axe_war", [Part(axe_head, METAL, rough=.45, metal=.6), Part(lambda p: shaft(p, -.24, .66, .018), WOOD), Part(leather_wrap, paint("4c3020", wear=.8), rough=.8)],
         (-.20, -.26, -.05), (.20, .82, .05), .0045, 1400, 512, STILL)]),
    "cleaver": ("weapons", [
        ("cleaver", [Part(cleaver_blade, paint("7d7a78", wear=1.1, dirt=.5, blotch=.25, extra=rusty(.85)), rough=.5, metal=.5), Part(lambda p: shaft(p, -.12, .14, .018), WOOD), Part(leather_wrap, paint("4c3020", wear=.8), rough=.8)],
         (-.08, -.14, -.05), (.16, .63, .05), .0032, 1400, 512, STILL)]),
    "spear": ("weapons", [
        ("spear", [Part(spear_head, paint("6c7076", wear=1.1, dirt=.5, blotch=.25), rough=.6), Part(lashing, paint("8a6a44", wear=.7, dirt=.8)), Part(lambda p: shaft(p, -.62, .90, .0155), WOOD), Part(leather_wrap, paint("4c3020", wear=.8), rough=.8)],
         (-.08, -.65, -.05), (.08, 1.20, .05), .0045, 1400, 512, STILL)]),
    "club": ("weapons", [
        ("club", [Part(club_wood, WOOD), Part(club_iron, METAL, rough=.55, metal=.5), Part(leather_wrap, paint("4c3020", wear=.8), rough=.8)],
         (-.18, -.28, -.18), (.18, 1.0, .18), .006, 1600, 512, STILL)]),
    "helm_leather": ("weapons", [
        ("helm_leather", [Part(cap, paint("6e4526", wear=.7, dirt=.7, blotch=.25), rough=.7), Part(cap_band, paint("3f2a1c", wear=.8), rough=.7)],
         (-.17, .05, -.20), (.17, .43, .18), .0036, 2200, 512, STILL)]),
    "helm_knight": ("weapons", [
        ("helm_knight", [Part(helm, paint("979a9e", wear=1.0, dirt=.6, blotch=.12), rough=.4, metal=.55), Part(helm_trim, paint("b08f45", wear=.9, dirt=.7), rough=.4, metal=.6)],
         (-.17, .03, -.22), (.17, .43, .18), .0036, 2600, 512, STILL)]),
    "torch": ("props", [
        ("torch", [Part(torch_iron, METAL, rough=.6, metal=.5), Part(torch_shaft, WOOD), Part(torch_coal, ember, glow=True)],
         (-.16, -.16, -.02), (.16, .62, .46), .006, 2200, 512, STILL)]),
    "timber_frame": ("props", [
        ("timber_frame", [Part(beams, WOOD_X), Part(nails, METAL, rough=.6, metal=.5)], (-2.05, -.12, -.3), (2.05, 2.5, .3), .02, 3000, 1024, STILL)]),
    "chest": ("props", [
        ("chest_base", [Part(base_wood, CHEST_WOOD), Part(base_iron, CHEST_IRON, rough=.5, metal=.6), Part(coins, GOLD, rough=.35, metal=.7)],
         (-.7, -.03, -.5), (.7, .7, .5), .0095, 4500, 1024, STILL),
        ("chest_lid", [Part(lid_wood, CHEST_WOOD), Part(lid_iron, CHEST_IRON, rough=.5, metal=.6), Part(lock, GOLD, rough=.35, metal=.7)],
         (-.7, .45, -.5), (.7, 1.05, .52), .0095, 3500, 512, HINGE)]),
    "stairs_up": ("props", [("stairs_up", [Part(flight, STAIR)], (-1.4, -.06, -.7), (1.4, 2.25, .7), .018, 3500, 1024, STILL)]),
    "stairs_down": ("props", [
        ("flight", [Part(sunk_flight, STAIR)], (-1.4, -1.35, -.7), (1.4, .1, .7), .016, 3000, 1024, STILL),
        ("shaft", [Part(shaft_wall, STAIR)], (-1.6, -1.5, -.85), (1.6, .22, .85), .016, 4000, 1024, STILL)]),
    "mushrooms": ("props", [("mushrooms", [Part(stalks, paint("a59a80", wear=.4, dirt=.7)), Part(caps, foxfire, glow=True)], (-.35, -.04, -.2), (.35, .5, .35), .0055, 2200, 512, STILL)]),
    "bones": ("props", [("bones", [Part(bones, BONE, rough=.8)], (-.5, -.03, -.4), (.5, .32, .4), .0065, 3500, 512, STILL)]),
}

if __name__ == "__main__":
    for name in sys.argv[1:] or MODELS:
        folder, pieces = MODELS[name]
        out = OUT % (folder, name)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        mesh.save_static(out, pieces, BED if name == "bedding" else 1.0)
