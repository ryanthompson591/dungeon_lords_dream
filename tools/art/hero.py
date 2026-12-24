"""Sculpts the Dreamer: a thin, stooped, down-on-his-luck man in a torn hooded cape.

He keeps the skeleton layout and movement animations of the KayKit Rogue (CC0), restretched to adult proportions.
Run: python hero.py [quick]
"""
import os
import sys

import numpy as np

import mesh
from glb import Glb, global_matrices
from sdf import *

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "..", "assets", "characters")

LEG, ARM = 1.72, 1.12
SHOULDER, ELBOW, WRIST, HAND, GRIP = 0.19, 0.47, 0.76, 0.834, 0.92
ARM_Y, HIP_Y, THIGH_Y, KNEE_Y, ANKLE_Y, LEG_X = 1.33, 0.698, 0.894, 0.503, 0.249, 0.125
SPINE_Y, CHEST_Y, NECK_Y = 0.868, 1.168, 1.418


# Skin weights: each returns {bone: weight}

def chain(x, joints):
    """joints: bones in order, with the position and softness of the bend before each."""
    out, rest = {}, np.ones(len(x), F)
    for (bone, _, _), after in zip(joints, joints[1:] + [None]):
        go = smoothstep(after[1] - after[2], after[1] + after[2], x) if after else 0
        out[bone] = rest * (1 - go)
        rest = rest * go
    return out


def torso(p):
    return chain(p[:, 1], [("hips", 0, 0), ("spine", SPINE_Y, .07), ("chest", CHEST_Y - .06, .08)])


def scale(w, k):
    return {b: v * k for b, v in w.items()}


def add(*ws):
    out = {}
    for w in ws:
        for b, v in w.items():
            out[b] = out.get(b, 0) + v
    return out


def arms(p):
    out = {}
    for side, s in (("l", 1), ("r", -1)):
        w = chain(p[:, 0] * s, [("chest", 0, 0), ("upperarm." + side, SHOULDER - .02, .06), ("lowerarm." + side, ELBOW, .05), ("wrist." + side, WRIST, .03), ("hand." + side, HAND - .03, .02)])
        out = add(out, scale(w, (p[:, 0] * s > 0) * 1.0))
    return out


def legs(p):
    out = {}
    for side, s in (("l", 1), ("r", -1)):
        w = chain(-p[:, 1], [("hips", 0, 0), ("upperleg." + side, -THIGH_Y + .02, .06), ("lowerleg." + side, -KNEE_Y, .05), ("foot." + side, -ANKLE_Y + .02, .04)])
        foot = w["foot." + side]
        toe = smoothstep(.12, .2, p[:, 2])
        w["toes." + side] = foot * toe
        w["foot." + side] = foot * (1 - toe)
        out = add(out, scale(w, (p[:, 0] * s > 0) * 1.0))
    return out


def skirt(p):
    drop = smoothstep(.9, .62, p[:, 1]) * .8
    left = smoothstep(-.09, .09, p[:, 0])
    return add(scale(torso(p), 1 - drop), {"upperleg.l": drop * left, "upperleg.r": drop * (1 - left)})


def cape(p):
    out = smoothstep(.17, .34, np.abs(p[:, 0])) * .7
    left = p[:, 0] > 0
    return {"chest": 1 - out, "upperarm.l": out * left, "upperarm.r": out * ~left}


def rigid(bone):
    return lambda p: {bone: np.ones(len(p), F)}


# The sculpture, standing in a T with arms along x and facing +z

HEAD = (0, 1.585, .045)


def skin_head(p):
    q = mirror(p)
    x, y, z = HEAD
    d = ellipsoid(q, (0, y + .055, z - .012), (.108, .122, .128))
    d = join(.05, d, ellipsoid(q, (0, y - .045, z + .03), (.082, .105, .088)))          # face
    d = join(.03, d, ellipsoid(q, (0, y - .128, z + .078), (.036, .03, .034)))          # chin
    d = join(.03, d, cone(q, (.0, y - .115, z + .06), (.07, y - .06, z - .02), .026, .026))  # jaw
    d = join(.022, d, ellipsoid(q, (.063, y - .012, z + .075), (.03, .02, .03)))        # cheekbone
    d = cut(.035, d, ellipsoid(q, (.078, y - .066, z + .088), (.03, .036, .03)))        # hollow cheek
    d = join(.02, d, cone(q, (.012, y + .042, z + .114), (.07, y + .03, z + .083), .017, .015))  # brow
    d = cut(.022, d, ellipsoid(q, (.041, y + .008, z + .122), (.026, .021, .024)))      # eye socket
    d = join(.012, d, cone(q, (0, y + .03, z + .113), (0, y - .03, z + .16), .012, .021))  # nose
    d = join(.010, d, ellipsoid(q, (.018, y - .036, z + .136), (.013, .011, .015)))     # nostril
    d = join(.012, d, cone(q, (0, y - .083, z + .116), (.026, y - .09, z + .1), .011, .006))  # lip
    d = cut(.006, d, cone(q, (0, y - .074, z + .13), (.032, y - .082, z + .108), .004, .003))  # mouth
    ear = ellipsoid(rotate(q, (.112, y - .002, z - .012), y=25), (0, 0, 0), (.014, .04, .026))
    d = join(.012, d, ear)
    d = join(.04, d, cone(p, (0, NECK_Y - .06, -.01), (0, y - .08, z - .02), .052, .05))  # thin neck
    return d


def face_paint(p, n, c):
    x, y, z = HEAD
    q = mirror(p)
    c = tint(c, "b5563f", smoothstep(.055, .012, length(q - vec(0, y - .026, z + .16))) * .6)  # cold red nose
    c = tint(c, "b5563f", smoothstep(.05, .01, length(q - vec(.06, y - .025, z + .1))) * .3)
    c = tint(c, "5b3a45", smoothstep(.035, .012, length(q - vec(.041, y + .002, z + .1))) * .75)  # tired eyes
    beard = smoothstep(y - .035, y - .075, p[:, 1]) * smoothstep(NECK_Y + .0, y - .15, p[:, 1]) * smoothstep(z - .05, z + .02, p[:, 2])
    return tint(c, "4b3a35", beard * (.62 + .3 * noise(p, 160, 9)))


def eyes(p):
    x, y, z = HEAD
    return ellipsoid(mirror(p), (.041, y + .006, z + .094), (.021, .017, .017))


def eye_paint(p, n, ao, edge):
    x, y, z = HEAD
    q = mirror(p)
    r = np.hypot(q[:, 0] - .039, q[:, 1] - (y + .003))
    c = np.tile(hexcol("e6dcc4"), (len(p), 1))
    c = tint(c, "4a6d7c", smoothstep(.0105, .009, r))
    c = tint(c, "0c0a0c", smoothstep(.0058, .0045, r))
    c = tint(c, "7a4a40", smoothstep(y + .0125, y + .015, p[:, 1]))
    return c * (.55 + .45 * ao[:, None])


def hair(p):
    x, y, z = HEAD
    q = mirror(p)
    d = ellipsoid(p, (0, y + .06, z - .03), (.123, .13, .133))
    d = join(.03, d, ellipsoid(p, (0, y - .03, z - .075), (.108, .12, .07)))
    # Receding: cut the forehead and temples away, leaving a thin tuft.
    d = cut(.02, d, ellipsoid(q, (.055, y + .04, z + .13), (.075, .1, .1)))
    d = cut(.02, d, ellipsoid(p, (0, y - .02, z + .13), (.14, .12, .13)))
    strand = np.sin(np.arctan2(p[:, 0], p[:, 1] - y + .1) * 34 + 3 * noise(p, 12, 5) + 9 * (p[:, 2] - z))
    d = d + .005 * strand + .008 * noise(p, 26, 6)
    tufts = [((.02, y + .165, z + .05), (.045, y + .2, z + .1), .022), ((-.05, y + .16, z + .0), (-.085, y + .2, z + .03), .024),
             ((.07, y + .13, z - .05), (.125, y + .165, z - .06), .024), ((-.02, y + .17, z - .08), (-.03, y + .215, z - .13), .026),
             ((.1, y - .02, z - .07), (.128, y - .1, z - .09), .025), ((-.1, y - .02, z - .07), (-.13, y - .09, z - .08), .025)]
    for a, b, r in tufts:
        d = join(.03, d, cone(p, a, b, r, .003))
    return d


def brows(p):
    x, y, z = HEAD
    q = mirror(p)
    # Raised in the middle: worried, not angry.
    return cone(q, (.018, y + .058, z + .125), (.068, y + .036, z + .097), .009, .006) + .003 * noise(p, 120, 8)


def ragged(p, seed, depth, teeth):
    """Uneven hem height around the body."""
    a = np.arctan2(p[:, 0], p[:, 2])
    ring = np.stack([np.sin(a), np.cos(a), np.zeros_like(a)], 1)
    return depth * noise(ring, teeth, seed) + depth * .6 * noise(ring, teeth * 2.7, seed + 1)


def folds(p, count, seed):
    a = np.arctan2(p[:, 0], p[:, 2])
    return np.sin(a * count + 2.5 * noise(p, 5, seed))


def cape_shape(p):
    q = p - vec(0, 0, -.012)
    solid = ellipsoid(q, (0, 1.24, 0), (.36, .235, .2))
    solid = join(.09, solid, ellipsoid(q, (0, 1.2, -.05), (.25, .3, .165)))
    solid = solid + .010 * folds(p, 9, 21) * smoothstep(1.42, 1.2, p[:, 1]) + .006 * noise(p, 11, 22)
    shell = np.abs(solid) - .011
    hem = 1.135 + ragged(p, 23, .055, 3.2) - .10 * smoothstep(.02, -.12, p[:, 2]) + .06 * smoothstep(.2, .34, np.abs(p[:, 0]))
    d = shell
    d = np.maximum(d, (hem - p[:, 1]) * .75)
    # Open at the throat.
    d = cut(.02, d, cone(p, (0, 1.46, .2), (0, 1.16, .26), .05, .012))
    return d


def cowl(p):
    """The hood, thrown back and bunched round the neck."""
    q = rotate(p, (0, 1.435, -.012), x=-20)
    d = torus(q - vec(0, -.012, 0), .118, .036, 1.1) + .009 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 7 + 3 * noise(p, 7, 31))
    d = join(.05, d, torus(rotate(p, (0, 1.4, -.02), x=-6), .145, .034, 1.0))
    bag = ellipsoid(rotate(p, (0, 1.41, -.17), x=-28), (0, 0, 0), (.115, .05, .1))
    tail = cone(p, (0, 1.38, -.235), (.03, 1.24, -.27), .04, .012)
    d = join(.05, d, bag)
    d = join(.05, d, tail)
    return d + .005 * noise(p, 18, 32)


def cape_paint(p, n, c):
    c = tint(c, "2f3f4f", smoothstep(1.28, 1.08, p[:, 1]) * .7 + .25 * noise(p, 7, 40))
    weave = np.sin(p[:, 0] * 520) * np.sin(p[:, 1] * 520)
    c = c * (1 + .05 * weave[:, None])
    # A patch in another cloth, stitched on the back, and one on a shoulder.
    for at, h, s in (((-.13, 1.2, -.2), "8a6a3f", .055), ((.2, 1.38, .0), "6e4a3a", .05)):
        q = np.abs(rotate(p, at, x=0, z=14))
        e = np.maximum(q[:, 0], np.where(abs(at[2]) > .1, q[:, 1], q[:, 2]))
        near = q.max(1) < s * 1.7
        c = tint(c, h, smoothstep(s, s - .004, e) * near)
        dash = (np.sin((q[:, 0] + q[:, 1] + q[:, 2]) * 330) > 0) * 1.0
        c = tint(c, "d9c9a0", smoothstep(.0045, .002, np.abs(e - s + .009)) * dash * near)
    return c


def tunic(p):
    y = p[:, 1]
    q = p - vec(0, 0, -.004)
    d = ellipsoid(q, (0, 1.2, 0), (.175, .24, .118))
    d = join(.12, d, ellipsoid(q, (0, 1.0, .012), (.142, .2, .112)))
    flare = np.hypot(q[:, 0] / 1.0, q[:, 2] / .78) - (.142 + .17 * np.clip(.93 - y, 0, .5)) - .012 * folds(p, 8, 51) * smoothstep(.93, .7, y)
    skirt_shell = np.maximum(np.abs(flare * .85) - .011, y - .95)
    skirt_shell = np.maximum(skirt_shell, (.66 + ragged(p, 53, .05, 3.6) - y) * .75)
    d = join(.03, d, np.maximum(flare * .85, np.maximum(y - .98, .86 - y)))
    d = join(.012, d, skirt_shell)
    return d + .004 * noise(p, 16, 54) + .004 * np.sin(y * 95 + 5 * noise(p, 6, 55)) * smoothstep(.05, .0, np.abs(y - 1.03))


def sleeves(p):
    q = mirror(p)
    d = cone(q, (.13, ARM_Y - .01, 0), (ELBOW, ARM_Y, 0), .072, .05)
    d = join(.03, d, cone(q, (ELBOW, ARM_Y, -.002), (.58, ARM_Y, 0), .05, .056))
    d = d + .005 * np.sin(q[:, 0] * 70 + 4 * noise(p, 9, 61))
    end = .6 + .03 * noise(p, 22, 62) - .03 * (p[:, 0] < 0)
    return np.maximum(d, q[:, 0] - end)


def tunic_paint(p, n, c):
    c = tint(c, "6b5236", smoothstep(.85, .62, p[:, 1]) * .8 + .3 * noise(p, 6, 70))
    return c * (1 + .06 * (np.sin(p[:, 0] * 430) * np.sin((p[:, 1] + p[:, 2]) * 430))[:, None])


def forearms(p):
    q = mirror(p)
    d = join(.02, cone(q, (.5, ARM_Y, 0), (.6, ARM_Y, 0), .04, .043), cone(q, (.6, ARM_Y, 0), (WRIST + .01, ARM_Y, 0), .043, .029))
    # Hands closed in a fist around whatever is held; a grip runs front to back.
    palm = ellipsoid(q, (HAND + .032, ARM_Y - .014, 0), (.062, .036, .05))
    d = join(.03, d, palm)
    for i in range(4):
        z = -.036 + i * .024
        out = .957 - abs(i - 1.4) * .006
        d = join(.007, d, path(q, [(.875, ARM_Y + .006, z), (out, ARM_Y - .012, z), (out - .002, ARM_Y - .06, z), (.905, ARM_Y - .085, z)], [.0145, .0148, .0142, .013]))
    d = join(.012, d, path(q, [(.8, ARM_Y - .02, .03), (.86, ARM_Y - .05, .052), (.905, ARM_Y - .088, .036)], [.018, .016, .013]))
    return d


def bandage(p):
    on = smoothstep(.0, .01, p[:, 0])
    d = cone(p, (.6, ARM_Y, 0), (.8, ARM_Y, 0), .049, .037)
    turn = np.arctan2(p[:, 1] - ARM_Y, p[:, 2]) / (2 * np.pi)
    saw = np.mod(p[:, 0] / .034 + turn, 1.0)
    d = d - .006 * saw
    d = np.maximum(d, np.maximum(.615 - p[:, 0], p[:, 0] - .795))
    return join(.01, d, cone(p, (.64, ARM_Y - .045, .01), (.655, ARM_Y - .13, .03), .012, .005))


def trousers(p):
    q = mirror(p)
    d = join(.05, ellipsoid(p, (0, .86, 0), (.135, .1, .1)), cone(q, (.075, .86, 0), (LEG_X, KNEE_Y, .015), .085, .058))
    d = join(.03, d, cone(q, (LEG_X, KNEE_Y, .015), (LEG_X, .33, -.01), .058, .062))
    d = d + .006 * np.sin(p[:, 1] * 75 + 5 * noise(p, 7, 81)) * smoothstep(.62, .5, p[:, 1]) + .004 * noise(p, 20, 82)
    d = np.maximum(d, .33 + .035 * noise(p, 18, 83) - p[:, 1])
    # One knee is worn right through.
    return cut(.008, d, ellipsoid(p, (-LEG_X, KNEE_Y + .015, .083), (.036, .045, .03)))


def knee_paint(p, n, c):
    c = tint(c, "5a4632", .5 * noise(p, 8, 85))
    q = p - vec(LEG_X, KNEE_Y + .01, .07)
    m = smoothstep(.046, .042, np.abs(q[:, :2]).max(1)) * (q[:, 2] > -.05)
    return tint(c, "77754f", m * .9)


def shins(p):
    q = mirror(p)
    d = join(.02, cone(q, (LEG_X, KNEE_Y, .01), (LEG_X, .42, -.012), .047, .05), cone(q, (LEG_X, .42, -.012), (LEG_X, .2, -.02), .05, .036))
    # Toes poking out of the split boot.
    for i in range(3):
        d = np.minimum(d, ellipsoid(p, (-LEG_X - .03 + i * .028, .036, .232 - abs(i - 1.6) * .008), (.014, .013, .02)))
    return d


def boots(p):
    q = mirror(p)
    d = cone(q, (LEG_X, .3, -.016), (LEG_X, .1, -.025), .066, .056)
    d = join(.05, d, ellipsoid(q, (LEG_X, .07, -.035), (.06, .07, .07)))
    d = join(.06, d, ellipsoid(q, (LEG_X + .004, .05, .11), (.066, .056, .125)))
    d = join(.012, d, torus(rotate(q, (LEG_X, .288, -.016), z=5), .062, .014))
    d = d + .005 * np.sin(p[:, 1] * 90 + 5 * noise(p, 9, 91)) * smoothstep(.09, .15, p[:, 1])
    d = np.maximum(d, .004 - p[:, 1])
    d = join(.004, d, np.maximum(np.maximum(d - .008, p[:, 1] - .026), .001 - p[:, 1]))  # sole
    return cut(.008, d, ellipsoid(p, (-LEG_X - .004, .045, .232), (.047, .022, .045)))


def rope(p):
    y = .945 + .012 * np.sin(np.arctan2(p[:, 0], p[:, 2]) - .4)
    a = np.arctan2(p[:, 0], p[:, 2])
    r = np.hypot(p[:, 0], (p[:, 2] + .004) / .82) - .15
    twist = .0035 * np.sin(a * 42 + np.arctan2(p[:, 1] - y, r) * 2)
    d = np.hypot(r, np.minimum(np.abs(p[:, 1] - y - .012), np.abs(p[:, 1] - y + .012))) - .0125 + twist
    knot = ellipsoid(p, (.045, .94, .128), (.026, .026, .02))
    ends = np.minimum(path(p, [(.045, .93, .135), (.06, .84, .163), (.055, .76, .185)], [.011, .01, .012]), path(p, [(.04, .93, .135), (.028, .85, .16), (.024, .8, .172)], [.011, .01, .012]))
    return np.minimum(join(.01, d, knot), ends + .0025 * np.sin(p[:, 1] * 330))


def pouch(p):
    q = rotate(p, (-.15, .86, .07), y=-55, z=6)
    d = ellipsoid(q, (0, -.012, 0), (.05, .058, .034))
    flap = np.maximum(ellipsoid(q, (0, -.005, .004), (.055, .058, .039)), -q[:, 1] - .004 + 4 * q[:, 0] ** 2)
    return np.minimum(join(.006, d, flap), ellipsoid(q, (0, -.016, .042), (.009, .009, .007)))


LANTERN = (.215, .79, .03)


def lantern_metal(p):
    q = rotate(p, LANTERN, z=-6)
    d = np.minimum(cylinder(q - vec(0, -.062, 0), .042, .009, .004), cylinder(q - vec(0, .042, 0), .042, .007, .004))
    d = np.minimum(d, np.maximum(cone(q, (0, .042, 0), (0, .085, 0), .038, .008), .042 - q[:, 1]))
    a = np.round(np.arctan2(q[:, 2], q[:, 0]) / (np.pi / 2) - .5) + .5
    post = np.stack([q[:, 0] - .036 * np.cos(a * np.pi / 2), q[:, 2] - .036 * np.sin(a * np.pi / 2)], 1)
    d = np.minimum(d, np.maximum(length(post) - .0055, np.abs(q[:, 1] + .01) - .055))
    ring = rotate(q, (0, .1, 0), x=90)
    d = np.minimum(d, torus(ring, .02, .0045))
    return np.minimum(d, path(p, [(.16, .945, .03), (.2, .915, .03), (.205, .89, .03)], [.007, .007, .007]))


def lantern_glass(p):
    return cylinder(rotate(p, LANTERN, z=-6) - vec(0, -.01, 0), .029, .05, .006)


def glow_paint(p, n, ao, edge):
    y = p[:, 1] - LANTERN[1] + .01
    return mix(hexcol("ff8a1e"), hexcol("fff0b0"), smoothstep(.05, .0, np.abs(y))[:, None])


def skin(extra=None):
    return paint("b98a6a", wear=.25, dirt=.6, blotch=.07, extra=extra)


def grubby(p, n, c):
    return tint(c, "6a4a38", .35 + .4 * noise(p, 13, 95))


def big(shape, k=1.14):
    """Enlarges the head a little, so his face reads from the high camera."""
    pivot = vec(0, NECK_Y + .015, 0)

    def f(p, *rest):
        q = pivot + (p - pivot) / F(k)
        return shape(q, *rest) * (1 if rest else k)
    return f


PARTS = [
    Part(big(skin_head), big(skin(face_paint)), lambda p: chain(p[:, 1], [("chest", 0, 0), ("head", NECK_Y + .02, .04)]), .75),
    Part(big(eyes), big(eye_paint), rigid("head"), .3),
    Part(big(hair), big(paint("57402f", wear=.6, dirt=.7, blotch=.25, extra=lambda p, n, c: tint(c, "8d8478", smoothstep(.09, .12, np.abs(p[:, 0])) * smoothstep(1.62, 1.55, p[:, 1]) * .7))), rigid("head"), .8),
    Part(big(brows), big(paint("41301f")), rigid("head"), .85),
    Part(cape_shape, paint("4a6579", wear=.55, dirt=.65, extra=cape_paint), cape),
    Part(cowl, paint("526f83", wear=.5, dirt=.75, extra=cape_paint), rigid("chest")),
    Part(tunic, paint("8f7a58", wear=.4, dirt=.6, extra=tunic_paint), skirt),
    Part(sleeves, paint("8f7a58", wear=.4, dirt=.6, extra=tunic_paint), arms),
    Part(forearms, skin(grubby), arms, .75),
    Part(bandage, paint("b3a585", wear=.3, dirt=.8, blotch=.2, extra=lambda p, n, c: tint(c, "7c2f26", smoothstep(.045, .015, length(p - vec(.68, ARM_Y + .03, .03))) * .7)), arms),
    Part(trousers, paint("5e4c40", wear=.5, dirt=.6, extra=knee_paint), legs),
    Part(shins, skin(grubby), legs, .75),
    Part(boots, paint("6a4427", wear=.8, dirt=.6, blotch=.2), legs, .65),
    Part(rope, paint("b7955a", wear=.5, dirt=.8), skirt),
    Part(pouch, paint("7d4a2a", wear=.8, dirt=.7), skirt, .6),
    Part(lantern_metal, paint("6f6256", wear=1.1, dirt=.7, blotch=.25), rigid("hips"), .45, .6),
    Part(lantern_glass, glow_paint, rigid("hips"), .3, glow=True),
]


# Rig

def reshape_rig(glb):
    """Gives the skeleton adult proportions, and stretches every animation to match."""
    nodes = glb.json["nodes"]
    ids = {n.get("name"): i for i, n in enumerate(nodes)}
    old = {n: np.array(nodes[i].get("translation", [0, 0, 0])) for n, i in ids.items()}
    factor = {}
    for n in ids:
        legs_ = n.split(".")[0] in ("hips", "lowerleg", "foot", "toes") or "IK" in n or "control" in n
        factor[n] = LEG if legs_ else ARM if n.split(".")[0] in ("lowerarm", "wrist", "hand", "handslot") else 1.0
    new = {n: old[n] * factor[n] for n in ids}
    new["spine"] = np.array([0, SPINE_Y - HIP_Y, 0])
    new["chest"] = np.array([0, CHEST_Y - SPINE_Y, 0])
    new["head"] = np.array([0, NECK_Y - CHEST_Y, 0])
    for s, side in ((1, "l"), (-1, "r")):
        new["upperarm." + side] = np.array([s * SHOULDER, ARM_Y - CHEST_Y, 0])
        new["upperleg." + side] = np.array([s * LEG_X, THIGH_Y - HIP_Y, 0])
        for part, a, b in (("lowerarm.", SHOULDER, ELBOW), ("wrist.", ELBOW, WRIST), ("hand.", WRIST, HAND)):
            v = old[part + side]
            new[part + side] = v / np.linalg.norm(v) * (b - a)

    def move(name, t):
        out = new[name] + (t - old[name]) * factor[name]
        if name == "hips":
            # Lying bodies are no thicker than before, so don't lift them off the floor.
            y = t[:, 1]
            k = smoothstep(.17, .33, y)
            out[:, 1] = y * mix(1.05, LEG, k)
        return out
    return ids, new, move


STOOP = {"spine": 7.0, "chest": 5.0, "head": -11.0}
ARMS_IN = 16.0  # The original body was wide, so its arms hang far out.


def lean(q, degrees):
    """Turns quaternions about their own x axis."""
    s, c = np.sin(np.radians(degrees) / 2), np.cos(np.radians(degrees) / 2)
    x, y, z, w = q.T
    return np.stack([x * c + w * s, y * c + z * s, z * c - y * s, w * c - x * s], 1)


def swing_in(q, degrees):
    """Turns quaternions about their parent's z axis."""
    s, c = np.sin(np.radians(degrees) / 2), np.cos(np.radians(degrees) / 2)
    x, y, z, w = q.T
    return np.stack([c * x - s * y, c * y + s * x, c * z + s * w, c * w - s * z], 1)


def build(path, quick=False):
    source = Glb(os.path.join(ASSETS, "Rogue.glb"))
    ids, new, move = reshape_rig(source)
    nodes = source.json["nodes"]
    drop = {i for i, n in enumerate(nodes) if "mesh" in n}
    keep = [i for i in range(len(nodes)) if i not in drop]
    index = {old: i for i, old in enumerate(keep)}
    out = Glb()
    out.json = {"asset": {"version": "2.0", "generator": "tools/art/hero.py"}, "scene": 0}
    out.json["nodes"] = []
    for i in keep:
        n = dict(nodes[i])
        n["translation"] = [float(v) for v in new[n["name"]]]
        n["children"] = [index[c] for c in n.get("children", []) if c in index]
        if not n["children"]:
            del n["children"]
        out.json["nodes"].append(n)

    s = mesh.Sculpture(PARTS, (-1.02, -.02, -.36), (1.02, 1.86, .36))
    dense = s.surface(.012 if quick else .0055)
    print("dense", len(dense[1]))
    v, f, uv = mesh.simplify(*dense, 7000 if quick else 14000)
    n, t, images = s.bake(v, f, uv, 512 if quick else 2048)
    print("light", len(v), len(f))

    # Skin weights
    _, which = s._map("field", v)
    weights = np.zeros((len(v), len(keep)))
    for i, part in enumerate(PARTS):
        m = which == i
        if m.any():
            for bone, w in part.bones(v[m]).items():
                weights[m, index[ids[bone]]] += w
    old_joints = source.json["skins"][0]["joints"]
    joints = [index[j] for j in old_joints]
    weights = weights[:, joints]
    order = np.argsort(-weights, 1)[:, :4]
    top = np.take_along_axis(weights, order, 1)
    top /= top.sum(1, keepdims=True)

    out.json["meshes"] = [mesh.write(out, "Dreamer", (v, f, uv, n, t), images, s.glowing(which[f]), (order, top))]

    # Godot only makes a node for a bone if something hangs from it, and the game puts weapons there.
    for hand in ("handslot.l", "handslot.r"):
        out.json["nodes"].append({"name": "Grip." + hand[-1]})
        out.json["nodes"][index[ids[hand]]]["children"] = [len(out.json["nodes"]) - 1]

    # Skin
    rig = out.json["nodes"][index[ids["Rig"]]]
    out.json["nodes"].append({"name": "Dreamer", "mesh": 0, "skin": 0})
    rig["children"] = rig.get("children", []) + [len(out.json["nodes"]) - 1]
    roots = set(range(len(out.json["nodes"]))) - {c for n in out.json["nodes"] for c in n.get("children", [])}
    out.json["scenes"] = [{"nodes": sorted(roots)}]
    world = global_matrices(out.json["nodes"])
    inv = np.stack([np.linalg.inv(world[j]).T.ravel() for j in joints])
    out.json["skins"] = [{"joints": joints, "inverseBindMatrices": out.add(inv, "MAT4")}]

    # Animations, on the bones that matter
    done, animations = {}, []
    names = {i: n.get("name") for i, n in enumerate(nodes)}
    for a in source.json["animations"]:
        channels, samplers = [], []
        lying = any(k in a["name"] for k in ("Death", "Lie", "Dodge", "Jump"))
        for ch in a["channels"]:
            node, kind = ch["target"]["node"], ch["target"]["path"]
            name = names[node]
            if node not in index or "IK" in name or "control" in name or kind == "scale":
                continue
            smp = a["samplers"][ch["sampler"]]
            if smp["input"] not in done:
                done[smp["input"]] = out.add(source.read(smp["input"]), "SCALAR")
            values = source.read(smp["output"]).astype(np.float64)
            if kind == "translation":
                values = move(name, values)
                if np.abs(values - new[name]).max() < 1e-4:
                    continue
            elif name in STOOP and not lying:
                values = lean(values, STOOP[name])
            elif name.startswith("upperarm") and a["name"].split("_")[0] in ("Idle", "Unarmed", "Running", "Walking", "Hit", "1H", "Interact", "PickUp"):
                if name.endswith("l") or not "Attack" in a["name"]:
                    values = swing_in(values, -ARMS_IN if name.endswith("l") else ARMS_IN)
            samplers.append({"input": done[smp["input"]], "output": out.add(values, "VEC3" if kind == "translation" else "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": index[node], "path": kind}})
        animations.append({"name": a["name"], "channels": channels, "samplers": samplers})
    out.json["animations"] = animations
    for image in out.json["images"]:
        image["name"] = image["name"].removeprefix("dreamer_")
    out.save(path)
    for k, img in zip(("color", "normal", "surface"), images):
        if os.environ.get("ART_PREVIEW"):
            img.save(os.path.join(os.environ["ART_PREVIEW"], k + ".png"))


if __name__ == "__main__":
    build(os.path.join(ASSETS, "dreamer.glb"), "quick" in sys.argv)
