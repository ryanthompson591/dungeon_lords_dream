"""Sculpts the people who come to the village: townsfolk and adventurers.

They share the Dreamer's rig, so every animation, hand slot and weapon that fits him fits them.
Each is a single light mesh, as a crowd of them walks the town.
Run: python villagers.py [quick] [names... | assemble]
"""
import os
import sys

import hero
from hero import *

MOVES = {"Idle", "Unarmed_Idle", "Walking_A", "Walking_B", "Walking_C", "Running_A", "Interact", "Use_Item", "PickUp", "Cheer", "Sit_Chair_Down", "Sit_Chair_Idle",
         "Sit_Chair_StandUp", "Sit_Floor_Down", "Sit_Floor_Idle", "Sit_Floor_StandUp", "1H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Diagonal", "2H_Melee_Idle",
         "2H_Melee_Attack_Chop", "Spellcast_Shoot", "Spellcasting", "Hit_A", "Block", "Death_A", "Death_A_Pose", "Lie_Idle", "Lie_StandUp"}
FACES, TEXTURE = 8000, 1024


# Bodies: clothes are shaped for the hero, then stretched to fit

def fit(shape, wide=1.0, deep=None, arm=1.0):
    """The same clothes on a wider or slighter body. The joints stay where the rig has them."""
    deep = deep or wide

    def f(p):
        x = np.abs(p[:, 0])
        out = smoothstep(.13, .27, x) * smoothstep(1.08, 1.16, p[:, 1])
        body = smoothstep(.50, .80, p[:, 1]) * (1 - out)
        q = p.copy()
        q[:, 0] = p[:, 0] / mix(1, wide, body)
        q[:, 1] = mix(p[:, 1], ARM_Y + (p[:, 1] - ARM_Y) / arm, out)
        q[:, 2] = p[:, 2] / (mix(1, deep, body) * mix(1, arm, out))
        return shape(q) * min(1, wide, deep, arm)
    return f


def belly(shape, size, at=1.04):
    return lambda p: join(.08, shape(p), ellipsoid(p, (0, at, .035 + size * .25), (.135 + size * .4, .15, .085 + size)))


def bust(shape, size=1.0):
    return lambda p: join(.04, shape(p), ellipsoid(mirror(p), (.062, 1.205, .070), (.062 * size, .058 * size, .056 * size)))


def gown(p):
    """Weights for a long skirt: it swings with the legs but holds together."""
    drop = smoothstep(.98, .74, p[:, 1]) * .92
    left = smoothstep(-.13, .13, p[:, 0])
    low = smoothstep(.62, .30, p[:, 1]) * .55
    out = scale(torso(p), 1 - drop)
    for side, k in (("l", left), ("r", 1 - left)):
        out = add(out, {"upperleg." + side: drop * k * (1 - low), "lowerleg." + side: drop * k * low})
    return out


def torso_and_arms(p):
    """For trimmings that are partly on the body and partly on the sleeves."""
    on = (np.abs(p[:, 0]) > .4).astype(F)
    return add(scale(torso(p), 1 - on), scale(arms(p), on))


def robe_bones(p):
    on = smoothstep(.13, .22, np.abs(p[:, 0])) * (p[:, 1] > 1.12)
    return add(scale(gown(p), 1 - on), scale(arms(p), on))


def sloped(shape, r=.044):
    """Cloth that follows the muscles from neck to shoulder."""
    return lambda p: join(.05, shape(p), cone(mirror(p), (.062, 1.418, -.022), (.160, 1.352, -.010), r, r * .95))


# Hair, beards and hats

def crop(seed, length_=-.02, width=.019, lift=.0, fringe=.055, swing=16):
    """Short hair, or longer the lower length_ is."""
    rng = np.random.default_rng(seed)
    out = []
    for angle in np.arange(68, 296, 19):
        out.append(fall(angle + rng.uniform(-5, 5), length_ + rng.uniform(-.018, .012), width * rng.uniform(.9, 1.15), lift, rng.uniform(-swing, swing), rng.uniform(.0, .014)))
    for angle in np.arange(-60, 61, 15):
        out.append(fall(angle, fringe - .0009 * abs(angle) + rng.uniform(-.006, .006), width * .75, lift + .004, rng.uniform(-24, 24), .006))
    return out


def drawn_back(p):
    """Smooth hair, parted in the middle and drawn to the back of the head."""
    q = p - FACE
    d = join(.03, ellipsoid(q, (0, .046, -.028), (.099, .108, .116)), ellipsoid(q, (0, -.01, -.062), (.084, .078, .062)))
    d = cut(.012, d, ellipsoid(q, (0, -.034, .105), (.088, .108, .110)))
    x = np.abs(q[:, 0])
    d = d + .002 * smoothstep(.006, .0, x) * (q[:, 2] > -.06) * (q[:, 1] > .115)
    return d + .0022 * np.sin((q[:, 1] + .55 * q[:, 2] + .3 * x) * 330 + 3 * noise(q, 18, 5)) + .0014 * noise(q, 90, 6)


def bun(p):
    q = p - FACE
    b = ellipsoid(q, (0, .070, -.150), (.050, .046, .042))
    a = np.arctan2(q[:, 0], q[:, 1] - .07)
    d = np.minimum(drawn_back(p), b + .003 * np.sin(a * 3 + np.hypot(q[:, 0], q[:, 1] - .07) * 210))
    # A few strands have come loose by the ears.
    return np.minimum(d, path(mirror(q), [(.080, .035, .050), (.092, -.02, .048), (.086, -.075, .046)], [.007, .0055, .0015]))


def braid(p):
    """Drawn back, then a plait over the left shoulder."""
    q = p - FACE
    line = [(.03, -.05, -.10), (.085, -.12, -.075), (.115, -.20, .015), (.105, -.29, .098), (.092, -.40, .128), (.088, -.46, .128)]
    d = path(q, line, [.024, .026, .025, .023, .018, .006])
    t = q[:, 1] * 105
    d = d + .0055 * np.abs(np.sin(t + np.sign(np.sin(t * .5)) * q[:, 0] * 30)) - .003
    return np.minimum(drawn_back(p), d)


def two_braids(p):
    """A plait down each side of the chest."""
    m = mirror(p - FACE)
    line = [(.070, -.03, -.05), (.105, -.12, -.020), (.112, -.21, .060), (.105, -.30, .112), (.100, -.38, .124), (.098, -.43, .122)]
    t = m[:, 1] * 105
    d = path(m, line, [.022, .025, .024, .022, .018, .006]) + .0055 * np.abs(np.sin(t + np.sign(np.sin(t * .5)) * m[:, 0] * 30)) - .003
    return np.minimum(drawn_back(p), d)


def braid_bones(p):
    return chain(-p[:, 1], [("head", 0, 0), ("chest", -(FACE[1] - .17), .06)])


def beard(long=.08, wide=1.0, seed=3, wave=.010):
    rng = np.random.default_rng(seed)
    locks = []
    for row, (count, reach) in enumerate(((9, 1.0), (7, .72), (5, .5))):
        for a in np.linspace(-1, 1, count):
            t = a * 1.25
            start = np.array([np.sin(t) * .068, -.058 - .022 * (1 - abs(a)), .012 + np.cos(t) * (.050 + .010 * row)])
            end = np.array([np.sin(t) * .050 * wide + rng.uniform(-.008, .008), -.105 - long * reach * (1 - .55 * abs(a)) + rng.uniform(-.008, .008), .030 + np.cos(t) * (.040 + .012 * row)])
            mid = (start + end) / 2 + np.array([rng.uniform(-wave, wave), 0, .012])
            locks.append(([start, mid, end], [.020, .019, .003]))

    def f(p):
        q = p - FACE
        m = mirror(q)
        d = ellipsoid(q, (0, -.092, .034), (.070 * (.6 + .4 * wide), .050, .058))
        d = join(.02, d, cone(m, (.080, -.005, .012), (.066, -.075, .030), .009, .018))
        for points, radii in locks:
            d = join(.006, d, path(q, points, radii))
        d = cut(.006, d, ellipsoid(q, (0, -.080, .112), (.023, .009, .032)))
        d = np.minimum(d, moustache_shape(m, .8))
        return d + .0022 * noise(q * vec(1, .15, 1), 150, 5) + .0014 * noise(q * vec(1, .2, 1), 280, 6)
    return f


def moustache_shape(m, size=1.0):
    return path(m, [(.004, -.060, .104), (.024, -.066, .096), (.046, -.084 - .012 * size, .078), (.052, -.092 - .02 * size, .072)], [.0085 * size, .0105 * size, .0075 * size, .002])


def moustache(p):
    q = p - FACE
    return moustache_shape(mirror(q), 1.15) + .0016 * noise(q * vec(.3, 1, 1), 260, 6)


def flat_cap(p):
    q = rotate(p, FACE + vec(0, .075, -.02), x=6)
    d = ellipsoid(q, (0, .028, -.012), (.122, .052, .132))
    d = np.maximum(join(.02, d, ellipsoid(q, (0, -.002, -.004), (.103, .032, .116))), -.022 - q[:, 1])
    a = np.arctan2(q[:, 0], q[:, 2])
    d = d + .0025 * smoothstep(.12, .0, np.abs(np.sin(a * 4))) * (q[:, 1] > .02)
    peak = np.maximum(np.abs(ellipsoid(q, (0, -.045, .070), (.088, .052, .085))) - .0055, -.012 - q[:, 1])
    return np.min([join(.008, d, np.maximum(peak, .08 - q[:, 2])), ellipsoid(q, (0, .082, -.012), (.011, .008, .011))], 0)


def straw_hat(p):
    q = rotate(p, FACE + vec(0, .078, -.018), x=-4)
    r = np.hypot(q[:, 0], q[:, 2])
    crown = join(.02, ellipsoid(q, (0, .012, 0), (.108, .088, .120)), cylinder(q - vec(0, .015, 0), .100, .025, .01))
    brim = np.abs(q[:, 1] + .004 + .55 * np.maximum(0, r - .13) ** 1.4 - .010 * noise(q, 7, 8)) * .85 - .0065
    a = np.arctan2(q[:, 0], q[:, 2])
    brim = np.maximum(brim, r - .215 - .005 * np.sin(a * 5) - .004 * noise(q, 40, 9))
    return join(.012, np.maximum(crown, -.012 - q[:, 1]), brim) + .0014 * np.sin(r * 620) + .001 * np.sin(q[:, 1] * 620) * (r < .13)


def hat_band(p):
    q = rotate(p, FACE + vec(0, .078, -.018), x=-4)
    return np.maximum(np.abs(np.hypot(q[:, 0] / .108, q[:, 2] / .120) - 1) * .1 - .006, np.abs(q[:, 1] - .022) - .012)


def straw(p, n, c):
    q = p - FACE - vec(0, .078, -.018)
    a = np.arctan2(q[:, 0], q[:, 2])
    return c * (1 + .13 * np.sin(a * 90) * np.sin(np.hypot(q[:, 0], q[:, 2]) * 620))[:, None]


def pointed_hat(p):
    """A wizard's hat, its tip bent over and its brim gone soft."""
    q = rotate(p, FACE + vec(0, .078, -.018), x=-7)
    r = np.hypot(q[:, 0], q[:, 2])
    d = path(q, [(0, .02, 0), (0, .12, -.008), (.010, .22, -.032), (.040, .305, -.075), (.075, .335, -.115)], [.108, .078, .046, .024, .010])
    d = d + .007 * np.sin(q[:, 1] * 62 + 3 * noise(q, 8, 5)) * smoothstep(.04, .10, q[:, 1])
    a = np.arctan2(q[:, 0], q[:, 2])
    brim = np.abs(q[:, 1] + .006 - .030 * np.sin(a * 2 + .6) * smoothstep(.12, .24, r) + .010 * noise(q, 6, 7)) * .85 - .0075
    brim = np.maximum(brim, r - .225 - .012 * noise(q, 9, 9))
    return join(.02, np.maximum(d, -.012 - q[:, 1]), brim)


def pointed_band(p):
    q = rotate(p, FACE + vec(0, .078, -.018), x=-7)
    r = np.hypot(q[:, 0], q[:, 2])
    d = np.maximum(np.abs(r - .116 + .20 * np.maximum(0, q[:, 1])) - .008, np.abs(q[:, 1] - .026) - .015)
    return np.minimum(d, np.abs(box(q - vec(0, .026, .118), (.020, .021, .008), .003)) - .004)


def headscarf(p):
    q = p - FACE
    d = join(.03, ellipsoid(q, (0, .046, -.030), (.104, .112, .120)), ellipsoid(q, (0, -.045, -.050), (.094, .090, .075)))
    d = cut(.014, d, ellipsoid(q, (0, -.022, .115), (.087, .100, .118)))
    d = d + .0035 * np.sin((q[:, 1] * .6 + q[:, 2]) * 120 + 5 * noise(q, 8, 5)) * smoothstep(.02, -.06, q[:, 2])
    knot = join(.01, ellipsoid(q, (0, -.105, -.125), (.022, .020, .018)), cone(mirror(q), (.005, -.11, -.13), (.035, -.17, -.145), .012, .017))
    return join(.012, d, knot)


def veil(p):
    """A nun's veil, falling to the shoulders."""
    q = p - FACE
    d = join(.05, ellipsoid(q, (0, .046, -.030), (.108, .114, .124)), cone(q, (0, -.02, -.060), (0, -.235, -.085), .100, .135))
    d = d + .006 * np.sin(np.arctan2(q[:, 0], q[:, 2] + .05) * 13 + 2 * noise(q, 6, 5)) * smoothstep(.0, -.12, q[:, 1])
    d = np.maximum(np.abs(d) - .008, -.245 + .010 * noise(q, 14, 6) - q[:, 1])
    return cut(.012, d, join(.05, ellipsoid(q, (0, -.022, .120), (.096, .116, .125)), cone(q, (0, -.10, .10), (0, -.30, .10), .080, .125)))


def wimple(p):
    """White linen round the face and throat."""
    q = p - FACE
    d = join(.03, ellipsoid(q, (0, .040, -.020), (.100, .108, .115)), cone(q, (0, -.08, -.010), (0, -.215, -.015), .078, .098))
    return cut(.008, d, ellipsoid(q, (0, -.028, .100), (.076, .100, .092))) + .002 * np.sin(q[:, 1] * 150 + 4 * noise(q, 9, 5)) * smoothstep(-.09, -.13, q[:, 1])


def long_coat(p):
    """Open down the front, to the shins."""
    x, y = np.abs(p[:, 0]), p[:, 1]
    upper = np.maximum(np.abs(sloped(lambda p: torso_form(p, .030), .056)(p)) - .010, .93 - y)
    r = (np.hypot(p[:, 0], p[:, 2] / .80) - (.184 + .155 * np.clip(.97 - y, 0, 1) + .011 * folds(p, 7, 171) * smoothstep(.95, .6, y))) * .85
    d = join(.015, upper, np.maximum(np.maximum(np.abs(r) - .010, y - .97), (.30 + ragged(p, 172, .012, 5) - y) * .8))
    gap = np.maximum(x - .030 - .10 * np.maximum(0, y - 1.15) - .16 * np.maximum(0, .95 - y), .0 - p[:, 2])
    d = cut(.008, d, gap)
    collar = np.maximum(np.abs(np.hypot(p[:, 0] / 1.05, p[:, 2] + .012) - .098 - .25 * np.maximum(0, y - 1.42)) - .008, np.abs(y - 1.455) - .042)
    return np.minimum(d, np.maximum(collar, p[:, 2] - .052))


def wide_hat(p):
    q = rotate(p, FACE + vec(0, .078, -.018), x=-3)
    r = np.hypot(q[:, 0], q[:, 2])
    crown_ = np.maximum(ellipsoid(q, (0, .010, 0), (.110, .120, .122)), q[:, 1] - .088 + .35 * np.maximum(0, .03 - np.abs(q[:, 0])))
    brim = np.abs(q[:, 1] + .006 - 1.1 * np.maximum(0, np.abs(q[:, 0]) - .11) ** 1.5 + .06 * np.maximum(0, q[:, 2] - .10)) * .85 - .0065
    return join(.014, np.maximum(crown_, -.012 - q[:, 1]), np.maximum(brim, r - .205 - .005 * noise(q, 9, 9))) + .0015 * noise(q, 30, 4)


def knitted(p, n, c):
    """Badly knitted: rows that wander, and dropped stitches."""
    q = p - FACE
    a = np.arctan2(q[:, 0], q[:, 2]) * .1
    row = q[:, 1] / .011 + .8 * noise(p, 16, 5)
    c = c * (1 + .22 * np.sin(row * np.pi * 2) * np.cos(a / .010 * np.pi))[:, None]
    return tint(c, "c9b070", (np.mod(np.round(row / 2), 3) == 0) * .7)


def hood_up(p):
    q = p - FACE
    a = np.arctan2(q[:, 0], q[:, 1] - .02)
    d = join(.05, ellipsoid(q, (0, .038, -.022), (.120, .135, .142)), ellipsoid(q, (0, -.09, -.045), (.105, .10, .095)))
    d = join(.03, d, cone(q, (0, .115, -.09), (0, .085, -.185), .055, .020))                          # peak behind
    d = d + .0045 * np.sin(q[:, 2] * 70 + 4 * noise(q, 7, 5)) * smoothstep(.09, .02, q[:, 2])
    hole = join(.03, ellipsoid(q, (0, .005, .13), (.082, .108, .145)), ellipsoid(q, (0, -.02, .02), (.100, .118, .115)))
    d = cut(.012, d, hole)
    rim = np.abs(length((q - vec(0, .005, .098)) / vec(.092, .118, 1) * vec(1, 1, .0)) - 1) * .095
    return np.minimum(d, np.maximum(np.maximum(rim - .009, np.abs(q[:, 2] - .092 + .10 * np.abs(q[:, 1])) - .012), -.10 - q[:, 1]))


def scarf(p):
    """Wound over the mouth and chin."""
    q = p - FACE
    d = join(.02, ellipsoid(q, (0, -.092, .024), (.086, .044, .098)), ellipsoid(q, (0, -.155, .0), (.096, .042, .095)))
    d = cut(.006, d, ellipsoid(q, (0, .02, .06), (.10, .072, .10)))
    return d + .005 * np.sin((q[:, 1] + .35 * q[:, 0]) * 135 + 2 * noise(q, 9, 5))


def neckerchief(p):
    """The same, worn round the neck."""
    return fit(scarf, 1.0)(p + vec(0, .068, -.004))


def circlet(p):
    q = rotate(p, FACE + vec(0, .058, -.02), x=-5)
    r = np.hypot(q[:, 0] / .098, q[:, 2] / .118)
    return np.maximum(np.abs(r - 1) * .1 - .005, np.abs(q[:, 1]) - .010)


# Clothes

def shirt(p):
    """A plain shirt or bodice for under other things, open at the throat."""
    d = sloped(lambda p: np.maximum(torso_form(p, .004), .93 - p[:, 1]), .040)(p)
    d = cut(.012, d, cone(p, (0, 1.47, .03), (0, 1.375, .08), .080, .048))
    return d + .003 * noise(p, 16, 54) + .003 * np.sin(p[:, 0] * 80 + 5 * noise(p, 7, 55)) * smoothstep(1.12, 1.0, p[:, 1])


def low_neck(shape, drop=1.30):
    """Opens a bodice to a wide round neckline."""
    return lambda p: cut(.010, shape(p), ellipsoid(p, (0, 1.41, .05), (.115, 1.41 - drop, .16)))


def rolled(end=.43):
    """Sleeves rolled to the elbow."""
    def f(p):
        x = np.abs(p[:, 0])
        d = arm_form(p, end, .080, .066, .06) + .004 * np.sin(x * 70 + 4 * noise(p, 8, 61)) + .003 * noise(p, 14, 63)
        roll = np.maximum(np.abs(np.hypot(p[:, 1] - ARM_Y, p[:, 2]) - .062) - .011, np.abs(x - end + .005) - .026)
        return np.minimum(d, roll + .003 * np.sin(x * 260))
    return f


def bare_arms(p):
    q = mirror(p)
    d = join(.03, cone(q, (.16, ARM_Y - .006, 0), (.30, ARM_Y, .004), .060, .055), cone(q, (.30, ARM_Y, .004), (ELBOW, ARM_Y, 0), .055, .042))
    d = join(.03, d, ellipsoid(q, (.545, ARM_Y, .0), (.095, .046, .046)))
    return join(.03, d, hands(p))


def vest(p):
    x, y = np.abs(p[:, 0]), p[:, 1]
    d = np.maximum(np.abs(torso_form(p, .024)) - .010, np.maximum(.90 + .02 * noise(p, 6, 1) - y, y - 1.385))
    d = cut(.010, d, cone(mirror(p), (.165, 1.32, 0), (.40, 1.33, 0), .082, .10))
    open_ = np.maximum(x - .032 - .18 * np.maximum(0, y - 1.12), -p[:, 2])
    return cut(.008, d, open_) + .002 * noise(p, 30, 5)


def bodice(p):
    y = p[:, 1]
    d = np.maximum(np.abs(torso_form(p, .014)) - .009, np.maximum(.965 - .03 * smoothstep(.05, .0, np.abs(p[:, 0])) * (p[:, 2] > 0) - y, y - 1.275 + .25 * np.maximum(0, .06 - np.abs(p[:, 0]))))
    return cut(.008, d, cone(mirror(p), (.175, 1.33, 0), (.40, 1.33, 0), .075, .09))


def laced(p, n, c):
    """Lacing down the front, pale on the cloth."""
    x, y = np.abs(p[:, 0]), p[:, 1]
    cross = np.abs(x - .9 * np.abs(np.mod(y, .040) - .020))
    c = tint(c, "d9c9a4", (cross < .0042) * (x < .022) * (p[:, 2] > 0) * (y > .98) * (y < 1.24))
    return grained(p, n, c)


def long_skirt(p, hem=.075, flare=.20, pleats=11):
    y = p[:, 1]
    r = np.hypot(p[:, 0], p[:, 2] / .84) - (.140 + flare * np.clip(.97 - y, 0, 1) ** .85 + .013 * folds(p, pleats, 131) * smoothstep(.95, .55, y))
    d = np.maximum(np.abs(r) * .85 - .011, np.maximum(y - .985, (hem + ragged(p, 132, .006, 5) - y) * .8))
    return join(.012, d, np.maximum(r * .85, np.abs(y - .92) - .06))


def mended(paint_, *patches):
    """Sews patches on, like the hero's: (at, half, turn, color)."""
    def f(p, n, c):
        c = paint_(p, n, c)
        for at, half, turn, color in patches:
            c = patch(p, c, at, half, turn, color)
        return c
    return f


def hem_band(color, at=.115, half=.012):
    return lambda p, n, c: weave(p, tint(c, color, smoothstep(half + .001, half - .001, np.abs(p[:, 1] - at)) + smoothstep(.0035, .002, np.abs(p[:, 1] - at - half * 2))), .045)


def apron(hem=.30, half=.125, bib=1.26, out=.026, flare=.20, straps=True):
    """An apron over whatever is under it: bib, skirt and strings."""
    def f(p):
        x, y = np.abs(p[:, 0]), p[:, 1]
        upper = np.maximum(np.maximum(np.abs(torso_form(p, out + .012)) - .008, np.maximum(.95 - y, y - bib)), x - half * .74 - .10 * np.maximum(0, 1.05 - y))
        r = (np.hypot(p[:, 0], p[:, 2] / .84) - (.156 + out + flare * np.clip(.97 - y, 0, 1) ** .85 + .008 * folds(p, 11, 131) * smoothstep(.95, .55, y))) * .85
        lower = np.maximum(np.maximum(np.abs(r) - .008, y - .97), np.maximum((hem - y) * .8, x - half - .08 * np.clip(.95 - y, 0, .5)))
        d = np.maximum(join(.012, upper, lower), .02 - p[:, 2])
        strings = np.maximum(np.abs(np.hypot(p[:, 0], p[:, 2] / .80) - .158 - out * .5) - .007, np.abs(y - .962) - .013)
        neck = np.maximum(np.maximum(np.abs(torso_form(p, out + .010)) - .006, np.abs(x - .070 - .10 * np.maximum(0, y - bib)) - .011), np.maximum(bib - .02 - y, y - 1.42))
        return np.min([d, strings, neck] if straps else [d, strings], 0)
    return f


def scorched(p, n, c):
    c = tint(c, "1d1410", smoothstep(.15, .7, noise(p, 11, 9)) * .55 + smoothstep(.70, .35, p[:, 1]) * .35)
    return grained(p, n, c)


def stained(p, n, c):
    c = tint(c, "8a6a44", smoothstep(.25, .75, noise(p, 9, 12)) * .45)
    return weave(p, c, .05)


def shawl(p):
    x, y = np.abs(p[:, 0]), p[:, 1]
    d = ellipsoid(p, (0, 1.225, -.010), (.335, .215, .160)) + .007 * folds(p, 9, 141)
    hem = mix(1.12 + .30 * x, 1.03 + .55 * x, smoothstep(-.04, .05, p[:, 2])) + .006 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 60)
    d = np.maximum(np.abs(d) - .010, (hem - y) * .8)
    d = np.maximum(cut(.012, d, ellipsoid(p, (0, 1.46, .02), (.098, .10, .10))), x - .325)
    return cut(.01, d, cone(p, (0, 1.48, .12), (0, 1.20, .19), .075, .006))


def checked(color, size=.055):
    def f(p, n, c):
        a = np.arctan2(p[:, 0], p[:, 2]) * .22
        on = (np.mod((a + p[:, 1]) / size, 1) < .22).astype(F) + (np.mod((a - p[:, 1]) / size, 1) < .22)
        return weave(p, tint(c, color, on * .55), .05)
    return f


def robe(p, hem=.055):
    d = join(.05, sloped(lambda p: torso_form(p, .016))(p), long_skirt(p, hem, .165, 8))
    d = cut(.010, d, cone(p, (0, 1.47, .02), (0, 1.36, .08), .080, .030))
    return d + .003 * noise(p, 13, 54)


def wide_sleeves(p):
    q = mirror(p)
    x = q[:, 0]
    d = join(.04, cone(q, (.12, ARM_Y - .015, 0), (ELBOW, ARM_Y - .006, 0), .084, .066), cone(q, (ELBOW, ARM_Y - .008, 0), (.79, ARM_Y - .050, 0), .066, .108))
    d = d + .005 * np.sin(x * 58 + 4 * noise(p, 8, 61))
    d = np.maximum(d, -np.maximum(cone(q, (.60, ARM_Y - .025, 0), (.86, ARM_Y - .062, 0), .054, .108), .62 - x))
    return np.maximum(d, x - .775 - .008 * noise(p, 14, 62))


def stole(p):
    """Two bands of cloth hanging from the neck down the front."""
    x, y = np.abs(p[:, 0]), p[:, 1]
    upper = np.maximum(np.abs(torso_form(p, .044)) - .008, .95 - y)
    r = (np.hypot(p[:, 0], p[:, 2] / .84) - (.194 + .170 * np.clip(.97 - y, 0, 1) ** .85)) * .85
    d = join(.015, upper, np.maximum(np.abs(r) - .008, y - .96))
    d = np.maximum(d, np.abs(x - .066 - .02 * smoothstep(1.3, 1.42, y)) - .030)
    d = np.maximum(d, np.maximum((.38 - y) * .8, np.where(p[:, 2] > 0, y - 1.42, 1.30 - y)))
    return d


def sun_marks(p, n, c):
    x, y = np.abs(p[:, 0]) - .066, p[:, 1]
    c = tint(c, "d8b45a", smoothstep(.0035, .002, np.abs(np.abs(x) - .024)) + smoothstep(.004, .002, np.abs(y - .41)))
    for at in (.52, 1.12):
        r, a = np.hypot(x, y - at), np.arctan2(x, y - at)
        c = tint(c, "d8b45a", smoothstep(.001, -.001, np.minimum(r - .0085, np.maximum(np.abs(r - .0150) - .0032, np.abs(np.sin(a * 4)) - .55))) * (p[:, 2] > 0))
    return weave(p, c, .05)


def stars(p, n, c):
    """Little thread-of-gold stars scattered over a wizard's cloth."""
    near, second, ident = cells(p, 9, 31)
    c = tint(c, "cfae5c", smoothstep(.085, .060, near) * (ident > .35))
    return weave(p, c, .05)


def belt_bags(p):
    d = box(rotate(p, (.135, .880, .060), y=58), (.034, .040, .020), .012)
    d = np.minimum(d, box(rotate(p, (-.140, .885, .050), y=-62), (.030, .036, .018), .010))
    flap = box(rotate(p, (.140, .900, .063), y=58), (.037, .022, .022), .010)
    return np.minimum(d, flap)


def belt_tools(p):
    """A hammer through the belt and a rolled plan."""
    d = path(p, [(-.178, .98, .000), (-.196, .76, .012)], [.010, .011])
    head_ = box(rotate(p, (-.176, .995, .0), y=0), (.017, .018, .050), .005)
    return np.minimum(d, head_)


def plan_roll(p):
    return np.minimum(cone(p, (.165, 1.03, -.075), (.180, .78, -.105), .020, .020), torus(rotate(p, (.172, .90, -.090), z=4), .020, .004))


def fur(p):
    """A pelt over the shoulders."""
    x, y = np.abs(p[:, 0]), p[:, 1]
    d = ellipsoid(p, (0, 1.31, -.022), (.345, .130, .172))
    d = cut(.02, d, ellipsoid(p, (0, 1.47, .035), (.100, .125, .115)))
    d = np.maximum(d, -ellipsoid(p, (0, 1.20, .0), (.200, .165, .100)))
    tuft = noise(p * vec(1, .30, 1), 62, 151) + .6 * noise(p * vec(1, .3, 1), 125, 152)
    return d * .8 - .011 * tuft


def fur_paint(p, n, c):
    k = noise(p * vec(1, .22, 1), 95, 153)
    return tint(tint(c, "2a1c12", smoothstep(.0, -.6, k) * .7), "b89a6c", smoothstep(.2, .8, k) * .5)


def kilt(p):
    d = skirt_form(p, .60 + ragged(p, 161, .012, 7), 162, .20, 9)
    return d


def fur_boots(p):
    q = mirror(p)
    top = np.maximum(cone(q, (LEG_X, .43, -.004), (LEG_X, .30, -.008), .088, .078), np.abs(p[:, 1] - .375) - .060)
    top = top - .008 * noise(p * vec(1, .35, 1), 70, 163)
    return np.minimum(tall_boots(p) + .003, top * .8)


def baldric(p):
    """A strap from one shoulder to the other hip."""
    side = (p[:, 0] * .82 - (p[:, 1] - 1.16) * .57)
    return np.maximum(np.maximum(np.abs(torso_form(p, .040)) - .006, np.abs(side) - .019), np.maximum(.95 - p[:, 1], p[:, 1] - 1.40))


def quiver(p):
    q = rotate(p, (-.02, 1.16, -.185), z=24)
    d = np.maximum(np.hypot(q[:, 0], q[:, 2]) - .044 - .05 * np.maximum(0, q[:, 1]) * .3, np.abs(q[:, 1]) - .22)
    d = np.maximum(d, -np.maximum(np.hypot(q[:, 0], q[:, 2]) - .036, .15 - q[:, 1]))
    return np.minimum(d, np.maximum(np.hypot(q[:, 0], q[:, 2]) - .052, np.minimum(np.abs(q[:, 1] - .19), np.abs(q[:, 1] + .15)) - .012))


def arrows(p):
    q = rotate(p, (-.02, 1.16, -.185), z=24)
    d = np.full(len(p), 9, F)
    for x, z, top, turn in ((.012, .010, .335, 10), (-.016, .004, .350, 60), (.002, -.018, .325, 120)):
        d = np.minimum(d, cone(q, (x, .0, z), (x * 1.3, top, z * 1.3), .0042, .0042))
        f = rotate(q, (x * 1.3, top - .040, z * 1.3), y=turn)
        d = np.minimum(d, box(f, (.017, .032, .0035), .001))
    return d


def breeches(p):
    """Trousers that reach the belt, for when nothing hangs over them."""
    d = join(.05, ellipsoid(p, (0, .86, 0), (.152, .125, .112)), cone(mirror(p), (.080, .82, 0), (LEG_X, .54, .005), .094, .088))
    return join(.02, trousers(p), np.maximum(d, np.maximum(p[:, 1] - .955, .56 - p[:, 1])) + .003 * noise(p, 15, 82))


def small_boots(p):
    """Only the feet, for under a long skirt."""
    return np.maximum(tall_boots(p), p[:, 1] - .30)


# Paints

def cloth(color, extra=None, **k):
    k = {"wear": .4, "dirt": .6, "blotch": .08, **k}
    return paint(color, extra=extra or (lambda p, n, c: weave(p, c, .05)), **k)


def leather(color, extra=grained):
    return paint(color, wear=.8, dirt=.65, blotch=.15, extra=extra)


def hair_of(color, dark=.6, light=1.35):
    a, b = shade_of(color, dark, dark, dark), shade_of(color, light, light, light)

    def f(p, n, c):
        k = noise((p - FACE) * vec(1, .2, 1), 70, 14)
        return tint(tint(c, b, smoothstep(.1, .8, k) * .5), a, smoothstep(-.1, -.8, k) * .6)
    return paint(color, wear=.6, dirt=.65, blotch=.10, extra=f)


def person(tone, features, hair_color, *hairs, jaw=1.0, nose=1.0, lips=1.0, neck=1.0, arms_=None):
    """Head, hands and hair."""
    plain = paint(tone, wear=.18, dirt=.5, blotch=.04)
    return [
        Part(head(jaw, nose, lips, neck), paint(tone, wear=.18, dirt=.5, blotch=.04, extra=face(tone, **features)), neck_bones, .75),
        Part(arms_ or hands, plain, arms, .75),
    ] + [Part(h, hair_of(hair_color), braid_bones if h is braid else rigid("head"), .75) for h in hairs]


SLIM = dict(wide=.90, deep=.90, arm=.86)
BIG = dict(wide=1.16, deep=1.18, arm=1.22)


# Laura, the hero's wife, as she is in the cutscenes

def loose_hair():
    """Parted in the middle and fallen out of its bun, down past the shoulders."""
    rng = np.random.default_rng(61)
    locks = []
    for angle in np.arange(74, 290, 13):
        locks.append(fall(angle + rng.uniform(-4, 4), -.150 - .070 * (1 - abs(angle - 180) / 110) + rng.uniform(-.02, .02), rng.uniform(.019, .025), .002, rng.uniform(-14, 14), rng.uniform(.004, .018)))
    for angle in np.arange(80, 285, 22):
        locks.append(fall(angle + rng.uniform(-6, 6), rng.uniform(-.13, -.05), rng.uniform(.018, .023), .010, rng.uniform(-22, 22), rng.uniform(.006, .020)))
    for side in (-1, 1):  # The front hair sweeps from the parting over the temples
        for angle, tip, width, turn in ((6, -.020, .013, 72), (14, -.055, .016, 66), (26, -.095, .018, 58), (42, -.130, .019, 44), (60, -.150, .020, 26)):
            locks.append(fall(side * angle, tip + rng.uniform(-.012, .012), width, .007, side * turn, .008))
    shape = mane(locks)
    return lambda p: shape(p) + .0018 * np.sin((p[:, 0] + .5 * p[:, 2]) * 420 + 4 * noise(p, 12, 62))


def open_hands(p):
    """Hands at rest, the fingers a little curled."""
    q = mirror(p)
    d = join(.03, cone(q, (.52, ARM_Y, 0), (.66, ARM_Y, 0), .040, .036), cone(q, (.66, ARM_Y, 0), (WRIST + .01, ARM_Y, 0), .036, .025))
    d = join(.025, d, ellipsoid(q, (HAND + .030, ARM_Y - .006, 0), (.052, .021, .042)))
    for i, long in enumerate((.070, .082, .076, .058)):
        z = .030 - i * .020
        d = join(.005, d, path(q, [(.868, ARM_Y - .002, z * .95), (.905, ARM_Y - .006, z * 1.05), (.905 + long * .55, ARM_Y - .016, z * 1.05), (.905 + long, ARM_Y - .034, z)], [.0115, .0110, .0100, .0080]))
    return join(.010, d, path(q, [(.800, ARM_Y - .008, .026), (.845, ARM_Y - .018, .052), (.885, ARM_Y - .028, .058)], [.015, .013, .0095]))


def lace(shape):
    """A cream frill lying round the neckline of a bodice, and at the ends of its sleeves."""
    def f(p):
        a = np.arctan2(p[:, 0], p[:, 2] - .02)
        r = length((p - vec(0, 1.405, .030)) * vec(1, .62, .92))
        collar = np.maximum(np.maximum(np.abs(shape(p) - .006) - .006, r - .118 - .006 * np.abs(np.sin(a * 11))), 1.27 - p[:, 1])
        q = mirror(p)
        out = np.hypot(q[:, 1] - ARM_Y, q[:, 2])
        b = np.arctan2(q[:, 1] - ARM_Y, q[:, 2])
        cuff = np.maximum(np.abs(out - .038 - .10 * np.maximum(0, q[:, 0] - .655) - .003 * np.sin(b * 9)) - .005, np.abs(q[:, 0] - .672) - .022 - .004 * np.abs(np.sin(b * 6)))
        return np.minimum(collar, cuff) * .8
    return f


def lace_paint(p, n, c):
    a = np.arctan2(p[:, 0], p[:, 2] - .02) * .11
    k = np.where(np.abs(p[:, 0]) > .4, np.sin(np.arctan2(p[:, 1] - ARM_Y, p[:, 2]) * 24) * np.sin(p[:, 0] * 520), np.sin(a * 520) * np.sin(length(p - vec(0, 1.405, .03)) * 520))
    return tint(c, "5c4a44", smoothstep(.45, .8, k) * .55)


def grey_wool(p, n, c):
    c = weave(p, c, .10)
    a = np.arctan2(p[:, 0], p[:, 2] + .02)
    hem = 1.03 + .55 * np.abs(p[:, 0]) + .045  # Darker between the tassels along the edge
    c = tint(c, "35302f", smoothstep(.2, .7, np.sin(a * 90)) * smoothstep(.012, -.004, p[:, 1] - hem) * .7)
    return tint(c, "8f8c8a", smoothstep(.2, .8, noise(p, 60, 63)) * .25)


def thick(shape, by):
    return lambda p: shape(p) - by


PLUM = "4b2935"
PATCHES = (((-.17, .36, .20), (.036, .042), 8, "7d6238"), ((-.10, .20, .24), (.040, .034), -12, "474c54"), ((.16, .28, .22), (.032, .044), 10, "6a3626"), ((.06, .46, .20), (.030, .032), -5, "7d6238"))

# More layers for those who can take something off: the parts, faces and texture size.
EXTRAS = {"laura": {
    "Skirt": ([Part(long_skirt, cloth(PLUM, mended(hem_band("3c1a28", .10, .008), *PATCHES)), gown), Part(fit(rope_belt, .96), leather("4a3222"), gown), Part(small_boots, leather("5a4230"), legs, .7)], 2600, 512),
    "Shawl": ([Part(thick(fit(shawl, 1.10, 1.28), .006), cloth("76726f", grey_wool, dirt=.3), cape)], 2600, 512),
}}

# Name: size against the hero, stoop (degrees), parts, and the top of the model if it is taller than a head.
PEOPLE = {
    "smith": (1.03, {"spine": 3, "chest": 3, "head": -5}, [
        *person("9a6544", dict(brows="1c1310", stubble=.2, brow=1.35, iris="3c2414", mood=.9), "221712", mane(crop(5, .010, .015, -.004, .072)), beard(.075, 1.25), jaw=1.12, nose=1.2, neck=1.25, arms_=fit(bare_arms, arm=1.24)),
        Part(belly(fit(shirt, 1.16, 1.16, 1.2), .03), cloth("7d7466"), torso),
        Part(fit(rolled(.30), arm=1.24), cloth("7d7466"), arms),
        Part(belly(fit(apron(.36, .150, 1.27), 1.18, 1.18), .035), leather("5c3820", scorched), skirt, .65),
        Part(hose, cloth("41372f"), legs),
        Part(tall_boots, leather("3a281c"), legs, .6),
        Part(fit(bracer, arm=1.2), leather("3f2716"), arms, .6),
    ]),
    "tavern_keeper": (.965, {}, [
        *person("c08a66", dict(brows="6b3318", stubble=0, brow=.72, mood=.6, iris="4d6a3a", lips="a8483c"), "682e16", bun, jaw=.86, nose=.82, lips=1.35, neck=.84),
        Part(low_neck(bust(fit(shirt, .93, .95, .9)), 1.315), cloth("a89c80"), torso),
        Part(fit(rolled(.44), arm=.95), cloth("a89c80"), arms),
        Part(bust(fit(bodice, .93, .95)), paint("5e1f2a", wear=.5, dirt=.6, blotch=.08, extra=laced), torso, .8),
        Part(long_skirt, cloth("6b4a30", mended(hem_band("3d2a1c"), ((-.20, .36, .19), (.036, .042), 6, "4c5333"))), gown),
        Part(fit(apron(.30, .120, 1.02, .016, straps=False), .98), cloth("a1957a", stained), gown),
        Part(small_boots, leather("3a281c"), legs, .6),
    ]),
    "builder": (.985, {"spine": 2, "chest": 2, "head": -4}, [
        *person("c08a62", dict(brows="4a3018", stubble=.30, brow=1.2, mood=.5, iris="35505c"), "5a3c20", mane(crop(9, .0, .015, -.004, .070)), moustache, jaw=1.06, nose=1.25, neck=1.1, arms_=fit(bare_arms, arm=1.06)),
        Part(flat_cap, cloth("5a5548"), rigid("head")),
        Part(fit(shirt, 1.05), cloth("9a8a66"), torso),
        Part(fit(rolled(.45), arm=1.08), cloth("9a8a66"), arms),
        Part(fit(vest, 1.06), leather("6c4526"), torso, .7),
        Part(fit(wide_belt, 1.04), leather("3f2716"), skirt, .6),
        Part(buckle, steel("8d7a4a"), skirt, .5, .5),
        Part(belt_bags, leather("7a5430"), skirt, .65),
        Part(belt_tools, steel("77716a"), skirt, .55, .3),
        Part(plan_roll, cloth("d8cba4"), skirt),
        Part(breeches, cloth("434e50", lambda p, n, c: weave(p, patch(p, c, (.125, .53, .09), (.036, .040), -3, "7a6a50"), .04)), legs),
        Part(lambda p: np.maximum(tall_boots(p), p[:, 1] - .34), leather("4f3220"), legs, .6),
    ]),
    "farmer": (1.0, {"spine": 3, "chest": 4, "head": -7}, [
        *person("a8704a", dict(brows="6a4a26", stubble=.35, brow=1.0, age=.35), "8a6434", mane(crop(12, -.035, .017, -.006, .060)), jaw=.96, nose=1.15),
        Part(straw_hat, paint("a8874a", wear=.5, dirt=.6, extra=straw), rigid("head")),
        Part(hat_band, cloth("7a3326"), rigid("head")),
        Part(sloped(tunic_body), cloth("86612e", lambda p, n, c: weave(p, patch(p, c, (.09, 1.12, .10), (.034, .036), 6, "6d6a48"))), skirt),
        Part(sleeves, cloth("86612e"), arms),
        Part(rope_belt, paint("8a6a3e", wear=.7, dirt=.8), skirt),
        Part(trousers, cloth("5a4a34"), legs),
        Part(ankles, paint("a8704a", wear=.18, dirt=.5), legs, .75),
        Part(shoes, leather("4b3826"), legs, .7),
    ]),
    "townswoman": (.955, {}, [
        *person("c69a78", dict(brows="7d5a30", stubble=0, brow=.7, mood=.5, iris="45688a", lips="b85f52"), "a97c40", drawn_back, jaw=.86, nose=.78, lips=1.25, neck=.82),
        Part(headscarf, cloth("a3967a"), rigid("head")),
        Part(fit(shirt, .90, .84, .9), cloth("34495c"), torso),
        Part(fit(jacket_sleeves, **SLIM), cloth("34495c"), arms),
        Part(long_skirt, cloth("34495c", mended(hem_band("a3946c"), ((-.20, .42, .17), (.036, .042), 8, "5b5a48"), ((.21, .30, .20), (.034, .036), -10, "74402e"))), gown),
        Part(fit(shawl, 1.06, 1.24), cloth("74402e", checked("d0a05a")), cape),
        Part(fit(apron(.42, .100, 1.0, .024, straps=False), .95), cloth("a1957a", stained), gown),
        Part(small_boots, leather("4a3020"), legs, .6),
    ]),
    "laura": (.945, {"spine": 1, "chest": 1, "head": -3}, [
        *person("cba088", dict(brows="17110f", stubble=0, brow=.62, mood=.1, iris="3a2a24", lips="a8685f", asleep=True), "17131a", loose_hair(), jaw=.82, nose=.80, lips=1.15, neck=.78, arms_=open_hands),
        Part(bust(fit(shirt, .86, .82, .84), .92), cloth(PLUM), torso),
        Part(fit(jacket_sleeves, .86, .86, .94), cloth(PLUM), arms),
        Part(lace(bust(fit(shirt, .86, .82, .84), .92)), paint("b9ab90", wear=.4, dirt=.5, blotch=.06, extra=lace_paint), torso_and_arms),
    ]),
    "elder": (.96, {"spine": 8, "chest": 8, "head": -15}, [
        *person("c79a78", dict(brows="b9b2a4", stubble=.1, brow=1.4, iris="5a6a70", age=.9), "9a9488", mane(crop(15, -.070, .018, -.008, .085)), beard(.20, 1.1, 8), nose=1.3, neck=.9),
        Part(fit(robe, .97), cloth("5e4733", hem_band("33261b", .10, .02)), robe_bones),
        Part(wide_sleeves, cloth("5e4733"), arms),
        Part(hood, cloth("4a3a2c"), rigid("chest")),
        Part(fit(rope_belt, 1.08), paint("a08a5c", wear=.7, dirt=.8), gown),
        Part(small_boots, leather("3a281c"), legs, .7),
    ]),
    "priest": (.99, {"spine": 1, "chest": 1, "head": -2}, [
        *person("7a4e34", dict(brows="1a1210", stubble=.1, brow=.95, mood=.5, iris="2c1a10", age=.4), "1d1613", mane([]), jaw=.98, nose=1.1, lips=1.4),
        Part(robe, cloth("a59878", hem_band("a98a44", .10, .014)), robe_bones),
        Part(wide_sleeves, cloth("a59878"), arms),
        Part(stole, cloth("6a2230", sun_marks), gown),
        Part(fit(rope_belt, 1.12), paint("a98a44", wear=.7, dirt=.8), gown),
        Part(small_boots, leather("3a281c"), legs, .7),
    ]),
    "banker": (.975, {"spine": 2, "chest": 2, "head": -4}, [
        *person("c39a7c", dict(brows="8a857c", stubble=.05, brow=1.2, mood=.5, iris="4a5a5e", age=.7), "8f8a80", mane(crop(31, -.055, .015, -.004, .060)), moustache, jaw=.98, nose=1.3, neck=.95),
        Part(flat_cap, cloth("3a2430"), rigid("head")),
        Part(neckerchief, cloth("b9ab88"), neck_bones),
        Part(fit(shirt, 1.05), cloth("274038"), torso),
        Part(fit(jacket_sleeves, arm=1.02), cloth("274038"), arms),
        Part(fit(vest, 1.06), leather("7a5a2a"), torso, .75),
        Part(fit(wide_belt, 1.04), leather("33221a"), skirt, .6),
        Part(buckle, steel("c09a45"), skirt, .4, .65),
        Part(belt_bags, leather("6a4a2c"), skirt, .65),
        Part(breeches, cloth("35302e"), legs),
        Part(lambda p: np.maximum(tall_boots(p), p[:, 1] - .34), leather("2f2019"), legs, .55),
    ]),
    "ranger": (.97, {"spine": 1, "chest": 1, "head": -2}, [
        *person("b57d56", dict(brows="2a1710", stubble=0, brow=.85, mood=1.0, iris="4b6b34", lips="96503f"), "3a1f14", braid, jaw=.88, nose=.85, lips=1.2, neck=.86),
        Part(fit(jacket, .87, .84), cloth("5f5a3c"), skirt),
        Part(fit(jacket_sleeves, **SLIM), cloth("5f5a3c"), arms),
        Part(bust(fit(cuirass, .92, .92), .95), leather("6a4426"), torso, .6),
        Part(fit(baldric, .93), leather("33221a"), torso, .6),
        Part(lambda p: shoulder(p, 1, .86), leather("6a4426"), arms, .6),
        Part(bracer, leather("4a2f1c"), arms, .6),
        Part(fit(hood, 1.08), cloth("23504c"), rigid("chest")),
        Part(back_cape, cloth("23504c"), hang),
        Part(quiver, leather("4a2f1c"), rigid("chest"), .65),
        Part(arrows, cloth("c9bda0"), rigid("chest")),
        Part(fit(wide_belt, .95), leather("3f2716"), skirt, .6),
        Part(hose, cloth("3a342c"), legs),
        Part(tall_boots, leather("4f3220"), legs, .6),
    ]),
    "knight": (1.04, {"spine": 1, "chest": 1, "head": -2}, [
        *person("c4906a", dict(brows="5f5a54", stubble=.45, brow=1.2, mood=.9, iris="4a5a68", age=.6), "77716a", mane(crop(21, -.005, .016, -.004, .068)), moustache, jaw=1.10, nose=1.15, neck=1.15),
        Part(fit(breastplate, 1.06), steel("a4a8ae"), torso, .35, .6),
        Part(gorget, steel("a4a8ae"), rigid("chest"), .35, .6),
        Part(fit(fauld, 1.03), steel("8d9094"), skirt, .4, .55),
        Part(lambda p: shoulder(p, 3, 1.25, True), steel("a4a8ae"), arms, .35, .6),
        Part(arm_plates, steel("8d9094"), arms, .4, .55),
        Part(leg_plates, steel("8d9094"), legs, .4, .55),
        Part(jacket, cloth("3a2a28"), skirt),
        Part(jacket_sleeves, cloth("3a2a28"), arms),
        Part(hose, cloth("35302b"), legs),
        Part(wide_belt, leather("4a2d19"), skirt, .6),
        Part(buckle, steel("b08f45"), skirt, .45, .6),
        Part(back_cape, cloth("7a1f1c"), hang),
    ]),
    "wizard": (.99, {"spine": 5, "chest": 5, "head": -10}, [
        *person("c09478", dict(brows="d8d2c6", stubble=.1, brow=1.5, mood=.7, iris="4a5fa0", age=.8), "aca698", mane(crop(24, -.120, .019, -.006, .080)), beard(.26, 1.0, 11, .016), nose=1.35, neck=.9),
        Part(pointed_hat, cloth("33244a", stars), rigid("head")),
        Part(pointed_band, steel("b9954a"), rigid("head"), .5, .5),
        Part(robe, cloth("33244a", lambda p, n, c: stars(p, n, hem_band("b9954a", .105, .012)(p, n, c))), robe_bones),
        Part(wide_sleeves, cloth("33244a", stars), arms),
        Part(fit(shawl, 1.10, 1.22), cloth("221932"), cape),
        Part(fit(wide_belt, 1.12), leather("4a2d19"), gown, .6),
        Part(fit(belt_bags, 1.12), leather("6d4a2a"), gown, .65),
        Part(small_boots, leather("3a281c"), legs, .7),
    ], 2.22),
    "rogue": (.98, {"spine": 4, "chest": 4, "head": -8}, [
        *person("a9785a", dict(brows="17100e", stubble=.2, brow=1.0, mood=1.3, iris="7a8a3a"), "17110f", mane(crop(27, -.02, .014, -.012, .045)), jaw=.92, nose=.95, neck=.9),
        Part(hood_up, cloth("2b2d33"), rigid("head")),
        Part(scarf, cloth("6b1f22"), neck_bones),
        Part(cloak_shape, cloth("2b2d33"), cape),
        Part(fit(jacket, .95), cloth("3b3a3a"), skirt),
        Part(fit(jacket_sleeves, arm=.92), cloth("3b3a3a"), arms),
        Part(fit(cuirass, .95), leather("2e2320"), torso, .55),
        Part(fit(cuirass_straps, .95), leather("5a3a22"), torso, .6),
        Part(bracer, leather("2e2320"), arms, .55),
        Part(wide_belt, leather("4a2f1c"), skirt, .6),
        Part(belt_bags, leather("4a2f1c"), skirt, .65),
        Part(buckle, steel("8d8a84"), skirt, .45, .6),
        Part(hose, cloth("2c2a2a"), legs),
        Part(tall_boots, leather("2a201b"), legs, .55),
    ]),
    "barbarian": (1.10, {"spine": 4, "chest": 4, "head": -7}, [
        *person("b98060", dict(brows="7a3414", stubble=.1, brow=1.4, mood=1.4, iris="4a7080"), "7c3816", mane(crop(30, -.130, .022, .004, .062, 24)), beard(.13, 1.2, 14, .014), jaw=1.14, nose=1.25, neck=1.35, arms_=fit(bare_arms, arm=1.32)),
        Part(fit(lambda p: np.maximum(torso_form(p, .0), .90 - p[:, 1]) - .010 * smoothstep(.10, .0, np.abs(length(mirror(p) - vec(.075, 1.225, .06)) - .02)), 1.15, 1.18), paint("b98060", wear=.18, dirt=.5, blotch=.05), torso, .75),
        Part(circlet, steel("8d7a4a"), rigid("head"), .45, .6),
        Part(fur, paint("6b5236", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), cape),
        Part(fit(baldric, 1.16, 1.18), leather("4a2d19"), torso, .6),
        Part(fit(bracer, arm=1.25), leather("4a2d19"), arms, .6),
        Part(fit(wide_belt, 1.14), leather("4a2d19"), skirt, .6),
        Part(lambda p: buckle(p - vec(0, 0, .018)), steel("b08f45"), skirt, .45, .6),
        Part(kilt, leather("6a4a2c"), skirt, .7),
        Part(hose, cloth("4b3d30"), legs),
        Part(fur_boots, paint("5a4028", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), legs),
    ]),
    # Adventurers with a name and a story of their own (scripts/adventurers.gd).
    "tobin": (.965, {"spine": 1, "chest": 2, "head": -3}, [
        *person("c99470", dict(brows="7a5a30", stubble=0, brow=.95, mood=.1, iris="5a7a90"), "7c5c2c", mane(crop(41, -.010, .019, .004, .052, 30)), jaw=.92, nose=.9, neck=.86),
        Part(lambda p: sloped(tunic_body)(p) - .003 + quilt(p, .045, .003), cloth("7a6a48", mended(lambda p, n, c: weave(p, c), ((-.075, 1.13, .11), (.034, .036), 5, "4c5333"), ((.10, .80, .12), (.034, .040), -6, "93492c"))), skirt),
        Part(jacket_sleeves, cloth("7a6a48"), arms),
        Part(neckerchief, cloth("6b2a22"), neck_bones),
        Part(lambda p: shoulder(p, 1, .95), leather("5a351d"), arms, .6),
        Part(wide_belt, leather("3f2716"), skirt, .6),
        Part(buckle, steel("8d7a4a"), skirt, .5, .5),
        Part(belt_bags, leather("6a4a2c"), skirt, .65),
        Part(hose, cloth("4c4436"), legs),
        Part(tall_boots, leather("5a3a24"), legs, .6),
    ]),
    "hilda": (1.07, {"spine": 1, "chest": 1, "head": -2}, [
        *person("cf9a78", dict(brows="9a7a40", stubble=0, brow=1.0, mood=1.0, iris="4a7a8a", lips="a85a4a"), "846432", two_braids, jaw=.96, nose=.95, lips=1.2, neck=1.0, arms_=fit(bare_arms, arm=1.14)),
        Part(neckerchief, cloth("7a3a4a", knitted), neck_bones),
        Part(fit(shirt, 1.0), cloth("7a6a4c"), torso),
        Part(bust(fit(cuirass, 1.0)), leather("5c3820"), torso, .6),
        Part(fur, paint("7a6a50", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), cape),
        Part(fit(bracer, arm=1.12), leather("4a2d19"), arms, .6),
        Part(fit(wide_belt, 1.04), leather("4a2d19"), skirt, .6),
        Part(buckle, steel("b08f45"), skirt, .45, .6),
        Part(kilt, leather("5a4a34"), skirt, .7),
        Part(hose, cloth("4b3d30"), legs),
        Part(fur_boots, paint("6a553a", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), legs),
    ]),
    "sister_anwen": (.96, {"spine": 4, "chest": 3, "head": -6}, [
        *person("c49878", dict(brows="6a6258", stubble=0, brow=.8, mood=.1, iris="5a6a62", lips="a0645a", age=.7), "8a8478", jaw=.90, nose=.95, neck=.85),
        Part(wimple, cloth("a59878"), neck_bones),
        Part(veil, cloth("26262c"), neck_bones),
        Part(fit(robe, .94), cloth("3a3a42", mended(hem_band("26262c", .10, .02), ((.19, .36, .17), (.036, .040), 7, "5b5a48"))), robe_bones),
        Part(fit(wide_sleeves, arm=.94), cloth("3a3a42"), arms),
        Part(fit(rope_belt, 1.06), paint("8a7a54", wear=.7, dirt=.8), gown),
        Part(small_boots, leather("3a281c"), legs, .7),
    ]),
    "corvin": (1.01, {"spine": 2, "chest": 2, "head": -4}, [
        *person("a87c5c", dict(brows="1d1512", stubble=.62, brow=1.1, mood=1.0, iris="6a6a5a", age=.35), "231a16", mane(crop(44, -.060, .018, -.006, .050)), jaw=.98, nose=1.15),
        Part(wide_hat, leather("2f241c"), rigid("head"), .75),
        Part(fit(hauberk, .94), paint("7d7f82", wear=.5, dirt=.8, blotch=.12, extra=mail_paint), mail_bones, .5, .5),
        Part(long_coat, leather("4a3a2c"), robe_bones, .75),
        Part(fit(jacket_sleeves, arm=1.12), leather("4a3a2c"), arms, .75),
        Part(bracer, leather("2e211a"), arms, .6),
        Part(wide_belt, leather("3f2716"), skirt, .6),
        Part(buckle, steel("8d8a84"), skirt, .45, .6),
        Part(hose, cloth("33302c"), legs),
        Part(tall_boots, leather("35261c"), legs, .6),
    ]),
}


if __name__ == "__main__":
    hero.CACHE = os.path.join(hero.CACHE, "..", "villagers")
    for name in [a for a in sys.argv[1:] if a in PEOPLE] or PEOPLE:
        size, stoop, parts, *top = PEOPLE[name]
        layer = {name.title().replace("_", ""): (parts, FACES, TEXTURE, *(top or [1.90]), 1.47), **EXTRAS.get(name, {})}
        if "assemble" not in sys.argv:
            for one in layer:
                hero.prepare(one, "quick" in sys.argv, layer)
        hero.build(os.path.join(ASSETS, name + ".glb"), layer, MOVES, stoop, size, .5 if any(part.bones in (gown, robe_bones) for part in parts) and name != "corvin" else .7)
