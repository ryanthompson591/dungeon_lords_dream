"""Sculpts the things that are only ever seen as pictures in a pack: potions, charms and what adventurers sell.
They never go into the game as models. tools/art/item_icons.gd photographs them.
Run: python treasures.py <folder> [names...]
"""
import sys

import mesh
from props import rusty
from sdf import *

STILL = (0, 0, 0)
GOLD = dict(rough=.35, metal=.75)
IRON = dict(rough=.5, metal=.6)
gold = paint("d09a34", wear=.9, dirt=.8, blotch=.12)
silver = paint("a9adb5", wear=.9, dirt=.8, blotch=.15)
pewter = paint("7f8078", wear=.9, dirt=.8, blotch=.25)
leather = paint("6e4526", wear=.7, dirt=.7, blotch=.25)


def glowing(h):
    c = hexcol(h)
    return lambda p, n, ao, edge: np.clip(c * (.70 + .45 * np.maximum(n[:, 1], 0) + .30 * np.maximum(edge, 0) + .18 * noise(p, 9, 5))[:, None], 0, 1)


def turned(points):
    """A shape turned on a lathe: a stack of (height, radius)."""
    y, r = np.array(points, F).T

    def f(p):
        d = np.hypot(p[:, 0], p[:, 2]) - np.interp(p[:, 1], y, r).astype(F)
        return np.maximum(d, np.abs(p[:, 1] - (y[0] + y[-1]) / 2) - (y[-1] - y[0]) / 2) * .6
    return f


def gem(center, r, tall, sides=8):
    """Cut flat all round, pointed below and flat on top."""
    a = np.arange(sides) * 2 * np.pi / sides + .2

    def f(p):
        q = p - vec(*center)
        side = np.max([q[:, 0] * np.cos(b) + q[:, 2] * np.sin(b) for b in a], 0)
        return np.maximum(np.maximum(side - r, (side * tall - (q[:, 1] + tall) * r) / np.hypot(r, tall)), np.maximum(q[:, 1] - .30 * r, (side + q[:, 1] * 1.1 - r * 1.05) * .67))
    return f


# Charms

def coin(p):
    q = rotate(p, STILL, y=-14, z=9)
    r = np.hypot(q[:, 0], q[:, 1])
    leaf = np.min([np.hypot(q[:, 0] - .125 * np.cos(t), q[:, 1] - .03 - .125 * np.sin(t)) - .085 for t in np.arange(4) * np.pi / 2 + np.pi / 4], 0)
    raised = np.maximum(.036 * smoothstep(.010, -.010, leaf), .040 * smoothstep(.34, .36, r))
    return np.maximum(r - .42 - .006 * noise(p, 8, 1), np.abs(q[:, 2]) - .040 - raised) * .8


def boot(p, x, turn):
    q = rotate(p, (x, 0, 0), y=turn)
    shaft_ = np.maximum(cone(q, (0, -.12, -.10), (0, .36, -.12), .115, .145), q[:, 1] - .33)
    foot = np.maximum(join(.08, ellipsoid(q, (0, -.27, .10), (.115, .115, .24)), cone(q, (0, -.28, -.10), (0, -.05, -.10), .115, .115)), -.36 - q[:, 1])
    return cut(.02, join(.08, shaft_, foot), cone(q, (0, .2, -.12), (0, .5, -.12), .10, .115)) + .004 * noise(p, 20, 2)


def boots(p):
    return np.minimum(boot(p, -.17, 24), boot(p, .19, 34))


def boot_trim(p):
    d = np.full(len(p), 9, F)
    for x, t in ((-.17, 24), (.19, 34)):
        q = rotate(p, (x, 0, 0), y=t)
        d = np.minimum(d, torus(q - vec(0, .31, -.12), .145, .024))
        d = np.minimum(d, box(q - vec(0, -.375, .02), (.105, .022, .28), .02))
        d = np.minimum(d, torus(q - vec(0, -.06, -.10), .128, .016))
    return d


def wings(p):
    d = np.full(len(p), 9, F)
    for x, t in ((-.17, 24), (.19, 34)):
        q = rotate(p, (x, 0, 0), y=t) - vec(.13, .02, -.12)
        for i in range(4):
            tip = vec(.05 + .02 * i, .28 - .085 * i, -.20 - .02 * i)
            d = np.minimum(d, path(q, [(0, 0, 0), tuple(tip * .6), tuple(tip)], [.022, .036, .008]))
    return d


def ring(p):
    q = rotate(p, STILL, x=62, z=8)
    return torus(q, .27, .052) + .005 * noise(p, 16, 3)


def ring_up(p):
    q = rotate(p, STILL, x=62, z=8)
    return np.stack([q[:, 0], -q[:, 2] - .355, q[:, 1]], 1)


def claws(p):
    q = ring_up(p)
    return np.minimum(np.maximum(cylinder(q + vec(0, .03, 0), .125, .035, .01), 0 * q[:, 0] - 1), np.min([cone(q, (.12 * s, -.02, .12 * t), (.095 * s, .09, .095 * t), .024, .018) for s in (-1, 1) for t in (-1, 1)], 0))


def shard(p):
    q = rotate(p, STILL, z=-14, y=20)
    d = np.full(len(p), 9, F)
    for x, z, h, r, lean in ((0, 0, .46, .15, 0), (.17, .05, .27, .085, -20), (-.17, .04, .22, .075, 22)):
        k = rotate(q, (x, -.18, z), z=lean)
        side = np.max([k[:, 0] * np.cos(b) + k[:, 2] * np.sin(b) for b in np.arange(6) * np.pi / 3], 0)
        d = np.minimum(d, np.maximum(side - r, np.maximum((side + (k[:, 1] - h) * .55) * .87, -k[:, 1] - .20 + side * .6)) + 0)
    return d


def glove(p, x, turn):
    """One standing on its cuff, with the back of the hand to the front."""
    q = rotate(p, (x, 0, 0), z=turn)
    cuff = cone(q, (0, -.36, 0), (0, -.08, 0), .135, .088)
    palm = box(q - vec(0, .05, 0), (.092, .105, .042), .035)
    d = join(.05, np.maximum(cuff, -.36 - q[:, 1]), palm)
    for i, tall in enumerate((.115, .150, .140, .100)):
        at = -.070 + .047 * i
        d = join(.008, d, path(q, [(at, .13, 0), (at * 1.08, .13 + tall * .6, .012), (at * 1.12, .13 + tall, .034)], [.027, .025, .021]))
    d = join(.02, d, path(q, [(-.075, -.02, .01), (-.135, .06, .03), (-.140, .125, .045)], [.034, .029, .023]))
    return cut(.012, d, cone(q, (0, -.45, 0), (0, -.27, 0), .125, .095)) + .004 * noise(p, 20, 41)


def gloves(p):
    return np.minimum(glove(p, -.20, 9), glove(p * vec(-1, 1, 1), -.20, 9))


def on_gloves(shape):
    """The same trim on both of them."""
    def f(p):
        return np.minimum(*[shape(rotate(p * vec(s, 1, 1), (-.20, 0, 0), z=9)) for s in (1, -1)])
    return f


glove_hem = on_gloves(lambda q: np.minimum(torus(q - vec(0, -.35, 0), .134, .020), torus(q - vec(0, -.10, 0), .092, .013)))
glove_studs = on_gloves(lambda q: np.min([ellipsoid(q, (x, .07, .046), (.018, .018, .014)) for x in (-.055, 0, .055)] + [ellipsoid(q, (0, -.22, .108), (.026, .026, .018))], 0))
glove_plates = on_gloves(lambda q: np.min([np.maximum(box(rotate(q, (0, y, .036), x=-12) - vec(0, y, .036), (.100 - .004 * i, .036, .022), .012), -9 + 0 * q[:, 0]) for i, y in enumerate((-.03, .03, .09))]
                                          + [cone(q, (-.070 + .047 * i, .16, .012), (-.075 + .050 * i, .22, .030), .033, .029) for i in range(4)], 0))


def boot_bands(p):
    d = np.full(len(p), 9, F)
    for x, t in ((-.17, 24), (.19, 34)):
        q = rotate(p, (x, 0, 0), y=t)
        for y, r in ((.20, .142), (.06, .134)):
            d = np.minimum(d, torus(q - vec(0, y, -.115), r, .020))
        d = np.minimum(d, cut(.004, ellipsoid(q, (0, -.29, .24), (.122, .105, .115)), box(q - vec(0, -.29, .05), (.3, .3, .10))))
        for y, s in ((.20, 1), (.06, 1), (.20, -1), (.06, -1)):
            d = np.minimum(d, cone(q, (.085 * s, y, .0), (.155 * s, y + .03, .075), .024, .003))
    return d


def necklace_cord(low, wide=.20):
    """A loop to hang something from, down to a point."""
    return lambda p: path(p, [(0, low, .01), (-wide * .75, low + .16, 0), (-wide, .34, -.02), (-wide * .5, .45, -.03), (wide * .5, .45, -.03), (wide, .34, -.02), (wide * .75, low + .16, 0), (0, low, .01)], [.013] * 8) + .003 * np.sin((p[:, 0] + p[:, 1]) * 120)


def fang(p):
    return path(p, [(-.03, .06, 0), (.00, -.08, .015), (.03, -.22, .02), (.10, -.35, .01), (.175, -.44, -.01)], [.088, .086, .068, .040, .006]) + .003 * noise(p * vec(1, .3, 1), 24, 43)


def moon(p):
    q = rotate(p, STILL, z=-24, y=12)
    r = np.hypot(q[:, 0], q[:, 1] + .14)
    d = np.maximum(r - .27, .215 - np.hypot(q[:, 0] - .12, q[:, 1] + .10))
    return join(.012, np.maximum(d, np.abs(q[:, 2]) - .045), torus(p - vec(0, .10, 0), .001, .040)) * .8


def talisman(p):
    q = p - vec(0, -.10, 0)
    d = np.maximum(np.hypot(q[:, 0], q[:, 1] * .92) - .30 - .016 * noise(p, 5, 44), np.abs(q[:, 2]) - .070)
    return cut(.02, d + .008 * noise(p, 14, 45), np.maximum(np.hypot(q[:, 0], q[:, 1] - .22) - .036, np.abs(q[:, 2]) - .3)) * .8


def rune(p):
    q = p - vec(0, -.13, .070)
    return np.min([cone(q, a, b, .019, .019) for a, b in (((0, -.16, 0), (0, .13, 0)), ((0, .13, 0), (.12, .02, 0)), ((0, .02, 0), (.12, -.09, 0)), ((0, -.04, 0), (-.11, .06, 0)))], 0)


# What adventurers bring to sell

candlestick = turned([(-.42, .21), (-.38, .22), (-.33, .11), (-.26, .05), (-.16, .035), (-.12, .075), (-.08, .035), (.05, .035), (.09, .06), (.13, .15), (.16, .16), (.175, .06)])
candle = lambda p: np.minimum(np.maximum(np.hypot(p[:, 0], p[:, 2]) - .050 - .010 * noise(p * vec(1, .3, 1), 24, 4), np.abs(p[:, 1] - .24) - .09), path(p, [(.045, .32, .02), (.056, .22, .03)], [.016, .020]))
flame = lambda p: join(.03, ellipsoid(p, (0, .385, 0), (.034, .050, .034)), cone(p, (0, .39, 0), (.005, .47, 0), .024, .004))


def goblet(p):
    d = turned([(-.38, .20), (-.35, .20), (-.31, .08), (-.24, .035), (-.12, .035), (-.09, .06), (-.05, .06), (-.01, .14), (.08, .205), (.20, .215), (.32, .225)])(p)
    a = np.arctan2(p[:, 0], p[:, 2])
    d = d - .010 * smoothstep(.03, .0, np.abs(p[:, 1] - .23) - .02) - .008 * np.cos(a * 9) * smoothstep(.12, .02, np.abs(p[:, 1] - .06))
    return cut(.012, d, ellipsoid(p, (0, .32, 0), (.195, .28, .195)))


def pelt(p):
    q = rotate(p, STILL, y=28)
    r = np.hypot(q[:, 1] / .82, q[:, 2])
    fur = .026 * noise(q * vec(.5, 1, 1), 26, 5) + .016 * noise(q * vec(.4, 1, 1), 60, 6)
    wound = .025 * smoothstep(.02, .0, np.abs(np.mod(r / .085 + np.arctan2(q[:, 1], q[:, 2]) / (2 * np.pi), 1) - .5) * .085) * smoothstep(.36, .38, np.abs(q[:, 0]))
    return (np.maximum(r - .245, np.abs(q[:, 0]) - .41) - fur + wound) * .7


def straps(p):
    q = rotate(p, STILL, y=28)
    r = np.hypot(q[:, 1] / .82, q[:, 2])
    return np.maximum(np.abs(r - .278) - .012, np.minimum(np.abs(q[:, 0] - .19), np.abs(q[:, 0] + .19)) - .032) * .8


def tome(p):
    return rotate(p, STILL, y=-28, x=-16)


def covers(p):
    q = tome(p)
    d = np.maximum(box(q, (.30, .40, .115), .02), -box(q - vec(.06, 0, 0), (.30, .372, .080), .005))
    return d + .004 * noise(p, 18, 7)


def clasps(p):
    q = tome(p)
    d = np.min([np.maximum(box(q - vec(.27 * s, .37 * t, 0), (.075, .075, .128), .012), (.33 - np.abs(q[:, 0]) * .5 - np.abs(q[:, 1]) * .5) * .7) for s in (-1, 1) for t in (-1, 1)], 0)
    face = np.abs(q[:, 2] - .118) - .014
    eye = np.maximum(np.minimum(np.abs(np.hypot(q[:, 0], q[:, 1] * 1.7) - .15) - .017, np.hypot(q[:, 0], q[:, 1]) - .055), face)
    return np.min([d, eye, box(q - vec(.29, 0, .02), (.03, .05, .115), .01)], 0)


def idol(p):
    m = mirror(p)
    head = join(.05, ellipsoid(p, (0, .20, 0), (.185, .195, .18)), box(p - vec(0, .03, .05), (.10, .07, .10), .04))
    head = cut(.02, head, ellipsoid(m, (.078, .185, .165), (.050, .058, .06)))
    head = cut(.01, head, np.maximum(np.abs(p[:, 1] - .02) - .008, .1 - p[:, 2]))
    head = cut(.008, head, np.maximum(np.abs(np.mod(p[:, 0] / .040, 1) - .5) * .040 - .005, np.maximum(np.abs(p[:, 1] - .02) - .035, .1 - p[:, 2])))
    horns = path(m, [(.12, .32, 0), (.23, .40, 0), (.24, .49, .02)], [.045, .032, .006])
    body = join(.05, ellipsoid(p, (0, -.20, 0), (.15, .20, .13)), path(m, [(.13, -.10, .02), (.19, -.22, .06), (.05, -.23, .15)], [.045, .040, .034]))
    legs = path(m, [(.08, -.34, .02), (.19, -.35, .13), (.05, -.37, .20)], [.06, .055, .035])
    return np.min([join(.03, head, horns), body, legs, box(p - vec(0, -.43, .04), (.24, .04, .20), .02)], 0) + .005 * noise(p, 16, 8)


def beads(p):
    d = np.full(len(p), 9, F)
    for i in range(23):
        t = np.radians(118 + 304 / 22 * i)
        r = .036 + .006 * (i % 3)
        d = np.minimum(d, ellipsoid(p, (.30 * np.cos(t), .10 + .34 * np.sin(t), .03 * np.sin(i)), (r, r, r)))
    return d


def pendant(p):
    q = p - vec(0, -.32, .03)
    rim = np.maximum(np.abs(np.hypot(q[:, 0], q[:, 1]) - .105) - .022, np.abs(q[:, 2]) - .035)
    return np.minimum(rim, np.min([cone(q, (.12 * np.cos(t), .12 * np.sin(t), 0), (.165 * np.cos(t), .165 * np.sin(t), 0), .018, .008) for t in np.arange(8) * np.pi / 4], 0))


def crown(p):
    q = rotate(p, (0, 0, 0), x=12, z=-5)
    a, r = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2])
    k = np.abs(np.mod(a / (2 * np.pi) * 7, 1) - .5) * 2
    top = -.02 + .27 * k ** 1.6
    band = np.maximum(np.abs(r - .34 - .10 * (q[:, 1] + .2)) - .018, np.maximum((q[:, 1] - top) * .5, -.24 - q[:, 1]))
    balls = np.min([ellipsoid(q, (.385 * np.sin(t), .275, .385 * np.cos(t)), (.036, .036, .036)) for t in np.arange(7) * 2 * np.pi / 7], 0)
    rims = np.minimum(torus(q - vec(0, -.22, 0), .34, .026), torus(q - vec(0, -.07, 0), .355, .016))
    return np.min([band * .8, balls, rims], 0)


def crown_gems(p):
    q = rotate(p, (0, 0, 0), x=12, z=-5)
    return np.min([ellipsoid(q, (.37 * np.sin(t), -.145, .37 * np.cos(t)), (.042, .042, .042)) for t in np.arange(7) * 2 * np.pi / 7 + np.pi / 7], 0)


# Potions

def bottle(round_):
    r = [(-.36, .15), (-.33, .20), (-.20, .27), (-.06, .27), (.06, .19), (.13, .085)] if round_ else [(-.38, .14), (-.36, .16), (-.10, .17), (.02, .15), (.12, .075)]
    return turned(r)


neck = turned([(.10, .080), (.24, .075), (.25, .105), (.29, .105), (.295, .08)])
cork = turned([(.28, .060), (.40, .072), (.41, .06)])
cord = lambda p: np.minimum(torus(p - vec(0, .155, 0), .088, .018), torus(p - vec(0, .185, 0), .086, .016))


def potion(color, round_=False, fancy=False):
    body = Part(bottle(round_), glowing(color), rough=.2, glow=True)
    glass = Part(neck, paint("8fa39a", wear=.5, dirt=.4), rough=.25)
    parts = [body, glass, Part(cork, paint("8a6238", wear=.6)), Part(cord, paint("b69a62", wear=.6))]
    if fancy:
        parts.append(Part(lambda p: np.minimum(torus(p - vec(0, -.13, 0), .275, .020), torus(p - vec(0, -.34, 0), .195, .026)), gold, **GOLD))
    return parts


def ore(p):
    q = rotate(p, STILL, y=24)
    d = np.min([join(.05, ellipsoid(q, (x, y, z), (r, r * .82, r * .92)), ellipsoid(q, (x + .08, y - .05, z + .05), (r * .7,) * 3)) for x, y, z, r in ((-.17, -.18, .06, .23), (.20, -.21, .02, .20), (.02, .10, -.03, .23))], 0)
    chips = np.abs(noise(q, 5, 21)) * .10 + np.abs(noise(q, 11, 22)) * .035
    return (d - .03 + chips) * .6


def rust(p, n, c):
    c = tint(c, "8a4526", .85 * smoothstep(.05, .45, noise(p, 6, 23)))
    return tint(c, "c3c8d0", .9 * smoothstep(.30, .55, noise(p, 8, 24)))


RED = glowing("d8283c")
ITEMS = {
    "lucky_coin": [Part(coin, gold, **GOLD)],
    "swift_boots": [Part(boots, leather), Part(boot_trim, paint("3f2a1c", wear=.8)), Part(wings, paint("d9d6c8", wear=.4, dirt=.7))],
    "vigor_ring": [Part(ring, gold, **GOLD), Part(claws, gold, **GOLD), Part(lambda p: gem((0, .07, 0), .115, .10)(ring_up(p)), RED, rough=.15, glow=True)],
    "dream_shard": [Part(shard, glowing("a868ff"), rough=.15, glow=True)],
    "leather_gloves": [Part(gloves, leather), Part(glove_hem, paint("3f2a1c", wear=.8))],
    "fencer_gloves": [Part(gloves, paint("6b1f2a", wear=.6, dirt=.6, blotch=.15)), Part(glove_hem, gold, **GOLD), Part(glove_studs, gold, **GOLD)],
    "iron_gauntlets": [Part(gloves, paint("3a2c22", wear=.7)), Part(glove_plates, paint("70757f", wear=1.0, dirt=.6, blotch=.15), **IRON), Part(glove_hem, paint("70757f", wear=1.0, dirt=.6), **IRON)],
    "leather_boots": [Part(boots, paint("4a3a30", wear=.7, dirt=.7, blotch=.2)), Part(boot_trim, paint("8a6a44", wear=.8))],
    "iron_boots": [Part(boots, paint("70757f", wear=1.0, dirt=.6, blotch=.15), **IRON), Part(boot_trim, paint("4d5058", wear=1.0, dirt=.6), **IRON)],
    "orc_boots": [Part(boots, paint("4a4a30", wear=.7, dirt=.8, blotch=.25)), Part(boot_trim, paint("2a2118", wear=.8)), Part(boot_bands, paint("8a857c", wear=1.0, dirt=.7, blotch=.2), **IRON)],
    "wolf_fang": [Part(fang, paint("e2d6b4", wear=.5, dirt=1.0, blotch=.12), rough=.4), Part(lambda p: cylinder(p - vec(-.03, .09, 0), .098, .05, .02), silver, **GOLD), Part(necklace_cord(.14), leather)],
    "moon_pendant": [Part(moon, silver, **GOLD), Part(necklace_cord(.12), silver, **GOLD), Part(lambda p: ellipsoid(p, (-.02, -.13, .01), (.082, .082, .050)), glowing("4f8dff"), rough=.15, glow=True)],
    "stone_talisman": [Part(talisman, paint("77736c", wear=.9, dirt=.9, blotch=.25)), Part(rune, glowing("6fe0c0"), glow=True), Part(necklace_cord(.11), leather)],
    "candlestick": [Part(candlestick, silver, **GOLD), Part(candle, paint("d9cba6", wear=.2)), Part(flame, glowing("ffc050"), glow=True)],
    "iron": [Part(ore, paint("4a4644", wear=.9, dirt=.7, blotch=.3, extra=rust), rough=.45, metal=.35)],
    "goblet": [Part(goblet, pewter, **GOLD)],
    "pelt": [Part(pelt, paint("6d6459", wear=.9, dirt=.9, blotch=.35, extra=lambda p, n, c: tint(c, "2d2825", .8 * smoothstep(-.2, .5, noise(p, 5, 9))))), Part(straps, leather)],
    "tome": [Part(covers, paint("3c2f5c", wear=.9, dirt=.8, blotch=.2)), Part(lambda p: box(tome(p) - vec(.02, 0, 0), (.265, .365, .078), .005) + .004 * np.sin(tome(p)[:, 2] * 260), paint("cdbb8e", wear=.3)), Part(clasps, gold, **GOLD)],
    "idol": [Part(idol, paint("c6b48c", wear=.7, dirt=1.0, blotch=.2, extra=lambda p, n, c: tint(c, "4b3a24", smoothstep(.1, .8, noise(p, 7, 10)) * .5))), Part(lambda p: ellipsoid(mirror(p), (.078, .185, .135), (.026, .030, .026)), glowing("5fe0a0"), glow=True)],
    "necklace": [Part(beads, paint("d8d0bd", wear=.4, dirt=.9, blotch=.08), rough=.3), Part(pendant, gold, **GOLD), Part(lambda p: ellipsoid(p, (0, -.32, .035), (.088, .088, .045)), glowing("2f8ae0"), rough=.15, glow=True)],
    "ruby": [Part(lambda p: gem((0, .10, 0), .36, .42)(rotate(p, STILL, x=24, z=-14)), RED, rough=.1, glow=True)],
    "crown": [Part(crown, gold, **GOLD), Part(crown_gems, glowing("2fae6a"), rough=.15, glow=True)],
    "potion": potion("46c872"),
    "major_potion": potion("e0304a", True, True),
    "mana_potion": potion("3f7cf0", True),
}

if __name__ == "__main__":
    for name in sys.argv[2:] or ITEMS:
        mesh.save_static("%s/%s.glb" % (sys.argv[1], name), [(name, ITEMS[name], (-.52, -.52, -.52), (.52, .52, .52), .011, 9000, 512, STILL)])
