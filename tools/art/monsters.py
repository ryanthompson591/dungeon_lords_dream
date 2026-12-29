"""Sculpts what waits in the dungeon: skeletons in their many ranks, a ghoul, a burster and the four bosses.

They share the Dreamer's proportions and use the animations of the KayKit skeletons (CC0).
Run: python monsters.py [quick] [names... | assemble]
"""
import os
import sys

import hero
from hero import *
from villagers import (belt_bags, cloth, fit, fur, fur_paint, gown, hood_up, leather, long_skirt, robe_bones, shawl, sloped, stars, wide_sleeves)

MOVES = {"Idle", "Idle_B", "Idle_Combat", "Walking_A", "Walking_Backwards", "Walking_D_Skeletons", "Running_A", "Running_C", "1H_Melee_Attack_Chop",
         "1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Jump_Chop", "2H_Melee_Attack_Chop", "2H_Melee_Attack_Slice", "2H_Melee_Attack_Spin",
         "Block", "Block_Hit", "Blocking", "Block_Attack", "Hit_A", "Hit_B", "Jump_Start", "Jump_Idle", "Jump_Land", "Spellcast_Shoot", "Spellcast_Raise", "Spellcast_Summon",
         "Spellcast_Long", "Spellcasting", "Taunt", "Taunt_Longer", "Cheer", "Unarmed_Melee_Attack_Punch_A", "Death_C_Skeletons", "Death_C_Pose", "Death_C_Skeletons_Resurrect", "Death_A", "Death_A_Pose",
         "Lie_StandUp", "Skeletons_Awaken_Floor", "Skeletons_Awaken_Standing", "Skeletons_Inactive_Floor_Pose", "Skeleton_Inactive_Standing_Pose", "Spawn_Ground_Skeletons", "Spawn_Ground"}
# The original skeletons fall to pieces, which clothes and flesh can't follow. These fall, lie and rise whole.
WHOLE = {"Death_C_Skeletons": ("Death_A", 1.6), "Death_C_Pose": ("Death_A_Pose", 1), "Skeletons_Inactive_Floor_Pose": ("Lie_Pose", 1), "Skeletons_Awaken_Floor": ("Lie_StandUp", 1),
         "Death_C_Skeletons_Resurrect": ("Lie_StandUp", 1)}
SHINE = .22  # They are fought in the dark, seen from above.
FACES, TEXTURE = 9500, 1024


# Bones

def limb(p, a, b, r):
    """A long bone with a knob at each end."""
    d = cone(p, a, b, r, r * .9)
    a, b = vec(*a), vec(*b)
    way = (b - a) / length(b - a)
    side = np.cross(way, vec(0, 0, 1) if abs(way[2]) < .9 else vec(1, 0, 0)) * F(r * .8)
    for e in (a, b):
        d = join(r, d, ellipsoid(p, e + side, (r * 1.45,) * 3), ellipsoid(p, e - side, (r * 1.45,) * 3))
    return d


def skull(p):
    q = p - FACE
    m = mirror(q)
    d = ellipsoid(q, (0, .042, -.022), (.090, .100, .114))
    d = join(.03, d, ellipsoid(q, (0, -.030, .040), (.056, .046, .048)))                 # upper jaw
    d = join(.014, d, cone(m, (.046, -.024, .066), (.080, -.012, .000), .011, .010))     # cheekbone
    d = join(.014, d, cone(m, (.008, .032, .086), (.062, .026, .058), .012, .010))       # brow
    d = cut(.010, d, ellipsoid(m, (.035, .000, .088), (.026, .024, .036)))
    d = cut(.005, d, cone(m, (.004, -.022, .098), (.010, -.040, .092), .006, .009))      # nose
    d = cut(.010, d, ellipsoid(m, (.074, -.034, .028), (.016, .022, .030)))              # under the cheekbone
    d = join(.012, d, ellipsoid(q, (0, -.050, -.052), (.044, .034, .044)))
    a = np.arctan2(q[:, 0], q[:, 2] - .030)
    teeth = np.maximum(np.abs(np.hypot(q[:, 0] / .040, (q[:, 2] - .036) / .050) - 1) * .042 - .006, np.abs(q[:, 1] + .070) - .012)
    teeth = np.maximum(teeth + .004 * smoothstep(.30, .5, np.abs(np.mod(a / .24, 1) - .5)), .010 - q[:, 2])
    return np.minimum(d, teeth) + .0015 * noise(p, 60, 3)


def jaw(p):
    """The lower jaw, hanging a little open."""
    q = rotate(p, FACE + vec(0, -.030, -.005), x=9) + vec(0, -.030, -.005)
    m = mirror(q)
    d = path(m, [(.066, -.035, .000), (.058, -.092, .016), (.032, -.116, .066), (0, -.120, .078)], [.009, .012, .012, .014])
    a = np.arctan2(q[:, 0], q[:, 2] - .030)
    teeth = np.maximum(np.abs(np.hypot(q[:, 0] / .036, (q[:, 2] - .030) / .048) - 1) * .040 - .005, np.abs(q[:, 1] + .100) - .012)
    teeth = np.maximum(teeth + .004 * smoothstep(.30, .5, np.abs(np.mod(a / .24, 1) - .5)), .018 - q[:, 2])
    return np.minimum(d, teeth) + .0015 * noise(p, 60, 4)


def eyes(r=.012, at=(.034, .001, .058)):
    return lambda p: ellipsoid(mirror(p - FACE), at, (r, r, r))


def trunk(p):
    """Spine, ribs, collarbones, shoulder blades and pelvis."""
    m = mirror(p)
    x, y, z = m[:, 0], p[:, 1], p[:, 2]
    back = np.interp(y, [.86, 1.0, 1.15, 1.32, 1.5, 1.56], [-.030, -.012, -.040, -.058, -.018, -.010]).astype(F)
    bump = np.mod(y / .034, 1)
    d = np.maximum(np.hypot(p[:, 0], z - back) - .017 - .008 * np.sin(bump * np.pi), np.maximum(.86 - y, y - 1.57))
    d = np.minimum(d, np.maximum(np.hypot(p[:, 0] * 2.2, z - back + .024) - .010 - .010 * np.sin(bump * np.pi), np.maximum(.90 - y, y - 1.50)))
    for i in range(7):
        at = 1.375 - .040 * i
        rx, rz = (.085, .120, .138, .146, .146, .138, .122)[i], (.062, .084, .098, .104, .102, .094, .080)[i]
        k = np.hypot(x / rx, (z + .002) / rz)
        r = np.hypot((k - 1) * (rx + rz) / 2, y - at + .34 * (z + .06) - .10 * x) - .0098
        gap = (.0, .0, .0, .0, .028, .062, .100)[i]
        if gap:
            r = np.maximum(r, np.where(z > 0, gap - x, -1))
        d = np.minimum(d, r)
    d = join(.012, d, cone(p, (0, 1.335, .078), (0, 1.195, .108), .015, .013))                  # breastbone
    d = np.minimum(d, path(m, [(.012, 1.385, .062), (.09, 1.402, .040), (.178, 1.372, -.004)], [.012, .0095, .013]))
    blade = np.maximum(np.abs(ellipsoid(m, (.105, 1.290, -.070), (.058, .088, .030))) - .006, z + .062)
    d = np.minimum(d, blade)
    # Pelvis: two flared wings, joined at the tail and in front.
    wing = np.abs(ellipsoid(m, (.060, .905, .004), (.088, .078, .082))) - .009
    wing = np.maximum(wing, np.maximum(y - .945 - .15 * x, .070 - np.hypot(x + .01, z - .045)))
    wing = cut(.012, wing, ellipsoid(m, (.030, .820, .030), (.060, .055, .075)))
    d = join(.012, d, wing, ellipsoid(p, (0, .885, -.050), (.042, .062, .024)))
    return d + .0014 * noise(p, 60, 5)


def arm_bones(p):
    q = mirror(p)
    d = limb(q, (SHOULDER + .008, ARM_Y + .004, 0), (ELBOW - .012, ARM_Y, 0), .0165)
    d = np.minimum(d, limb(q, (ELBOW + .016, ARM_Y, .012), (WRIST - .008, ARM_Y, .017), .0115))
    d = np.minimum(d, limb(q, (ELBOW + .010, ARM_Y - .004, -.014), (WRIST - .008, ARM_Y, -.016), .0115))
    for i in range(4):
        z = -.036 + i * .024
        out = .957 - abs(i - 1.4) * .006
        d = np.minimum(d, path(q, [(WRIST + .012, ARM_Y, z * .5), (.870, ARM_Y + .006, z)], [.010, .0085]))
        d = np.minimum(d, path(q, [(.875, ARM_Y + .006, z), (out, ARM_Y - .010, z)], [.0105, .0090]))
        d = np.minimum(d, path(q, [(out, ARM_Y - .012, z), (out - .002, ARM_Y - .058, z), (.905, ARM_Y - .085, z)], [.0100, .0090, .006]))
    d = np.minimum(d, path(q, [(.785, ARM_Y - .006, .022), (.85, ARM_Y - .046, .050), (.905, ARM_Y - .088, .036)], [.010, .010, .007]))
    return d + .001 * noise(p, 70, 6)


def leg_bones(p):
    q = mirror(p)
    d = join(.012, limb(q, (LEG_X, .845, .0), (LEG_X, KNEE_Y + .026, .004), .0205), cone(q, (LEG_X - .004, .855, 0), (.085, .885, 0), .016, .018))
    d = np.minimum(d, ellipsoid(q, (LEG_X, KNEE_Y + .004, .036), (.021, .024, .012)))
    d = np.minimum(d, limb(q, (LEG_X - .006, KNEE_Y - .024, .0), (LEG_X - .004, .125, -.018), .0165))
    d = np.minimum(d, cone(q, (LEG_X + .030, KNEE_Y - .050, -.010), (LEG_X + .028, .115, -.026), .0085, .0095))
    d = np.minimum(d, join(.02, ellipsoid(q, (LEG_X, .085, -.022), (.032, .030, .036)), ellipsoid(q, (LEG_X, .040, -.055), (.025, .034, .036))))
    for i in range(5):
        x = -.036 + i * .018
        d = np.minimum(d, path(q, [(LEG_X + x * .5, .070, .005), (LEG_X + x, .030, .092), (LEG_X + x * 1.12, .018, .150 - .003 * i * i)], [.013, .0105, .0085]))
    return np.maximum(d, .004 - p[:, 1]) + .001 * noise(p, 70, 7)


BONE = "a3946f"


def aged(p, n, c):
    """Bone stained by the ground it lay in."""
    k = noise(p, 9, 201)
    c = tint(c, "4a3a26", smoothstep(.0, .7, k) * .55)
    crack = np.abs(noise(p * vec(1, .4, 1), 34, 202))
    return tint(c, "33271a", smoothstep(.05, .015, crack) * .5 * (noise(p, 11, 203) > .1))


def bare(color=BONE, bones_=(trunk, arm_bones, leg_bones), eye="ffb347", heads=None):
    look = paint(color, wear=.5, dirt=.85, blotch=.16, extra=aged)
    where = {trunk: torso_and_neck, upper_trunk: torso_and_neck, arm_bones: arms, leg_bones: legs}
    return [Part(s, look, where[s], .8) for s in bones_] + [Part(s, look, rigid("head"), .8) for s in heads or (skull, jaw)] + [Part(eyes(), glowing(eye), rigid("head"), glow=True)]


def upper_trunk(p):
    """What shows at the collar when the rest is covered."""
    return np.maximum(trunk(p), 1.17 - p[:, 1])


def torso_and_neck(p):
    up = smoothstep(NECK_Y + .02, NECK_Y + .09, p[:, 1])
    return add(scale(torso(p), 1 - up), {"head": up})


def glowing(color):
    light = hexcol(color)
    return lambda p, n, ao, edge: np.tile(light, (len(p), 1))


def torn(p, seed, size=9, much=.012):
    """Holes and rips, for eating into cloth."""
    return much * 2.4 * smoothstep(.34, .62, noise(p, size, seed)) + much * .5 * smoothstep(.3, .7, noise(p, size * 3.1, seed + 1))


# What they wear

def tied_rags(p):
    """Rags drawn in to a waist of bare bone."""
    return rags(p, .108, .26)


def rags(p, waist=.150, flare=.15):
    """A rotten cloth round the hips."""
    y = p[:, 1]
    r = (np.hypot(p[:, 0], p[:, 2] / .80) - (waist + flare * np.clip(.95 - y, 0, .5) + .012 * folds(p, 8, 211) * smoothstep(.95, .75, y))) * .8
    hem = .56 + ragged(p, 212, .055, 5.5)
    return np.maximum(np.maximum(np.abs(r) - .009, y - .945), (hem - y) * .6) + torn(p, 213)


def shred(p):
    """What is left of a cloak, over one shoulder."""
    d = ellipsoid(p, (.02, 1.225, -.012), (.275, .215, .160)) + .010 * folds(p, 9, 221)
    hem = 1.14 + .55 * np.maximum(0, -p[:, 0]) + ragged(p, 222, .050, 5)
    d = np.maximum(np.maximum(np.abs(d) - .009, (hem - p[:, 1]) * .7), np.abs(p[:, 0]) - .25)
    return cut(.01, d, ellipsoid(p, (0, 1.47, .03), (.105, .12, .13))) + torn(p, 223)


def dented(shape, seed):
    """Old plate: beaten, eaten through by rust."""
    return lambda p: shape(p) + .004 * noise(p, 13, seed) + torn(p, seed + 1, 8, .007)


def pot_helm(p):
    """An open iron helmet with a nose guard."""
    q = p - FACE
    d = np.abs(ellipsoid(q, (0, .044, -.022), (.106, .116, .130))) - .0065
    d = np.maximum(d, np.where(q[:, 2] > .02, .036 - q[:, 1], -.055 - q[:, 1]))
    rim = np.maximum(np.abs(ellipsoid(q, (0, .044, -.022), (.106, .116, .130))) - .011, np.abs(q[:, 1] - np.where(q[:, 2] > .02, .042, -.048)) - .008)
    ridge = np.maximum(np.abs(ellipsoid(q, (0, .044, -.022), (.106, .124, .138))) - .008, np.maximum(np.abs(q[:, 0]) - .010, .04 - q[:, 1]))
    guard = path(q, [(0, .050, .112), (0, .010, .114), (0, -.028, .110)], [.010, .0085, .011])
    return np.min([d, rim, ridge, guard], 0)


def great_helm(p):
    """A closed helm with a slit to see through."""
    q = p - FACE
    r = np.hypot(q[:, 0] / 1.0, (q[:, 2] + .012) / 1.16) - .112 + .10 * np.maximum(0, q[:, 1] - .03)
    d = np.maximum(np.abs(r) - .008, np.maximum(-.150 + .25 * np.maximum(0, q[:, 2]) - q[:, 1], q[:, 1] - .125))
    d = np.minimum(d, np.maximum(np.abs(ellipsoid(q, (0, .118, -.012), (.102, .045, .120))) - .008, .118 - q[:, 1]))
    d = cut(.004, d, box(q - vec(0, .006, .13), (.078, .0085, .08), .003))
    for i in range(3):
        d = cut(.003, d, np.hypot(np.abs(q[:, 0]) - .024 - .016 * i, q[:, 1] + .055 + .012 * i) - .0055 + 9 * np.maximum(0, .03 - q[:, 2]))
    cross = np.maximum(np.abs(r - .008) - .006, np.minimum(np.maximum(np.abs(q[:, 0]) - .012, 0), np.abs(np.abs(q[:, 1] - .006) - .022) - .006))
    cross = np.maximum(cross, np.maximum(-.135 - q[:, 1], q[:, 1] - .118) + 9 * np.maximum(0, .02 - q[:, 2]))
    return np.minimum(d, cut(.003, cross, box(q - vec(0, .006, .13), (.078, .0085, .08), .003)))


def horns(points, radii, ringed=.003):
    def f(p):
        m = mirror(p - FACE)
        d = path(m, points, radii)
        return d + ringed * np.sin(length(m) * 330)
    return f


BULL = horns([(.088, .070, -.020), (.150, .085, -.010), (.200, .130, .010), (.215, .200, .030), (.200, .245, .050)], [.030, .027, .021, .012, .002])
SPIKES = horns([(.050, .115, .030), (.070, .165, .030), (.074, .215, .010)], [.018, .012, .002])
ANTLERS = [
    horns([(.055, .115, -.020), (.095, .190, -.040), (.150, .260, -.045), (.165, .345, -.020)], [.017, .014, .011, .002], .0015),
    horns([(.095, .190, -.040), (.080, .260, -.010), (.095, .310, .020)], [.012, .009, .002], .0015),
    horns([(.135, .245, -.045), (.200, .275, -.030), (.235, .325, -.010)], [.010, .008, .002], .0015),
]


def antlers(p):
    return np.min([a(p) for a in ANTLERS], 0)


def crown(p, tall=.075, r=.108):
    q = rotate(p, FACE + vec(0, .078, -.022), x=-6)
    a = np.arctan2(q[:, 0], q[:, 2] / 1.15)
    wide = np.hypot(q[:, 0], q[:, 2] / 1.15) - r - .16 * np.maximum(0, q[:, 1])
    peak = .012 + tall * np.maximum(0, 1 - np.abs(np.mod(a / (np.pi / 4) + .5, 1) - .5) * 3.4) * np.where(np.abs(a) < .4, 1.35, 1)
    d = np.maximum(np.abs(wide) - .0055, np.maximum(-.022 - q[:, 1], (q[:, 1] - peak) * .5))
    return np.minimum(d, np.maximum(np.abs(wide) - .010, np.abs(np.abs(q[:, 1] + .004) - .015) - .004))


def crown_stones(p, r=.112):
    q = rotate(p, FACE + vec(0, .078, -.022), x=-6)
    a = np.arctan2(q[:, 0], q[:, 2] / 1.15)
    k = np.round(a / (np.pi / 4)) * (np.pi / 4)
    c = np.stack([np.sin(k) * r, np.full(len(p), .020, F), np.cos(k) * r * 1.15], 1).astype(F)
    return ellipsoid(q - c, (0, 0, 0), (.011, .014, .011))


def rotten_robe(hem=.10, seed=231):
    def f(p):
        upper = np.maximum(np.abs(sloped(lambda p: torso_form(p, .022))(p)) - .009, .93 - p[:, 1])
        y = p[:, 1]
        r = np.hypot(p[:, 0], p[:, 2] / .84) - (.158 + .175 * np.clip(.97 - y, 0, 1) ** .85 + .015 * folds(p, 9, seed) * smoothstep(.95, .55, y))
        low = np.maximum(np.abs(r) * .85 - .009, np.maximum(y - .985, (hem + ragged(p, seed + 1, .070, 5) - y) * .6))
        d = join(.014, upper, low)
        d = cut(.010, d, cone(p, (0, 1.47, .06), (0, 1.22, .15), .085, .022))
        return d + torn(p, seed + 2, 7, .0065) * smoothstep(1.0, .5, y)
    return f


def rotten_sleeves(p):
    x = np.abs(p[:, 0])
    a = np.arctan2(p[:, 1] - ARM_Y, p[:, 2])
    ring = np.stack([np.sin(a), np.cos(a), np.sign(p[:, 0])], 1).astype(F)
    return np.maximum(wide_sleeves(p), x - .74 - .035 * noise(ring, 3, 241) - .020 * noise(ring, 8, 242)) + torn(p, 243, 8, .008)


def torn_cape(p):
    y = p[:, 1]
    return np.maximum(back_cape(p), (.62 + .06 * noise(p * vec(1, 0, 0), 9, 251) + .05 * noise(p * vec(1, 0, 0), 31, 252) - y) * .6) + torn(p, 253, 7) * smoothstep(1.2, .8, y)


def high_collar(p):
    """Stands up behind the head like a fan."""
    q = rotate(p, (0, 1.40, -.03), x=-16)
    a = np.arctan2(q[:, 0], -q[:, 2])
    r = np.hypot(q[:, 0], q[:, 2]) - .135 - .42 * np.maximum(0, q[:, 1])
    top = .185 - .060 * np.abs(a) + .022 * np.abs(np.cos(a * 4.5))
    d = np.maximum(np.maximum(np.abs(r) - .007, (np.abs(q[:, 1] - top / 2) - top / 2) * .8), np.abs(a) - 1.95)
    return d - .003 * smoothstep(.06, .0, np.abs(np.mod(a / .36 + .5, 1) - .5))


def necklace(p):
    """Finger bones and a small skull on a cord."""
    m = mirror(p)
    line = path(m, [(.085, 1.385, .045), (.060, 1.30, .125), (0, 1.245, .150)], [.005, .005, .005])
    for x, y, z in ((.066, 1.30, .125), (.036, 1.262, .143)):
        line = np.minimum(line, limb(m, (x, y - .008, z + .006), (x * 1.05, y - .062, z + .012), .006))
    q = p - vec(0, 1.212, .160)
    s = join(.012, ellipsoid(q, (0, .006, 0), (.030, .030, .026)), ellipsoid(q, (0, -.022, .006), (.017, .014, .016)))
    s = cut(.004, s, ellipsoid(mirror(q), (.012, .002, .026), (.0085, .0085, .010)))
    return np.minimum(line, s)


def shoulder_skulls(p):
    m = mirror(p)
    q = rotate(m, (.262, ARM_Y + .055, .006), y=-38, x=-10)
    s = join(.03, ellipsoid(q, (0, .012, -.01), (.066, .066, .078)), ellipsoid(q, (0, -.040, .034), (.038, .030, .036)))
    s = cut(.008, s, ellipsoid(mirror(q), (.026, .004, .066), (.018, .018, .026)))
    return cut(.004, s, ellipsoid(q, (0, -.026, .074), (.008, .012, .012)))


# Flesh

def ghoul_head(p):
    q = p - FACE
    m = mirror(q)
    d = join(.04, ellipsoid(q, (0, .040, -.034), (.082, .092, .122)), ellipsoid(q, (0, -.045, .024), (.056, .070, .064)))
    d = join(.018, d, cone(m, (.004, .026, .088), (.064, .030, .050), .017, .012))
    d = join(.016, d, cone(m, (.048, -.018, .062), (.080, .000, .0), .013, .009))
    d = cut(.012, d, ellipsoid(m, (.034, -.001, .092), (.024, .017, .026)))
    d = join(.008, d, ellipsoid(q, (0, -.018, .090), (.013, .018, .012)))
    d = cut(.003, d, ellipsoid(m, (.006, -.026, .100), (.0045, .008, .008)))
    d = cut(.012, d, ellipsoid(m, (.062, -.048, .040), (.014, .026, .030)))
    d = cut(.006, d, ellipsoid(q, (0, -.078, .092), (.036, .024, .046)))                 # gaping mouth
    d = join(.010, d, path(m, [(.074, -.002, -.012), (.108, .030, -.030), (.142, .075, -.052)], [.016, .013, .002]))  # ears
    d = join(.05, d, cone(p, (0, 1.36, -.035), (0, 1.53, -.004), .054, .046))
    d = join(.012, d, cone(mirror(p), (.020, 1.40, .035), (.045, 1.54, .0), .012, .010))  # sinews
    return d + .003 * noise(p, 34, 261)


def fangs(p):
    q = p - FACE
    a = np.arctan2(q[:, 0], q[:, 2] - .030)
    k = np.round(a / .30)
    at = np.stack([np.sin(k * .30) * .036, np.zeros(len(p), F), .030 + np.cos(k * .30) * .048], 1).astype(F)
    r = np.hypot(q[:, 0] - at[:, 0], q[:, 2] - at[:, 2])
    big = np.where(np.abs(k) == 1, 1.5, 1.0)
    up = np.maximum(r - .0075 * np.clip((q[:, 1] + .056 + .026 * big) / (.026 * big), 0, 1), np.maximum(q[:, 1] + .052, -.056 - .026 * big - q[:, 1]))
    down = np.maximum(r - .0070 * np.clip((-.082 - q[:, 1]) / .020 + 1, 0, 1) * (q[:, 1] < -.080), np.maximum(-.104 - q[:, 1], q[:, 1] + .082))
    return np.maximum(np.minimum(up, down), np.abs(k) - 3.5) * .7


def gaunt(p):
    """A starved body: every rib and the spine show through the skin."""
    y = p[:, 1]
    d = join(.07, ellipsoid(p, (0, 1.235, -.006), (.160, .165, .105)), ellipsoid(p, (0, .915, -.004), (.118, .085, .082)))
    d = join(.05, d, cone(p, (0, 1.12, -.030), (0, .93, -.016), .066, .066))
    tilt = y + .34 * (p[:, 2] + .06) - .10 * np.abs(p[:, 0])
    ribs_ = .0070 * np.sin(tilt / .040 * 2 * np.pi) * smoothstep(1.06, 1.12, y) * smoothstep(1.40, 1.33, y) * smoothstep(.0, .035, np.abs(p[:, 0]))
    d = d + ribs_
    d = join(.018, d, path(p, [(0, 1.44, -.080), (0, 1.30, -.118), (0, 1.12, -.100), (0, .95, -.088)], [.012, .013, .012, .011]) + .005 * np.sin(y / .036 * 2 * np.pi))
    return join(.02, d, path(mirror(p), [(.012, 1.385, .062), (.09, 1.402, .040), (.178, 1.372, -.004)], [.012, .0095, .015])) + .002 * noise(p, 30, 262)


def lean_arms(p):
    q = mirror(p)
    d = join(.03, cone(q, (.165, ARM_Y + .004, 0), (.30, ARM_Y, 0), .044, .034), cone(q, (.30, ARM_Y, 0), (ELBOW, ARM_Y, -.006), .034, .029))
    d = join(.03, d, ellipsoid(q, (ELBOW, ARM_Y, -.006), (.034, .034, .034)), cone(q, (.54, ARM_Y, 0), (WRIST, ARM_Y, 0), .036, .022))
    d = join(.02, d, ellipsoid(q, (HAND + .020, ARM_Y - .004, 0), (.058, .024, .044)))
    for i in range(4):  # Fingers half closed, ending in claws.
        z = -.040 + i * .027
        d = join(.006, d, path(q, [(.875, ARM_Y + .002, z), (.945, ARM_Y + .004, z * 1.12), (.985, ARM_Y - .035, z * 1.2)], [.013, .0118, .0100]))
    d = join(.010, d, path(q, [(.80, ARM_Y - .010, .034), (.865, ARM_Y - .030, .068), (.905, ARM_Y - .068, .070)], [.015, .012, .010]))
    return d + .002 * noise(p, 34, 263)


def limbs(p):
    """Weights for something on both hands and feet."""
    up = p[:, 1] > .7
    return add(scale(arms(p), up), scale(legs(p), ~up))


def claws(p):
    q = mirror(p)
    d = np.full(len(p), 9, F)
    for i in range(4):
        z = -.040 + i * .027
        d = np.minimum(d, path(q, [(.984, ARM_Y - .034, z * 1.2), (.990, ARM_Y - .072, z * 1.25), (.968, ARM_Y - .108, z * 1.25)], [.0085, .0068, .0014]))
    d = np.minimum(d, path(q, [(.905, ARM_Y - .068, .070), (.918, ARM_Y - .110, .062)], [.0085, .0014]))
    for i in range(4):
        x = LEG_X - .034 + i * .023
        d = np.minimum(d, path(q, [(x, .026, .160), (x * 1.01, .016, .196)], [.0095, .0016]))
    return d


def lean_legs(p):
    q = mirror(p)
    d = join(.03, cone(q, (.090, .87, 0), (LEG_X, .54, .006), .066, .042), ellipsoid(q, (LEG_X, KNEE_Y, .014), (.044, .048, .046)))
    d = join(.03, d, cone(q, (LEG_X, .44, -.012), (LEG_X, .13, -.022), .043, .026), ellipsoid(q, (LEG_X, .055, .010), (.036, .038, .085)))
    for i in range(4):
        x = LEG_X - .034 + i * .023
        d = join(.008, d, path(q, [(LEG_X + (x - LEG_X) * .6, .045, .06), (x, .024, .160)], [.018, .0125]))
    return np.maximum(d, .005 - p[:, 1]) + .002 * noise(p, 30, 264)


def dead_skin(vein="3a2f3a", sore="6a2f28"):
    def f(p, n, c):
        c = tint(c, sore, smoothstep(.35, .8, noise(p, 8, 271)) * .5)
        v = np.abs(noise(p, 17, 272) + .4 * noise(p, 40, 273))
        c = tint(c, vein, smoothstep(.09, .02, v) * .45)
        q = p - FACE
        return tint(c, "120c0c", smoothstep(.030, .012, length(mirror(q) - vec(.034, .000, .080))) * .7 + smoothstep(.030, .020, length((q - vec(0, -.078, .080)) * vec(.8, 1.1, .7))) * .85)
    return f


# The burster: a body swollen with something that wants out

def swollen(p):
    y = p[:, 1]
    d = join(.08, ellipsoid(p, (0, 1.075, .055), (.265, .240, .250)), ellipsoid(p, (0, 1.29, -.010), (.185, .120, .125)))
    d = join(.06, d, ellipsoid(p, (0, .865, 0), (.150, .090, .115)))
    near, second, ident = cells(p, 13, 281)
    d = d - .012 * smoothstep(.30, .0, near) * (ident > .45)                         # boils
    return join(.03, d, *[ellipsoid(p, c, (r, r, r)) for c, r in (((.14, 1.20, .19), .062), ((-.17, 1.03, .20), .052), ((.05, .94, .27), .050), ((-.10, 1.28, .12), .042), ((.21, .98, .05), .055), ((-.08, 1.10, -.17), .060))]) + .003 * noise(p, 24, 282)


def seams(p):
    """Distance to the splits in the skin."""
    q = p + .018 * np.stack([noise(p, 9, 283), noise(p, 9, 284), noise(p, 9, 285)], 1)
    near, second, _ = cells(q * vec(1, .8, 1), 7.5, 286)
    return second - near


def swollen_flesh(p):
    split = smoothstep(.10, .02, seams(p)) * smoothstep(.80, .95, p[:, 1]) * smoothstep(1.36, 1.24, p[:, 1])
    return swollen(p) + .022 * split


def molten(p):
    return swollen(p) + .013


def molten_paint(p, n, ao, edge):
    return mix(hexcol("ff4a08"), hexcol("ffd060"), smoothstep(-.4, .7, noise(p, 16, 287) + .5 * (1 - ao))[:, None])


def burnt_edges(p, n, c):
    c = dead_skin("5a2418", "8a3a1c")(p, n, c)
    return tint(c, "2a120a", smoothstep(.26, .08, seams(p)) * smoothstep(.80, .95, p[:, 1]) * smoothstep(1.40, 1.28, p[:, 1]) * .8)


# Cinderbone: bones burnt black, with the fire still going inside

def charred(p, n, c):
    """Burnt bone: ash on what faces up, and embers in the cracks."""
    c = tint(c, "8a8078", smoothstep(.45, 1.0, n[:, 1] + .5 * noise(p, 14, 341)) * .45)
    crack = np.abs(noise(p * vec(1, .5, 1), 26, 342))
    return tint(c, "ff6a1a", smoothstep(.06, .015, crack) * (noise(p, 8, 343) > -.15))


def fire_heart(p):
    """A lump of embers filling the ribs."""
    return join(.05, ellipsoid(p, (0, 1.235, -.004), (.100, .125, .066)), ellipsoid(p, (0, 1.10, -.010), (.060, .075, .046))) + .016 * noise(p, 15, 344)


def flaring_horns(p):
    m = mirror(p - FACE)
    d = path(m, [(.070, .085, -.030), (.140, .135, -.050), (.200, .215, -.040), (.205, .310, .000), (.165, .385, .045)], [.034, .031, .024, .014, .002])
    return np.minimum(d + .003 * np.sin(length(m) * 260), path(m, [(.030, .125, .020), (.044, .185, .030), (.040, .235, .015)], [.016, .011, .002]))


# Bonelings are all head

def big_head(shape, by=1.42):
    at = FACE + vec(0, -.12, -.01)
    return lambda p: shape((p - at) / F(by) + at) * by


def rusty_steel(color="77716a", rust=.75):
    def extra(p, n, c):
        k = noise(p, 12, 291) + .5 * noise(p, 37, 292)
        c = tint(c, "5e3018", smoothstep(.05, .7, k) * rust)
        return tint(c, "2e1a10", smoothstep(.55, 1.0, k) * rust)
    return paint(color, wear=1.0, dirt=.8, blotch=.2, extra=extra)


RUST = dict(rough=.6, metal=.45)
GOLD = paint("a8842e", wear=.9, dirt=.8, blotch=.12)
FLESH = paint("7d8462", wear=.25, dirt=.8, blotch=.14, extra=dead_skin())

BURNT = paint("3a302a", wear=.35, dirt=.7, blotch=.2, extra=charred)

# Name: size, stoop (degrees), parts, and how much room it needs: above, and behind for a tail.
MONSTERS = {
    "skeleton": (1.0, {"spine": 5, "chest": 6, "head": -6}, [
        *bare(), Part(tied_rags, cloth("4a3b2c"), skirt), Part(fit(rope_belt, .76), paint("5b442a", wear=.7, dirt=.8), skirt), Part(shred, cloth("3f3a2c"), cape),
    ]),
    "warrior": (1.06, {"spine": 4, "chest": 4, "head": -4}, [
        *bare("94866a", (upper_trunk, arm_bones, leg_bones), "ff6a2a"),
        Part(pot_helm, rusty_steel(), rigid("head"), **RUST),
        Part(horns([(.096, .070, -.020), (.130, .100, -.015), (.140, .150, .000)], [.020, .014, .002]), paint("4d4030", wear=.8, dirt=.7), rigid("head"), .6),
        Part(dented(breastplate, 301), rusty_steel(), torso, **RUST),
        Part(dented(lambda p: shoulder(p, 3, 1.18, True), 303), rusty_steel("6d6862"), arms, **RUST),
        Part(dented(bracer, 305), rusty_steel("6d6862"), arms, **RUST),
        Part(dented(fauld, 307), rusty_steel("6d6862"), skirt, **RUST),
        Part(rags, cloth("4d2620"), skirt),
        Part(wide_belt, leather("35241a"), skirt, .6),
    ]),
    "mage": (1.02, {"spine": 6, "chest": 6, "head": -9}, [
        *bare(bones_=(upper_trunk, arm_bones, leg_bones), eye="d25aff"),
        Part(hood_up, cloth("41202c"), rigid("head")),
        Part(rotten_robe(), cloth("41202c"), robe_bones),
        Part(rotten_sleeves, cloth("41202c"), arms),
        Part(fit(shawl, 1.10, 1.20), cloth("2c1820"), cape),
        Part(fit(rope_belt, 1.14), paint("7a6238", wear=.7, dirt=.8), gown),
        Part(necklace, paint(BONE, wear=.5, dirt=.8), rigid("chest"), .8),
    ]),
    "boneling": (1.0, {"spine": 13, "chest": 13, "head": -24}, [
        *bare("b09a68", heads=(big_head(skull), big_head(jaw)), eye="ff3a1a")[:-1],
        Part(big_head(eyes(.014)), glowing("ff3a1a"), rigid("head"), glow=True),
        Part(big_head(SPIKES), paint("5a4a34", wear=.8, dirt=.7), rigid("head"), .6),
        Part(tied_rags, cloth("5a2c22"), skirt),
    ], 2.10),
    "burster": (1.0, {"spine": -4, "chest": -2, "head": 4}, [
        Part(ghoul_head, paint("8a6a50", wear=.25, dirt=.8, blotch=.14, extra=dead_skin("5a2418", "8a3a1c")), neck_bones, .7),
        Part(fangs, paint("8a7a50", wear=.5, dirt=.7), rigid("head"), .6),
        Part(eyes(.013, (.034, -.001, .076)), glowing("ffb030"), rigid("head"), glow=True),
        Part(swollen_flesh, paint("8a6a50", wear=.25, dirt=.6, blotch=.14, extra=burnt_edges), torso, .6),
        Part(molten, molten_paint, torso, glow=True),
        Part(lean_arms, paint("8a6a50", wear=.25, dirt=.8, blotch=.14, extra=dead_skin("5a2418", "8a3a1c")), arms, .7),
        Part(lean_legs, paint("8a6a50", wear=.25, dirt=.8, blotch=.14, extra=dead_skin("5a2418", "8a3a1c")), legs, .7),
        Part(claws, paint("2e241c", wear=.6), limbs, .5),
        Part(fit(rags, 1.10), cloth("3a2c22"), skirt),
    ]),
    "ghoul": (1.02, {"spine": 16, "chest": 15, "head": -27}, [
        Part(ghoul_head, FLESH, neck_bones, .7),
        Part(fangs, paint("8a7a50", wear=.5, dirt=.7), rigid("head"), .6),
        Part(eyes(.012, (.034, -.001, .076)), glowing("d8ff5a"), rigid("head"), glow=True),
        Part(gaunt, FLESH, torso, .7),
        Part(lean_arms, FLESH, arms, .7),
        Part(lean_legs, FLESH, legs, .7),
        Part(claws, paint("2e2a20", wear=.6), limbs, .5),
        Part(tied_rags, cloth("3b3226"), skirt),
    ]),
    "guard": (1.05, {"spine": 2, "chest": 2, "head": -3}, [
        *bare("8d8674", bones_=(upper_trunk, arm_bones, leg_bones), eye="6ab8ff"),
        Part(great_helm, rusty_steel("5f6a78", .45), rigid("head"), **RUST),
        Part(dented(breastplate, 311), rusty_steel("5f6a78", .45), torso, **RUST),
        Part(gorget, rusty_steel("5f6a78", .45), rigid("chest"), **RUST),
        Part(lambda p: shoulder(p, 3, 1.28, True), rusty_steel("5f6a78", .45), arms, **RUST),
        Part(arm_plates, rusty_steel("566070", .45), arms, **RUST),
        Part(dented(leg_plates, 313), rusty_steel("566070", .45), legs, **RUST),
        Part(dented(fauld, 315), rusty_steel("566070", .45), skirt, **RUST),
        Part(rags, cloth("26364e"), skirt),
        Part(wide_belt, leather("35241a"), skirt, .6),
    ]),
    "gravecaller": (1.04, {"spine": 9, "chest": 8, "head": -13}, [
        *bare("a89c78", (upper_trunk, arm_bones, leg_bones), "5aff9a"),
        Part(antlers, paint("6a5638", wear=.8, dirt=.7, blotch=.15), rigid("head"), .7),
        Part(rotten_robe(.08, 321), cloth("24342a"), robe_bones),
        Part(rotten_sleeves, cloth("24342a"), arms),
        Part(fur, paint("3c3a2c", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), cape),
        Part(shoulder_skulls, paint(BONE, wear=.5, dirt=.8, extra=aged), arms, .8),
        Part(necklace, paint(BONE, wear=.5, dirt=.8), rigid("chest"), .8),
        Part(fit(wide_belt, 1.16), leather("35241a"), gown, .6),
        Part(fit(belt_bags, 1.16), leather("4a3522"), gown, .6),
    ], 2.05),
    "captain": (1.0, {"spine": 3, "chest": 3, "head": -5}, [
        *bare("a08c66", (upper_trunk, arm_bones, leg_bones), "ff3a1a"),
        Part(pot_helm, rusty_steel("4c4644", .5), rigid("head"), **RUST),
        Part(BULL, paint("8a7650", wear=.8, dirt=.8, blotch=.2), rigid("head"), .6),
        Part(breastplate, rusty_steel("4c4644", .5), torso, **RUST),
        Part(gorget, rusty_steel("6a5a3a", .4), rigid("chest"), **RUST),
        Part(lambda p: shoulder(p, 3, 1.38, True), rusty_steel("4c4644", .5), arms, **RUST),
        Part(arm_plates, rusty_steel("4c4644", .5), arms, **RUST),
        Part(leg_plates, rusty_steel("4c4644", .5), legs, **RUST),
        Part(fauld, rusty_steel("4c4644", .5), skirt, **RUST),
        Part(rags, cloth("5a1712"), skirt),
        Part(torn_cape, cloth("5a1712"), hang),
        Part(wide_belt, leather("2c1c14"), skirt, .6),
        Part(buckle, GOLD, skirt, .45, .6),
    ], 1.96),
    "cinderbone": (1.0, {"spine": 5, "chest": 5, "head": -9}, [
        Part(trunk, BURNT, torso_and_neck, .8), Part(arm_bones, BURNT, arms, .8), Part(leg_bones, BURNT, legs, .8), Part(skull, BURNT, rigid("head"), .8), Part(jaw, BURNT, rigid("head"), .8),
        Part(eyes(.014), glowing("ffd040"), rigid("head"), glow=True),
        Part(fire_heart, molten_paint, torso, glow=True),
        Part(flaring_horns, paint("2c221d", wear=.8, dirt=.6, blotch=.2, extra=charred), rigid("head"), .6),
        Part(dented(lambda p: shoulder(p, 3, 1.42, True), 345), rusty_steel("2b2725", .4), arms, **RUST),
        Part(dented(bracer, 347), rusty_steel("2b2725", .4), arms, **RUST),
        Part(leg_plates, rusty_steel("2b2725", .4), legs, **RUST),
        Part(dented(fauld, 349), rusty_steel("2b2725", .4), skirt, **RUST),
        Part(fit(rags, 1.05), cloth("2a1512"), skirt),
        Part(torn_cape, cloth("2a1512"), hang),
        Part(wide_belt, leather("1f1613"), skirt, .6),
    ], 2.05),
    "archmage": (1.0, {"spine": 4, "chest": 4, "head": -8}, [
        *bare("b5aa8a", (upper_trunk, arm_bones, leg_bones), "7ad0ff"),
        Part(lambda p: crown(p, .11), GOLD, rigid("head"), .4, .65),
        Part(crown_stones, glowing("7ad0ff"), rigid("head"), glow=True),
        Part(high_collar, cloth("1c2348", stars), rigid("chest")),
        Part(rotten_robe(.07, 331), cloth("1c2348", stars), robe_bones),
        Part(rotten_sleeves, cloth("1c2348", stars), arms),
        Part(fit(wide_belt, 1.16), GOLD, gown, .5, .5),
        Part(necklace, GOLD, rigid("chest"), .4, .6),
    ], 2.0),
    "king": (1.0, {"spine": 2, "chest": 2, "head": -5}, [
        *bare("8f8264", (upper_trunk, arm_bones, leg_bones), "ff2a10"),
        Part(lambda p: crown(p, .13), GOLD, rigid("head"), .38, .7),
        Part(crown_stones, glowing("ff2a10"), rigid("head"), glow=True),
        Part(breastplate, rusty_steel("33302f", .3), torso, **RUST),
        Part(fur, paint("4a4038", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), cape),
        Part(shoulder_skulls, GOLD, arms, .4, .65),
        Part(lambda p: shoulder(p, 3, 1.42, True), rusty_steel("33302f", .3), arms, **RUST),
        Part(arm_plates, rusty_steel("33302f", .3), arms, **RUST),
        Part(leg_plates, rusty_steel("33302f", .3), legs, **RUST),
        Part(fauld, rusty_steel("33302f", .3), skirt, **RUST),
        Part(fit(rags, 1.05), cloth("2a1230"), skirt),
        Part(torn_cape, cloth("2a1230"), hang),
        Part(wide_belt, GOLD, skirt, .45, .6),
    ], 2.0),
}


def make(monsters, moves=MOVES):
    """Sculpts the monsters named on the command line, or all of them."""
    hero.CACHE = os.path.join(hero.CACHE, "..", "monsters")
    for name in [a for a in sys.argv[1:] if a in monsters] or monsters:
        size, stoop, parts, *room = monsters[name]
        top, back = [*room, *(1.92, -.40)[len(room):]]
        layer = {name.title(): (parts, FACES, TEXTURE, top, 1.47, back)}
        if "assemble" not in sys.argv:
            hero.prepare(next(iter(layer)), "quick" in sys.argv, layer)
        hero.build(os.path.join(ASSETS, "monster_%s.glb" % name), layer, moves, stoop, size, source=os.path.join(HERE, "source", "Skeleton_Minion.glb"), instead=WHOLE, shine=SHINE)


if __name__ == "__main__":
    make(MONSTERS)
