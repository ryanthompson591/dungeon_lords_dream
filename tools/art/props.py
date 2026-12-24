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


WOOD = paint("6d4a2c", wear=.6, dirt=.75, blotch=.2, extra=grain(1))
WOOD_X = paint("6d4a2c", wear=.6, dirt=.75, blotch=.2, extra=grain(0))
METAL = paint("5d5a58", extra=rusty(.6), **IRON)

CHEST_WOOD = paint("74441f", wear=.6, dirt=.75, blotch=.2, extra=grain(0))
CHEST_IRON = paint("625c56", extra=rusty(.35), **IRON)
GOLD = paint("d39a2a", wear=.8, dirt=.7)
BONE = paint("c4b48f", wear=.35, dirt=.8, blotch=.2, extra=lambda p, n, c: tint(c, "5c4a33", .5 * smoothstep(.1, .0, p[:, 1]) + .3 * noise(p, 12, 6)))
STILL = (0, 0, 0)

MODELS = {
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
    "bones": ("props", [("bones", [Part(bones, BONE, rough=.8)], (-.5, -.03, -.4), (.5, .32, .4), .0065, 3500, 512, STILL)]),
}

if __name__ == "__main__":
    for name in sys.argv[1:] or MODELS:
        folder, pieces = MODELS[name]
        out = OUT % (folder, name)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        mesh.save_static(out, pieces)
