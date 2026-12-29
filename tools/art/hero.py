"""Sculpts the Dreamer: a tired young man with messy hair, in a patched tunic and a torn green cloak.

He keeps the skeleton layout and movement animations of the KayKit Rogue (CC0), restretched to adult proportions.
Run: python hero.py [quick] [layers to redo... | assemble]
"""
import os
import pickle
import sys

import numpy as np

import mesh
from glb import Glb, global_matrices
from sdf import *

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "..", "assets", "characters")

CACHE = os.path.join(HERE, "..", "..", "build", "hero")  # Finished layers, so one can be redone without the rest.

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
    drop = smoothstep(.95, .82, p[:, 1]) * .95  # In step with the legs, or the thighs poke through.
    left = smoothstep(-.07, .07, p[:, 0])
    return add(scale(torso(p), 1 - drop), {"upperleg.l": drop * left, "upperleg.r": drop * (1 - left)})


def cape(p):
    out = smoothstep(.15, .33, np.abs(p[:, 0])) * .85
    left = p[:, 0] > 0
    return {"chest": 1 - out, "upperarm.l": out * left, "upperarm.r": out * ~left}


def rigid(bone):
    return lambda p: {bone: np.ones(len(p), F)}


# The sculpture, standing in a T with arms along x and facing +z. It follows Ryan's character sheet.

FACE = vec(0, 1.63, .02)  # Between the eyes.


def head(jaw=1.0, nose=1.0, lips=1.0, neck=1.0, collarbones=False):
    """A head with his features, or somebody else's (see villagers.py)."""
    return lambda p: head_skin(p, jaw, nose, lips, neck, collarbones)


def head_skin(p, jaw=1.0, nose=1.0, lips=1.0, neck=1.0, collarbones=True):
    q = p - FACE
    m = mirror(q)
    d = ellipsoid(q, (0, .035, -.02), (.087, .106, .108))
    d = join(.045, d, ellipsoid(q, (0, -.045, .02), (.070 * jaw, .085, .070)))
    d = join(.03, d, cone(m, (0, -.116, .052), (.060 * jaw, -.066, -.008), .021 * jaw, .022 * jaw))      # jaw
    d = join(.02, d, ellipsoid(q, (0, -.121, .066), (.026 * jaw, .018 * jaw, .019)))                # chin
    d = join(.02, d, ellipsoid(m, (.050, -.022, .052), (.022, .016, .024)))             # cheekbone
    d = join(.018, d, cone(m, (.012, .029, .083), (.058, .024, .058), .012, .010))      # brow
    d = cut(.018, d, ellipsoid(m, (.035, .002, .104), (.025, .012, .018)))              # eye socket
    d = join(.006, d, ellipsoid(m, (.034, .001, .070), (.024, .015, .0155)))            # eyelids over the eye
    d = join(.014, d, cone(q, (0, .018, .087), (0, -.036, .104 + .006 * nose), .0065 * nose, .0095 * nose))         # nose
    d = join(.008, d, ellipsoid(m, (.0095, -.041, .097), (.0085 * nose, .007 * nose, .010)))
    d = join(.008, d, cone(m, (0, -.0765, .088), (.019, -.079, .080), .0055 * lips, .003 * lips))     # lips
    d = join(.008, d, cone(m, (0, -.0885, .086), (.014, -.088, .080), .0062 * lips, .003 * lips))
    d = cut(.004, d, cone(m, (0, -.0820, .098), (.022, -.0835, .087), .0028, .0018))
    ear = ellipsoid(rotate(m, (.090, -.006, -.014), y=24), (0, 0, 0), (.010, .031, .019))
    d = join(.010, d, cut(.006, ear, ellipsoid(m, (.102, -.002, -.004), (.008, .018, .009))))
    # Neck, collarbones and the bit of chest that shows at the collar.
    d = join(.03, d, cone(p, (0, 1.40, -.012), (0, 1.54, .0), .056 * neck, .050 * neck))
    d = join(.05, d, ellipsoid(p, (0, 1.33, .0), (.15, .07, .085)))
    if not collarbones:
        return join(.05, d, cone(mirror(p), (.030, 1.445, -.022), (.150, 1.365, -.012), .036, .030))
    return join(.012, d, cone(mirror(p), (.012, 1.385, .062), (.12, 1.40, .03), .010, .009))


def shade_of(tone, *k):
    return "".join("%02x" % min(255, int(int(tone[i:i + 2], 16) * v)) for i, v in zip((0, 2, 4), k))


def face(tone, iris="53321c", brows="2c1b13", stubble=.40, brow=1.0, lips=None, age=0.0, mood=0.0, asleep=False):
    """Painted features to suit a skin tone. brow is how heavy the brows are, age adds lines, mood above 0 lifts the brows' outer ends.
    asleep closes the eyes."""
    blush, lid, mouth = shade_of(tone, .84, .71, .70), shade_of(tone, .68, .57, .61), lips or shade_of(tone, .75, .58, .65)
    return lambda p, n, c: face_paint(p, n, c, blush, lid, mouth, iris, brows, stubble, brow, age, mood, asleep)


def face_paint(p, n, c, blush="9c5d40", crease="7d4b38", mouth="8b4c3c", iris="53321c", brows="2c1b13", stubble=.40, heavy=1.0, age=0.0, mood=0.0, asleep=False):
    q = p - FACE
    m = mirror(q)
    x, y, z = m.T
    front = z > .03
    c = tint(c, blush, smoothstep(.030, .008, length(m - vec(.050, -.034, .068))) * .28)
    c = tint(c, blush, smoothstep(.022, .006, length(q - vec(0, -.036, .116))) * .30)
    c = tint(c, mouth, smoothstep(.0075, .004, np.abs(y + .083)) * smoothstep(.022, .015, x) * (z > .06) * .55)
    c = tint(c, "4a241c", smoothstep(.0020, .0010, np.abs(y + .0822 + .06 * x)) * smoothstep(.0245, .021, x) * (z > .06))
    beard = smoothstep(-.052, -.074, y + .25 * np.maximum(0, .04 - x)) * smoothstep(-.155, -.125, y) * smoothstep(-.02, .02, z)
    c = tint(c, "5a3f30", beard * stubble * (1 + .75 * noise(p, 260, 9)))
    if age:
        lines = np.minimum(np.abs(y - .058 - .004 * np.cos(x * 60)), np.abs(y - .074 - .004 * np.cos(x * 60))) + .06 * np.maximum(0, x - .035)
        fold = np.abs(x - .024 - .30 * np.clip(-.036 - y, 0, .06)) + 9 * np.maximum(0, y + .036) + 9 * np.maximum(0, -.075 - y)
        crow = np.abs(np.abs(y - .001) - .5 * (x - .056)) + 9 * np.maximum(0, .058 - x) + 9 * np.maximum(0, x - .072)
        c = tint(c, crease, smoothstep(.0028, .0008, np.minimum(np.minimum(lines, fold), crow)) * front * age)
    # Eyes are painted: a dark upper lid, the white, a brown iris and a spark of light.
    dx = x - .0345
    lid, low = .0100 - 15 * dx ** 2 - .13 * dx, -.0076 + 9 * dx ** 2 - .10 * dx
    c = tint(c, crease, smoothstep(.024, .018, np.abs(dx)) * smoothstep(.0065, .003, np.abs(y - lid - .0055)) * front * .45)
    c = tint(c, crease, smoothstep(.022, .014, np.abs(dx)) * smoothstep(.004, .001, np.abs(y - low + .004)) * front * .35)
    soft = .0007
    inside = smoothstep(-soft, soft, lid - y) * smoothstep(-soft, soft, y - low) * front
    if asleep:  # Lids down: only the lashes show, lying along the lower lid.
        inside = inside * 0
        c = tint(c, crease, smoothstep(.024, .014, np.abs(dx)) * smoothstep(.0, -.008, y - .004) * smoothstep(-.012, -.006, y) * front * .30)
        lid = low + .0012
    c = tint(c, "efe6d6", inside)
    # The gaze is level: both irises sit a touch inward and tuck under the lid.
    r = np.hypot(dx + .0012, y - .0022)
    c = tint(c, iris, inside * smoothstep(.0092, .0084, r))
    c = tint(c, shade_of(iris, .5, .46, .46), inside * smoothstep(.0092, .0084, r) * smoothstep(-.001, .008, y))
    c = tint(c, "120a08", inside * smoothstep(.0044, .0036, r))
    c = tint(c, "ffffff", inside * smoothstep(.0021, .0014, np.hypot(q[:, 0] - np.sign(q[:, 0]) * .0345 - .0030, y - .0056)))
    lash = smoothstep(.0021, .0013, np.abs(y - lid - .0004) - .0008 * smoothstep(0, .02, dx)) * smoothstep(.0238, .0222, np.abs(dx))
    c = tint(c, "1f130f", lash * front)
    # Brows: thick, a little raised in the middle.
    t = np.clip((x - .011) / .050, 0, 1)
    mid = .0335 - .010 * t ** 2 + .002 * t + mood * .011 * (t - .45)
    brow = smoothstep(.0012, -.0008, np.abs(y - mid) - .0052 * heavy * (1 - .72 * t) - .001 * noise(p, 300, 8)) * smoothstep(.0095, .012, x) * smoothstep(.063, .059, x)
    return tint(c, brows, brow * front)


def fall(angle, tip, width, lift=.0, turn=.0, flick=.012, begin=.05):
    """One lock of hair. tip is the height of its end above the eyes, turn how many degrees it swings sideways as it falls."""
    pts, radii = [], []
    top = .042 + .098 + lift
    for t in np.linspace(begin, 1, 10):
        h = top + (tip - top) * t ** 1.5
        rise = np.clip((h - .042) / (.098 + lift), 0, 1)
        out = np.sqrt(1 - rise ** 2)                      # On the skull above its widest line, straight down below it.
        a = np.radians(angle + turn * t ** 2)
        r = np.array([.096 + lift, .115 + lift]) * out + flick * max(0, t - .55) / .45
        tuck = min(max(0, .042 - h) * .16, .030)
        pts.append(np.array([np.sin(a) * (r[0] - tuck), h, np.cos(a) * (r[1] - tuck) - .026]))
        radii.append(width * (.55 + .45 * min(1, t / .3)) * (1 if t < .42 else ((1 - t) / .58) ** .72) + .0012)
    return pts, radii


def _locks():
    """Tapering locks that tumble from the crown in layers, each ending in a point."""
    rng = np.random.default_rng(23)
    out = []
    for angle in np.arange(62, 300, 17):  # long under layer, down to the nape
        back = 1 - abs(angle - 180) / 120
        out.append(fall(angle + rng.uniform(-5, 5), -.040 - .062 * back + rng.uniform(-.014, .014), rng.uniform(.018, .023), .0, rng.uniform(-22, 22), rng.uniform(.004, .026)))
    for angle in np.arange(66, 300, 23):  # shorter top layer, lying over it
        out.append(fall(angle + rng.uniform(-8, 8), rng.uniform(-.035, .020), rng.uniform(.018, .024), .010, rng.uniform(-30, 30), rng.uniform(.012, .030)))
    for angle in np.arange(-160, 190, 40):  # loose tufts on the crown
        out.append(fall(angle + rng.uniform(-14, 14), rng.uniform(.065, .095), .017, .018, rng.uniform(-45, 45), rng.uniform(.010, .024)))
    # Fringe, parted off centre, with the brows and most of the forehead showing.
    for angle, tip, width, turn in ((-66, -.022, .019, -10), (-52, .006, .018, -16), (-38, .024, .016, -20), (-25, .040, .014, -22), (-10, .034, .012, -18), (2, .052, .011, 14),
                                    (10, .036, .013, 20), (24, .030, .015, 22), (38, .018, .017, 18), (53, .002, .018, 14), (67, -.024, .019, 8)):
        out.append(fall(angle, tip, width, .008, turn, .010))
    return out


LOCKS = _locks()


def mane(locks):
    return lambda p: hair(p, locks)


def hair(p, locks=LOCKS):
    q = p - FACE
    d = ellipsoid(q, (0, .042, -.028), (.090, .102, .106))
    d = join(.03, d, ellipsoid(q, (0, -.015, -.058), (.078, .075, .058)))
    # Clear of the face, with the hairline above the forehead.
    d = cut(.012, d, ellipsoid(q, (0, -.026, .105), (.098, .112, .115)))
    for points, radii in locks:
        lo, hi = np.min(points, 0) - .04, np.max(points, 0) + .04
        near = ((q > lo) & (q < hi)).all(1)
        if near.any():
            d[near] = join(.004, d[near], path(q[near], points, radii))
    return d + .0022 * noise(q * vec(1, .12, 1), 130, 5) + .0015 * noise(q * vec(1, .15, 1), 260, 6)


def hair_paint(p, n, c):
    q = p - FACE
    c = tint(c, "2f1c13", smoothstep(.02, -.08, q[:, 1]) * .6)
    return tint(c, "5a3b28", smoothstep(.2, .8, noise(q * vec(1, .25, 1), 60, 14)) * smoothstep(.02, .12, q[:, 1]) * .5)


def ragged(p, seed, depth, teeth):
    """Uneven, torn hem height around the body."""
    a = np.arctan2(p[:, 0], p[:, 2])
    ring = np.stack([np.sin(a), np.cos(a), np.zeros_like(a)], 1)
    return depth * noise(ring, teeth, seed) + depth * .8 * noise(ring, teeth * 3.1, seed + 1)


def folds(p, count, seed):
    a = np.arctan2(p[:, 0], p[:, 2])
    return np.sin(a * count + 2.5 * noise(p, 5, seed))


def patch(p, c, at, half, turn, color, thread="3a2a20", reach=.07):
    """A stitched-on square of other cloth, as seen from the front, back or side it faces."""
    q = p - vec(*at)
    face = 2 if abs(at[2]) >= abs(at[0]) * .45 else 0
    u, v = q[:, 2 - face], q[:, 1]
    co, si = np.cos(np.radians(turn)), np.sin(np.radians(turn))
    u, v = co * u + si * v, -si * u + co * v
    wob = .0025 * noise(p, 90, 77)
    e = np.maximum(np.abs(u) - half[0], np.abs(v) - half[1]) + wob
    near = np.abs(q[:, face]) < reach
    c = tint(c, color, smoothstep(.0012, -.0012, e) * near)
    along = np.where(np.abs(u) / half[0] > np.abs(v) / half[1], v, u)
    dash = np.mod(along, .013) < .0062
    return tint(c, thread, (np.abs(e) < .0055) * dash * near * .9)


def weave(p, c, k=.05):
    return c * (1 + k * (np.sin(p[:, 0] * 560) * np.sin((p[:, 1] + p[:, 2]) * 560))[:, None])


# Starting clothes

def cloak_shape(p):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    solid = ellipsoid(p, (0, 1.215, -.012), (.43, .245, .178))
    solid = join(.10, solid, ellipsoid(p, (0, 1.13, -.045), (.245, .34, .135)))
    solid = solid + .010 * folds(p, 11, 21) * smoothstep(1.42, 1.2, y) + .004 * noise(p, 11, 22)
    shell = np.abs(solid) - .012
    front = 1.375 - .60 * x
    back = 1.03 + .62 * x
    hem = mix(back, front, smoothstep(-.05, .045, z)) + ragged(p, 23, .012, 6)
    d = cut(.01, np.maximum(shell, (hem - y) * .7), throat(p))
    return np.maximum(d, x - .40 + .012 * noise(p, 30, 24))


def throat(p):
    """The V where the cloak parts below the chin."""
    return cone(p, (0, 1.50, .13), (0, 1.375, .175), .115, .030)


def hood(p):
    """The hood, down, lying in folds round the neck and meeting at the tie."""
    q = rotate(p, (0, 1.418, -.018), x=24)
    a = np.arctan2(q[:, 0], q[:, 2])
    behind = smoothstep(.9, 2.6, np.abs(a))
    wide = np.hypot(q[:, 0] / 1.12, q[:, 2])
    d = np.hypot(wide - .112 - .018 * behind, q[:, 1]) - .024 - .014 * behind
    d = join(.022, d, np.hypot(wide - .150 - .02 * behind, q[:, 1] + .024) - .022 - .012 * behind)
    d = d + .005 * np.sin(a * 6 + 3 * noise(p, 8, 31))
    bag = np.abs(ellipsoid(p, (0, 1.385, -.120), (.150, .085, .085))) - .012
    bag = np.maximum(bag, p[:, 1] - 1.42 - .5 * np.abs(p[:, 0]))
    return cut(.02, join(.025, d, bag), throat(p)) + .003 * noise(p, 20, 32)


def tie(p):
    d = ellipsoid(p, (0, 1.372, .132), (.024, .018, .017))
    d = np.minimum(d, path(p, [(.0, 1.372, .135), (.022, 1.335, .143), (.030, 1.29, .142)], [.008, .007, .005]))
    return np.minimum(d, path(p, [(.0, 1.372, .135), (-.016, 1.33, .146), (-.020, 1.30, .145)], [.008, .007, .005]))


def cloak_paint(p, n, c):
    c = tint(c, "3d4424", .30 + .35 * noise(p, 6, 40))
    c = tint(c, "33381f", smoothstep(1.2, 1.02, p[:, 1]) * .5)
    return weave(p, c, .035)


def tunic_body(p):
    y = p[:, 1]
    d = ellipsoid(p, (0, 1.2, .0), (.182, .235, .112))
    d = join(.12, d, ellipsoid(p, (0, 1.03, .008), (.158, .15, .118)))  # blouses over the belt
    d = cut(.05, d, torus(p - vec(0, .952, 0), .20, .035, .8))
    flare = (np.hypot(p[:, 0], p[:, 2] / .76) - (.150 + .20 * np.clip(.95 - y, 0, .5) + .010 * folds(p, 9, 51) * smoothstep(.95, .75, y))) * .8
    d = join(.03, d, np.maximum(flare, np.maximum(y - .97, .84 - y)))
    shell = np.maximum(np.maximum(np.abs(flare) - .010, y - .95), (.655 + ragged(p, 53, .016, 5.5) - y) * .75)
    d = join(.012, d, shell)
    # Collar: a slit down the front, held by a lace.
    neck = cone(p, (0, 1.47, .02), (0, 1.375, .07), .085, .055)
    d = cut(.012, d, neck)
    d = cut(.006, d, cone(p, (0, 1.38, .14), (0, 1.285, .14), .024, .004))
    return d + .003 * noise(p, 16, 54) + .0035 * np.sin(p[:, 0] * 90 + 5 * noise(p, 7, 55)) * smoothstep(.08, .0, np.abs(y - .99))


def sleeves(p):
    q = mirror(p)
    x = q[:, 0]
    d = cone(q, (.12, ARM_Y - .015, 0), (ELBOW, ARM_Y - .006, 0), .080, .066)
    d = join(.04, d, cone(q, (ELBOW, ARM_Y - .006, 0), (.80, ARM_Y - .014, 0), .064, .088))
    d = d + .006 * np.sin(x * 62 + 4 * noise(p, 8, 61)) * smoothstep(.10, .03, np.abs(x - ELBOW)) + .004 * noise(p, 14, 63)
    d = np.maximum(d, -(np.maximum(cone(q, (.62, ARM_Y - .012, 0), (.86, ARM_Y - .016, 0), .058, .084), .64 - x)))
    a = np.arctan2(p[:, 1] - ARM_Y, p[:, 2])
    ring = np.stack([np.sin(a), np.cos(a), np.sign(p[:, 0])], 1)
    return np.maximum(d, x - .765 - .020 * noise(ring, 4, 62) - .014 * noise(ring, 9, 64))


def tunic_paint(p, n, c):
    c = tint(c, "7d6644", smoothstep(.80, .64, p[:, 1]) * .55 + .25 * noise(p, 5, 70))
    c = patch(p, c, (-.065, 1.115, .11), (.036, .038), 2, "93492c")
    c = patch(p, c, (.098, 1.165, .10), (.030, .042), 14, "8b6a68")
    c = patch(p, c, (-.125, .80, .10), (.030, .055), -4, "5d6462")
    c = patch(p, c, (.64, ARM_Y, .08), (.052, .030), 0, "615c44")
    lace = np.minimum(np.abs(np.abs(p[:, 0]) - .30 * np.abs(np.mod(p[:, 1], .034) - .017)), 1)
    c = tint(c, "4a3626", (lace < .0035) * (np.abs(p[:, 0]) < .022) * (p[:, 1] > 1.255) * (p[:, 1] < 1.36) * (p[:, 2] > .05))
    return weave(p, c)


def rope_belt(p):
    a = np.arctan2(p[:, 0], p[:, 2])
    out = []
    for lift, seed in ((.012, 0), (-.011, 2)):
        y = .952 + lift + .006 * np.sin(a * 2 + seed)
        r = np.hypot(p[:, 0], p[:, 2] / .77) - .163
        out.append(np.hypot(r * .85, p[:, 1] - y) - .0125 + .003 * np.sin(a * 46 + 2 * np.arctan2(p[:, 1] - y, r)))
    knot = ellipsoid(p, (.048, .952, .130), (.022, .027, .018))
    ends = np.minimum(path(p, [(.044, .945, .138), (.050, .84, .158), (.048, .765, .172)], [.0105, .0095, .0095]),
                      path(p, [(.056, .945, .136), (.074, .82, .157), (.078, .735, .173)], [.0105, .0095, .0095]))
    return np.minimum(join(.01, np.minimum(*out), knot), ends + .0022 * np.sin(p[:, 1] * 330))


def trousers(p):
    q = mirror(p)
    d = join(.05, ellipsoid(p, (0, .85, 0), (.140, .10, .100)), cone(q, (.078, .84, 0), (LEG_X, .54, .005), .092, .094))
    d = join(.05, d, cone(q, (LEG_X, .54, .005), (LEG_X + .002, .345, -.006), .094, .084))
    folds_ = np.sin(np.arctan2(q[:, 0] - LEG_X, p[:, 2]) * 9 + 2 * noise(p, 6, 81))
    d = d + .007 * folds_ * smoothstep(.42, .31, p[:, 1]) + .004 * np.sin(p[:, 1] * 60 + 5 * noise(p, 7, 83)) + .004 * noise(p, 15, 82)
    d = np.maximum(d, np.maximum(.300 - p[:, 1], p[:, 1] - .73))  # Nothing where the tunic hides it, or it would poke through.
    cuff = np.hypot(q[:, 0] - LEG_X, p[:, 2] + .012) - .060 - .003 * folds_
    cuff = np.maximum(np.maximum(cuff, p[:, 1] - .315), .245 + .010 * noise(p, 45, 84) - p[:, 1])
    return join(.018, d, cuff)


def trouser_paint(p, n, c):
    c = tint(c, "4d2c18", .28 + .3 * noise(p, 7, 85))
    c = patch(p, c, (-.115, .575, .09), (.032, .040), 2, "6a5a50")
    c = patch(p, c, (.125, .53, .09), (.036, .040), -3, "6a5a50")
    return weave(p, c, .04)


def ankles(p):
    q = mirror(p)
    d = join(.03, cone(q, (LEG_X, .36, -.012), (LEG_X, .11, -.022), .045, .032), ellipsoid(q, (LEG_X, .055, .03), (.036, .04, .10)))
    d = join(.012, d, ellipsoid(q, (LEG_X + .03, .105, -.018), (.012, .016, .014)))
    for i in range(5):
        x = LEG_X - .034 + i * .0165
        d = join(.005, d, ellipsoid(q, (x, .030 - .001 * i, .158 - .0022 * i * i), (.0125 if i == 0 else .0088, .0135, .023)))
    return np.maximum(d, .016 - p[:, 1])


def shoes(p):
    q = mirror(p)
    x, y, z = q[:, 0] - LEG_X, p[:, 1], p[:, 2]
    foot = ellipsoid(q, (LEG_X, .040, -.035), (.050, .066, .066))
    foot = join(.05, foot, ellipsoid(q, (LEG_X + .002, .036, .072), (.056, .052, .096)))
    upper = np.maximum(foot, .012 - y)
    upper = cut(.010, upper, cone(q, (LEG_X, .16, -.034), (LEG_X, .085, -.020), .062, .036))  # opening for the ankle
    upper = np.maximum(upper, z - .138 + .3 * np.abs(x))                                        # open toe
    upper = upper + .003 * np.sin(z * 120 + 2 * noise(p, 12, 91)) * smoothstep(.02, .06, z)
    outline_ = join(.05, np.hypot(x, (z + .038)) - .054, np.hypot(x / .82, (z - .095) / 1.35) - .070)
    sole = np.maximum(outline_, np.abs(y - .012) - .012) * .8
    return np.minimum(upper, sole)


def hands(p):
    q = mirror(p)
    d = cone(q, (.52, ARM_Y, 0), (.66, ARM_Y, 0), .043, .040)
    d = join(.03, d, cone(q, (.66, ARM_Y, 0), (WRIST + .01, ARM_Y, 0), .040, .029))
    # Closed in a fist around whatever is held; a grip runs front to back.
    d = join(.03, d, ellipsoid(q, (HAND + .032, ARM_Y - .014, 0), (.062, .036, .05)))
    for i in range(4):
        z = -.036 + i * .024
        out = .957 - abs(i - 1.4) * .006
        d = join(.007, d, path(q, [(.875, ARM_Y + .006, z), (out, ARM_Y - .012, z), (out - .002, ARM_Y - .06, z), (.905, ARM_Y - .085, z)], [.0145, .0148, .0142, .013]))
    return join(.012, d, path(q, [(.8, ARM_Y - .02, .03), (.86, ARM_Y - .05, .052), (.905, ARM_Y - .088, .036)], [.018, .016, .013]))


# Armor. Every outfit keeps something of his green cloak, so he is still the same man.

def torso_form(p, grow=0.0):
    d = ellipsoid(p, (0, 1.2, .0), (.172, .225, .110))
    d = join(.12, d, ellipsoid(p, (0, 1.02, .006), (.142, .17, .106)))
    return cut(.02, d, cone(p, (0, 1.50, .02), (0, 1.40, .03), .078, .068)) - grow


def skirt_form(p, hem, seed, flare=.17, pleats=8):
    y = p[:, 1]
    r = (np.hypot(p[:, 0], p[:, 2] / .77) - (.146 + flare * np.clip(.96 - y, 0, .5) + .007 * folds(p, pleats, seed) * smoothstep(.95, .75, y))) * .8
    body = np.maximum(r, np.maximum(y - .99, .85 - y))
    return join(.012, body, np.maximum(np.maximum(np.abs(r) - .011, y - .95), (hem - y) * .8))


def arm_form(p, end, r0=.072, r1=.050, r2=.044):
    q = mirror(p)
    d = join(.03, cone(q, (.12, ARM_Y - .012, 0), (ELBOW, ARM_Y, 0), r0, r1), cone(q, (ELBOW, ARM_Y, 0), (.66, ARM_Y, 0), r1, r2))
    return np.maximum(d, q[:, 0] - end)


def quilt(p, size=.045, deep=.006):
    """Diamond stitching."""
    a = np.arctan2(p[:, 0], p[:, 2]) * .15
    u, v = (a + p[:, 1]) / size, (a - p[:, 1]) / size
    line = np.minimum(np.abs(u - np.round(u)), np.abs(v - np.round(v)))
    return deep * smoothstep(.16, .0, line)


def jacket(p):
    # Only what shows under a breastplate: the skirt and the shoulders.
    d = join(.03, np.maximum(torso_form(p, .002), 1.03 - p[:, 1]) + .012 * smoothstep(1.34, 1.30, p[:, 1]), skirt_form(p, .70 + ragged(p, 101, .004, 5), 102))
    return d + quilt(p)


def jacket_sleeves(p):
    x = np.abs(p[:, 0])
    return arm_form(p, .66) + .005 * smoothstep(.22, .0, np.abs(np.mod(x, .045) / .045 - .5))


def cuirass(p):
    y = p[:, 1]
    form = torso_form(p, .030)
    d = np.maximum(np.abs(form) - .008, np.maximum(.985 + .02 * np.cos(p[:, 0] * 14) - y, y - 1.37))
    hole = cone(mirror(p), (.150, 1.315, 0), (.36, 1.33, 0), .088, .105)
    d = cut(.008, d, hole)
    seam = smoothstep(.007, .003, np.abs(np.abs(p[:, 0]) - .085 - .10 * np.clip(y - 1.1, 0, 1)))
    return d + .004 * seam + .002 * noise(p, 26, 103)


def cuirass_straps(p):
    y = p[:, 1]
    form = torso_form(p, .042)
    d = np.full(len(p), 9, F)
    for at in (1.05, 1.15):
        d = np.minimum(d, np.maximum(np.abs(form) - .006, np.abs(y - at) - .012))
    d = cut(.004, d, cone(mirror(p), (.150, 1.315, 0), (.36, 1.33, 0), .088, .105))
    q = p - vec(.03, 0, .13)
    for at in (1.05, 1.15):
        d = np.minimum(d, np.abs(box(q - vec(0, at, .008), (.017, .019, .010), .004)) - .0035)
    return d


def shoulder(p, lames, size, metal=False):
    """Overlapping shoulder plates, the top one largest."""
    q = mirror(p)
    d = np.full(len(p), 9, F)
    for i in range(lames):
        x = .235 + i * .048
        k = 1 - .13 * i
        cap_ = ellipsoid(q, (x - .012, ARM_Y - .012, -.002), (.092 * k * size, .100 * k * size, .102 * k * size))
        shell = np.abs(cap_) - .0065
        shell = np.maximum(shell, .178 + i * .052 - q[:, 0])
        d = np.minimum(d, np.maximum(shell, ARM_Y - .040 - q[:, 1]))
        if metal:
            rim = np.maximum(np.abs(cap_) - .011, np.abs(q[:, 1] - ARM_Y + .036) - .007)
            d = np.minimum(d, np.maximum(rim, .178 + i * .052 - q[:, 0]))
    return d


def bracer(p, r=.050, flare=.0):
    q = mirror(p)
    d = cone(q, (.585, ARM_Y, 0), (.775, ARM_Y, 0), r + flare, r * .82)
    d = np.maximum(d, np.maximum(.585 - q[:, 0], q[:, 0] - .775))
    band = np.minimum(np.abs(q[:, 0] - .615), np.abs(q[:, 0] - .745)) - .010
    return np.minimum(d, np.maximum(d - .005, band))


def hose(p):
    q = mirror(p)
    d = join(.05, ellipsoid(p, (0, .85, 0), (.135, .10, .098)), cone(q, (.076, .84, 0), (LEG_X, .51, .008), .086, .063))
    d = join(.03, d, cone(q, (LEG_X, .51, .008), (LEG_X, .33, -.008), .063, .056))
    return np.maximum(d + .005 * np.sin(p[:, 1] * 70 + 5 * noise(p, 7, 104)) * smoothstep(.62, .5, p[:, 1]) + .003 * noise(p, 18, 105), np.maximum(.33 - p[:, 1], p[:, 1] - .77))


def tall_boots(p):
    q = mirror(p)
    d = cone(q, (LEG_X, .43, -.004), (LEG_X, .12, -.022), .076, .056)
    d = np.maximum(d, q[:, 1] - .43)
    d = join(.05, d, ellipsoid(q, (LEG_X, .06, -.035), (.055, .066, .066)))
    d = join(.05, d, ellipsoid(q, (LEG_X + .003, .044, .092), (.060, .052, .112)))
    d = d + .005 * np.sin(p[:, 1] * 62 + 4 * noise(p, 8, 106)) * smoothstep(.07, .14, p[:, 1])
    d = np.maximum(d, .004 - p[:, 1])
    cuff = np.maximum(cone(q, (LEG_X, .43, -.004), (LEG_X, .36, -.006), .086, .080), np.abs(p[:, 1] - .40) - .034)
    sole = np.maximum(np.maximum(d - .008, p[:, 1] - .024), .001 - p[:, 1])
    return np.minimum(np.minimum(d, cuff), sole)


def wide_belt(p):
    r = (np.hypot(p[:, 0], p[:, 2] / .77) - .164) * .88
    d = np.maximum(np.abs(r) - .010, np.abs(p[:, 1] - .955) - .024)
    tail = box(rotate(p, (.055, .87, .152), x=-8), (.016, .075, .006), .003)
    return np.minimum(d, tail)


def buckle(p):
    q = p - vec(0, .955, .136)
    return np.minimum(np.abs(box(q, (.030, .031, .012), .006)) - .005, path(q, [(0, -.02, .012), (0, .022, .012)], [.004, .004]))


# Mail: rows of little rings

def rings(p, size=.017):
    a = np.arctan2(p[:, 0], p[:, 2]) * .16
    limb = smoothstep(.20, .26, np.abs(p[:, 0]))
    u = mix(a, np.arctan2(p[:, 1] - ARM_Y, p[:, 2]) * .06, limb) / size
    v = mix(p[:, 1], p[:, 0], limb) / (size * .8)
    row = np.round(v)
    r = np.hypot(u + .5 * np.mod(row, 2) - np.round(u + .5 * np.mod(row, 2)), (v - row) * .9)
    return smoothstep(.20, .06, np.abs(r - .36))


def hauberk(p):
    d = join(.03, torso_form(p, .008), skirt_form(p, .63 + ragged(p, 111, .008, 9), 112, .15, 7))
    d = join(.04, d, arm_form(p, .60, .078, .060, .060) - .002)
    return d - .0028 * rings(p)


def coif(p):
    q = rotate(p, (0, 1.418, -.018), x=20)
    wide = np.hypot(q[:, 0] / 1.12, q[:, 2])
    a = np.arctan2(q[:, 0], q[:, 2])
    d = join(.03, np.hypot(wide - .108, q[:, 1]) - .030, np.hypot(wide - .150, q[:, 1] + .030) - .026)
    return d + .004 * np.sin(a * 7 + 3 * noise(p, 7, 113)) - .0025 * rings(p, .016)


def mail_paint(p, n, c):
    return c * (.45 + .75 * rings(p))[:, None]


def surcoat(p):
    x, y = np.abs(p[:, 0]), p[:, 1]
    upper = np.abs(torso_form(p, .038)) - .009
    r = (np.hypot(p[:, 0], p[:, 2] / .77) - (.184 + .19 * np.clip(.95 - y, 0, .5) + .010 * folds(p, 6, 114) * smoothstep(.95, .7, y))) * .8
    d = join(.02, np.maximum(upper, .93 - y), np.maximum(np.abs(r) - .009, y - .96))
    half = .105 + .035 * smoothstep(.95, .6, y)
    d = np.maximum(d, x - half - .003 * noise(p, 40, 115))
    d = np.maximum(d, (.565 + ragged(p, 116, .010, 9) - y) * .8)
    return np.maximum(d, y - 1.40)


def surcoat_paint(p, n, c):
    x, y = np.abs(p[:, 0]), p[:, 1]
    half = .105 + .035 * smoothstep(.95, .6, y)
    c = tint(c, "9a7b3c", smoothstep(.0025, .001, np.abs(x - half + .014) - .0045))
    # A closed eye under a crescent: the dreaming man's own badge.
    q = p - vec(0, 1.17, 0)
    arc = np.abs(np.hypot(q[:, 0], q[:, 1] - .035) - .055) - .0055
    eye = np.maximum(arc, q[:, 1] - .012)
    for i in (-2, -1, 0, 1, 2):
        g = np.radians(i * 24)
        u, v = q[:, 0] * np.cos(g) + (q[:, 1] - .035) * np.sin(g), -q[:, 0] * np.sin(g) + (q[:, 1] - .035) * np.cos(g)
        eye = np.minimum(eye, np.maximum(np.abs(u) - .003, np.abs(v + .070) - .012))
    c = tint(c, "c2a052", smoothstep(.0012, -.0008, eye) * (p[:, 2] > 0))
    return weave(p, c, .05)


# Plate

def breastplate(p):
    x, y = p[:, 0], p[:, 1]
    form = torso_form(p, .034) - .022 * smoothstep(.05, .0, np.abs(x)) * (p[:, 2] > 0) * smoothstep(1.0, 1.15, y) * smoothstep(1.38, 1.2, y)
    d = np.maximum(np.abs(form) - .008, np.maximum(.985 - y, y - 1.385))
    d = cut(.006, d, cone(mirror(p), (.155, 1.32, 0), (.36, 1.33, 0), .080, .10))
    edge = np.maximum(np.abs(form) - .013, np.minimum(np.abs(y - .995) - .009, np.abs(y - 1.375) - .009))
    return np.minimum(d, cut(.006, edge, cone(mirror(p), (.155, 1.32, 0), (.36, 1.33, 0), .080, .10)))


def gorget(p):
    q = rotate(p, (0, 1.415, -.01), x=12)
    r = np.hypot(q[:, 0] / 1.08, q[:, 2])
    d = np.abs(r - .100 - .35 * np.clip(.015 - q[:, 1], 0, .1)) - .007
    d = np.maximum(d * .92, np.abs(q[:, 1]) - .038)
    return np.minimum(d, np.hypot(r - .100, q[:, 1] - .036) - .011)


def fauld(p):
    y = p[:, 1]
    d = np.full(len(p), 9, F)
    for i in range(4):
        top = .985 - i * .050
        r = (np.hypot(p[:, 0], p[:, 2] / .78) - (.158 + .013 * i + .16 * np.clip(top - y, 0, .1))) * .9
        d = np.minimum(d, np.maximum(np.abs(r) - .007, np.maximum(y - top, top - .062 - y)))
    return d


def arm_plates(p):
    q = mirror(p)
    x = q[:, 0]
    upper = np.maximum(np.abs(cone(q, (.33, ARM_Y, 0), (.44, ARM_Y, 0), .066, .060)) - .007, np.maximum(.33 - x, x - .435))
    elbow = np.maximum(np.abs(ellipsoid(q, (ELBOW + .005, ARM_Y, -.012), (.052, .070, .074))) - .008, q[:, 2] - .040)
    lower = bracer(p, .055, .010)
    cuff = np.maximum(np.abs(cone(q, (.745, ARM_Y, 0), (.80, ARM_Y, 0), .046, .064)) - .006, np.maximum(.745 - x, x - .805))
    back = np.maximum(ellipsoid(q, (HAND + .030, ARM_Y + .018, 0), (.060, .030, .054)), ARM_Y + .006 - q[:, 1])
    return np.min([upper, elbow, lower, cuff, back], 0)


def leg_plates(p):
    q = mirror(p)
    y = p[:, 1]
    thigh = np.maximum(np.abs(cone(q, (.090, .80, .004), (LEG_X, .54, .012), .098, .078)) - .007, np.maximum(y - .74, .565 - y))
    thigh = np.maximum(thigh, -.03 - p[:, 2])
    knee = np.maximum(np.abs(ellipsoid(q, (LEG_X, KNEE_Y + .005, .020), (.072, .064, .075))) - .008, -.01 - p[:, 2])
    knee = join(.015, knee, ellipsoid(q, (LEG_X, KNEE_Y + .005, .094), (.012, .040, .012)))
    shin = cone(q, (LEG_X, .45, .000), (LEG_X, .13, -.018), .072, .056) - .010 * smoothstep(.03, .0, np.abs(q[:, 0] - LEG_X)) * (p[:, 2] > 0)
    shin = np.maximum(shin, np.maximum(y - .455, .115 - y))
    foot = join(.05, ellipsoid(q, (LEG_X, .06, -.035), (.057, .068, .068)), ellipsoid(q, (LEG_X + .003, .044, .098), (.062, .054, .122)))
    foot = foot - .0045 * smoothstep(.6, .95, np.mod(p[:, 2] / .036, 1)) * smoothstep(.01, .04, p[:, 2])
    return np.min([thigh, knee, shin, np.maximum(foot, .003 - y)], 0)


def back_cape(p):
    y, z = p[:, 1], p[:, 2]
    x = np.abs(p[:, 0])
    sheet = z + .150 + .10 * np.clip(1.32 - y, 0, 1) + .016 * np.sin(p[:, 0] * 48 + 2 * noise(p, 4, 121)) * smoothstep(1.32, .9, y) - .9 * x ** 2
    d = np.abs(sheet) * .85 - .009
    d = np.maximum(d, x - .150 - .16 * np.clip(1.36 - y, 0, .5))
    hem = .56 + .016 * noise(p * vec(1, 0, 0), 16, 122) + .012 * noise(p * vec(1, 0, 0), 48, 123)
    d = np.maximum(d, np.maximum(y - 1.36, (hem - y) * .8))
    return d


def hang(p):
    """A cape follows the shoulders at the top and the hips lower down."""
    return chain(-p[:, 1], [("chest", 0, 0), ("spine", -1.08, .14), ("hips", -.88, .14)])


def steel(h, amount=.12, **k):
    return paint(h, wear=.9, dirt=.75, blotch=.16, extra=lambda p, n, c: tint(c, "6b4128", amount * 2 * smoothstep(.1, .8, noise(p, 19, 7))), **k)


def grained(p, n, c):
    return c * (1 + .10 * noise(p, 130, 125))[:, None]


def skin(extra=None):
    return paint("b9835c", wear=.18, dirt=.5, blotch=.04, extra=extra)


def mail_bones(p):
    """Arms beyond the shoulder, skirt below the belt."""
    on = smoothstep(.13, .22, np.abs(p[:, 0])) * (p[:, 1] > 1.12)
    return add(scale(skirt(p), 1 - on), scale(arms(p), on))


def neck_bones(p):
    return chain(p[:, 1], [("chest", 0, 0), ("head", NECK_Y + .035, .045)])


# The body always shows. Outfits are whole sets of clothes, one worn at a time (see scripts/hero_gear.gd).
# Each layer: parts, light faces, texture size.
LAYERS = {
    "Body": ([
        Part(head_skin, skin(face_paint), neck_bones, .75),
        Part(hair, paint("3b261b", wear=.7, dirt=.65, blotch=.10, extra=hair_paint), rigid("head"), .75),
        Part(hands, skin(), arms, .75),
    ], 9000, 2048),
    "Outfit_rags": ([
        Part(cloak_shape, paint("4c5333", wear=.45, dirt=.6, blotch=.08, extra=cloak_paint), cape),
        Part(hood, paint("545b38", wear=.45, dirt=.7, blotch=.08, extra=cloak_paint), rigid("chest")),
        Part(tie, paint("4c4a2a", wear=.5), rigid("chest")),
        Part(tunic_body, paint("a28b62", wear=.3, dirt=.55, blotch=.07, extra=tunic_paint), skirt),
        Part(sleeves, paint("a28b62", wear=.3, dirt=.55, blotch=.07, extra=tunic_paint), arms),
        Part(rope_belt, paint("6b4a2c", wear=.7, dirt=.8), skirt),
        Part(trousers, paint("69412a", wear=.35, dirt=.6, blotch=.09, extra=trouser_paint), legs),
        Part(ankles, skin(), legs, .75),
        Part(shoes, paint("5b4430", wear=.6, dirt=.6, blotch=.12), legs, .7),
    ], 11000, 1024),
    "Outfit_leather": ([
        Part(jacket, paint("86704c", wear=.4, dirt=.7, blotch=.08, extra=lambda p, n, c: weave(p, c)), skirt),
        Part(jacket_sleeves, paint("86704c", wear=.4, dirt=.7, blotch=.08, extra=lambda p, n, c: weave(p, c)), arms),
        Part(cuirass, paint("6a3f22", wear=.8, dirt=.7, blotch=.15, extra=grained), torso, .6),
        Part(cuirass_straps, paint("3f2716", wear=.8, dirt=.6), torso, .6),
        Part(lambda p: shoulder(p, 2, 1.0), paint("6a3f22", wear=.9, dirt=.7, blotch=.15, extra=grained), arms, .6),
        Part(bracer, paint("5a351d", wear=.9, dirt=.7, blotch=.15, extra=grained), arms, .6),
        Part(hood, paint("545b38", wear=.45, dirt=.7, blotch=.08, extra=cloak_paint), rigid("chest")),
        Part(wide_belt, paint("3f2716", wear=.8, dirt=.6), skirt, .6),
        Part(buckle, steel("8d7a4a"), skirt, .5, .5),
        Part(hose, paint("4c3c2e", wear=.35, dirt=.6, extra=lambda p, n, c: weave(p, c, .04)), legs),
        Part(tall_boots, paint("4f3220", wear=.8, dirt=.6, blotch=.18, extra=grained), legs, .6),
    ], 12000, 1024),
    "Outfit_chain": ([
        Part(hauberk, paint("8b8d90", wear=.5, dirt=.8, blotch=.12, extra=mail_paint), mail_bones, .5, .5),
        Part(coif, paint("8b8d90", wear=.5, dirt=.8, blotch=.12, extra=mail_paint), rigid("chest"), .5, .5),
        Part(surcoat, paint("4c5333", wear=.45, dirt=.6, blotch=.08, extra=surcoat_paint), skirt),
        Part(wide_belt, paint("4a2d19", wear=.8, dirt=.6), skirt, .6),
        Part(buckle, steel("9a8450"), skirt, .5, .5),
        Part(bracer, steel("85878a"), arms, .45, .5),
        Part(jacket_sleeves, paint("6d5a3e", wear=.4, dirt=.7), arms),
        Part(hose, paint("453a30", wear=.35, dirt=.6, extra=lambda p, n, c: weave(p, c, .04)), legs),
        Part(tall_boots, paint("46301f", wear=.8, dirt=.6, blotch=.18, extra=grained), legs, .6),
    ], 12000, 1024),
    "Outfit_plate": ([
        Part(breastplate, steel("979a9e"), torso, .38, .55),
        Part(gorget, steel("979a9e"), rigid("chest"), .38, .55),
        Part(fauld, steel("8d9094"), skirt, .4, .55),
        Part(lambda p: shoulder(p, 3, 1.22, True), steel("979a9e"), arms, .38, .55),
        Part(arm_plates, steel("8d9094"), arms, .4, .55),
        Part(leg_plates, steel("8d9094"), legs, .4, .55),
        Part(jacket, paint("3d3730", wear=.4, dirt=.7), skirt),
        Part(jacket_sleeves, paint("3d3730", wear=.4, dirt=.7), arms),
        Part(hose, paint("35302b", wear=.35, dirt=.6), legs),
        Part(wide_belt, paint("4a2d19", wear=.8, dirt=.6), skirt, .6),
        Part(buckle, steel("b08f45"), skirt, .45, .6),
        Part(back_cape, paint("4c5333", wear=.45, dirt=.6, blotch=.08, extra=cloak_paint), hang),
    ], 14000, 1024),
}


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


STOOP = {"spine": 3.0, "chest": 3.0, "head": -7.0}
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


def toward(rest, q, t):
    """Quaternions part of the way from rest."""
    rest = np.array(rest, np.float64)
    q = np.where((q @ rest)[:, None] < 0, -q, q)
    out = mix(rest, q, t)
    return out / np.sqrt((out ** 2).sum(1, keepdims=True))


def sculpt(parts, faces, size, quick, top=1.90, face_from=None, back=-.40):
    s = mesh.Sculpture(parts, (-1.02, -.02, back), (1.02, top, .36))
    v, f, uv = mesh.simplify(*s.surface(.012 if quick else .0055), faces // 2 if quick else faces, face_from)
    n, t, images = s.bake(v, f, uv, size // 4 if quick else size)
    _, which = s._map("field", v)
    s.pool.shutdown()
    weights = {}
    for i, part in enumerate(parts):
        m = which == i
        if m.any():
            for bone, w in part.bones(v[m]).items():
                weights.setdefault(bone, np.zeros(len(v)))[m] += w
    return (v, f, uv, n, t), images, s.glowing(which[f]), weights


def prepare(name, quick, layers=None):
    """Sculpts one layer and saves it for build()."""
    made = sculpt(*(layers or LAYERS)[name][:3], quick, *(layers or LAYERS)[name][3:])
    os.makedirs(CACHE, exist_ok=True)
    with open(os.path.join(CACHE, name + ".pickle"), "wb") as file:
        pickle.dump(made, file)
    print(name, len(made[0][1]), "faces")


ROGUE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "source", "Rogue.glb")


def build(path, layers=LAYERS, moves=None, stoop=STOOP, size=1.0, stride=1.0, source=ROGUE, instead=None, shine=0.0):
    """Writes a character: the rig, the sculpted layers and the animations, or only those named in moves.
    A stride below 1 calms the marching walk of the original.
    instead: {name: (other animation, how many times slower)}, to put another animation under that name."""
    source = Glb(os.path.join(ASSETS, source))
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

    old_joints = source.json["skins"][0]["joints"]
    joints = [index[j] for j in old_joints]
    out.json["meshes"] = []
    for name in layers:
        with open(os.path.join(CACHE, name + ".pickle"), "rb") as file:
            geometry, images, lit, weights = pickle.load(file)
        table = np.zeros((len(geometry[0]), len(joints)))
        for bone, w in weights.items():
            table[:, joints.index(index[ids[bone]])] = w
        order = np.argsort(-table, 1)[:, :4]
        top = np.take_along_axis(table, order, 1)
        top /= top.sum(1, keepdims=True)
        out.json["meshes"].append(mesh.write(out, name, geometry, images, lit, (order, top), shine))

    # Godot only makes a node for a bone if something hangs from it, and the game puts weapons there.
    for hand in ("handslot.l", "handslot.r"):
        out.json["nodes"].append({"name": "Grip." + hand[-1]})
        out.json["nodes"][index[ids[hand]]]["children"] = [len(out.json["nodes"]) - 1]

    # Skin
    rig = out.json["nodes"][index[ids["Rig"]]]
    for i, name in enumerate(layers):
        out.json["nodes"].append({"name": name, "mesh": i, "skin": 0})
        rig["children"] = rig.get("children", []) + [len(out.json["nodes"]) - 1]
    roots = set(range(len(out.json["nodes"]))) - {c for n in out.json["nodes"] for c in n.get("children", [])}
    out.json["scenes"] = [{"nodes": sorted(roots)}]
    world = global_matrices(out.json["nodes"])
    inv = np.stack([np.linalg.inv(world[j]).T.ravel() for j in joints])
    out.json["skins"] = [{"joints": joints, "inverseBindMatrices": out.add(inv, "MAT4")}]
    if size != 1:
        rig["scale"] = [size] * 3

    # Animations, on the bones that matter
    done, animations = {}, []
    names = {i: n.get("name") for i, n in enumerate(nodes)}
    found = {a["name"]: a for a in source.json["animations"]}
    for title in found:
        if moves and title not in moves:
            continue
        other, slower = (instead or {}).get(title, (title, 1))
        a = found[other]
        channels, samplers = [], []
        lying = any(k in a["name"] for k in ("Death", "Lie", "Dodge", "Jump", "Floor", "Spawn"))
        for ch in a["channels"]:
            node, kind = ch["target"]["node"], ch["target"]["path"]
            name = names[node]
            if node not in index or "IK" in name or "control" in name or kind == "scale":
                continue
            smp = a["samplers"][ch["sampler"]]
            time = (smp["input"], slower)
            if time not in done:
                done[time] = out.add(source.read(smp["input"]) * slower, "SCALAR")
            values = source.read(smp["output"]).astype(np.float64)
            if kind == "translation":
                values = move(name, values)
                if np.abs(values - new[name]).max() < 1e-4:
                    continue
            elif name in stoop and not lying:
                values = lean(values, stoop[name])
            elif name.startswith("upperarm") and a["name"].split("_")[0] in ("Idle", "Unarmed", "Running", "Walking", "Hit", "1H", "Interact", "PickUp"):
                if name.endswith("l") or not "Attack" in a["name"]:
                    values = swing_in(values, -ARMS_IN if name.endswith("l") else ARMS_IN)
            if stride < 1 and a["name"].split("_")[0] in ("Walking", "Running"):
                if kind == "translation":
                    values = mix(new[name], values, stride)
                elif name.split(".")[0] in ("upperleg", "lowerleg", "foot", "hips"):
                    values = toward(nodes[node].get("rotation", [0, 0, 0, 1]), values, stride)
            samplers.append({"input": done[time], "output": out.add(values, "VEC3" if kind == "translation" else "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": index[node], "path": kind}})
        animations.append({"name": title, "channels": channels, "samplers": samplers})
    out.json["animations"] = animations
    out.save(path)


if __name__ == "__main__":
    asked = [a for a in sys.argv[1:] if a in LAYERS]
    for layer in asked or ([] if "assemble" in sys.argv else LAYERS):
        prepare(layer, "quick" in sys.argv)
    if all(os.path.exists(os.path.join(CACHE, layer + ".pickle")) for layer in LAYERS):
        build(os.path.join(ASSETS, "dreamer.glb"))
