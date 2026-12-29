"""Sculpts what lives in the Warrens, the level below the crypt: goblins, orcs and kobolds, with a goblin archer and an orc shaman.

They are made like the dead in monsters.py, on the same bones, so every animation and weapon that fits those fits them.
Run: python warrens.py [quick] [names... | assemble]
"""
from hero import *
from monsters import (MOVES, RUST, antlers, big_head, claws, dented, lean_arms, lean_legs, limbs, make, necklace, rags, rusty_steel, tied_rags)
from villagers import arrows, belt_bags, breeches, cloth, fit, fur, fur_boots, fur_paint, gown, hair_of, hood_up, leather, long_skirt, quiver, vest


# They are alive: they can rest sitting on the floor and get up from it, rather than out of a heap of bones.
MOVES = MOVES | {"Sit_Floor_Down", "Sit_Floor_Idle", "Sit_Floor_StandUp", "1H_Melee_Attack_Stab", "Throw", "2H_Ranged_Aiming", "2H_Ranged_Shoot"}


# Shared

def big(shape, by, look, **k):
    """A part of the head, made larger together with its paint, and carried low and forward."""
    at, low = FACE + vec(0, -.12, -.01), vec(0, -.075, .030)
    large = big_head(shape, by)
    return Part(lambda p: large(p - low), lambda p, n, ao, edge: look((p - low - at) / F(by) + at, n, ao, edge), k.pop("bones", rigid("head")), **k)


def eye(at, r, color, slit=0.0):
    """Living eyes, with a pupil. A slit is narrow and upright."""
    iris, rim = hexcol(color), hexcol(shade_of(color, .75, .45, .30))

    def shape(p):
        return ellipsoid(mirror(p - FACE), at, (r, r, r))

    def look(p, n, ao, edge):
        q = mirror(p - FACE) - vec(*at)
        away = np.hypot(q[:, 0] - .10 * r, q[:, 1])
        c = mix(iris, rim, smoothstep(.45 * r, .95 * r, away)[:, None])
        pupil = np.hypot((q[:, 0] - .10 * r) / (slit or 1), q[:, 1] / (1.9 if slit else 1))
        return tint(c, "100806", smoothstep(.44 * r, .34 * r, pupil))
    return shape, look


def leaf(p, at, long, wide, thick, turn, sweep, cup=.4):
    """A pointed ear, standing out sideways and hollow in front."""
    q = rotate(mirror(p - FACE), at, y=sweep, z=turn)
    t = np.clip(q[:, 0] / long, 0, 1)
    w = wide * (.55 + 1.5 * t) * (1 - t) ** .85 + .007
    d = (np.hypot(q[:, 1] / w, q[:, 2] / (thick * (1.25 - t))) - 1) * thick * (1.25 - t)
    d = np.maximum(d, np.maximum(-q[:, 0] - .02, q[:, 0] - long))
    hollow = (np.hypot(q[:, 1] / (w * .66), (q[:, 2] - thick * .9) / (thick * 1.1)) - 1) * thick * .8
    return cut(.004, d, np.maximum(hollow, np.maximum(.10 * long - q[:, 0], q[:, 0] - long * .72))) * .7


def teeth(spots):
    """Pointed teeth: (root, tip, thickness)."""
    def f(p):
        m = mirror(p - FACE)
        return np.min([cone(m, a, b, r, .0012) for a, b, r in spots], 0)
    return f


def hide(sore, spot, mouth=None, much=.5):
    """Living skin: ruddy where it is thin, speckled on top, and dark inside the mouth."""
    def f(p, n, c):
        c = tint(c, sore, smoothstep(.2, .8, noise(p, 9, 401)) * much * .6)
        c = tint(c, spot, smoothstep(.35, .55, noise(p, 38, 402)) * smoothstep(-.1, .5, n[:, 1]) * much)
        if mouth:
            q = mirror(p - FACE)
            c = tint(c, "3a1212", mouth(q))
        return c
    return f


def ring_in_ear(p):
    q = rotate(p - FACE, (.185, .018, -.045), y=70)
    return np.hypot(np.hypot(q[:, 0], q[:, 1]) - .022, q[:, 2]) - .0045


# Goblin: all ears, nose and teeth, on a scrawny body with a pot belly

def goblin_head(p):
    q = p - FACE
    m = mirror(q)
    d = join(.04, ellipsoid(q, (0, .038, -.030), (.092, .078, .108)), ellipsoid(q, (0, -.046, .020), (.078, .054, .070)))
    d = join(.03, d, cone(q, (0, -.075, .050), (0, -.104, .086), .030, .014))                 # pointed chin
    d = join(.018, d, cone(m, (.006, .024, .088), (.070, .046, .046), .015, .012))            # scowl
    d = join(.016, d, ellipsoid(m, (.056, -.022, .056), (.026, .017, .026)))
    d = cut(.012, d, ellipsoid(m, (.037, .002, .096), (.025, .017, .026)))
    d = cut(.006, d, path(m, [(0, -.066, .110), (.034, -.062, .096), (.066, -.040, .058)], [.010, .010, .003]))   # grin
    d = join(.012, d, path(q, [(0, .018, .086), (0, .000, .130), (0, -.024, .156), (0, -.044, .152)], [.013, .017, .018, .009]))
    d = join(.008, d, ellipsoid(m, (.017, -.022, .116), (.013, .011, .018)))
    d = join(.014, d, leaf(p, (.070, .008, -.020), .215, .044, .028, 17, 20))
    d = join(.05, d, cone(p, (0, 1.36, -.035), (0, 1.53, -.004), .042, .038))
    return d + .0022 * noise(p, 34, 411)


def goblin_mouth(m):
    return smoothstep(.013, .007, path(m, [(0, -.066, .100), (.034, -.062, .086), (.066, -.040, .050)], [.0, .0, .0]))


GOBLIN_TEETH = teeth([((.010, -.056, .090), (.011, -.074, .096), .0062), ((.026, -.054, .087), (.027, -.070, .092), .0056), ((.044, -.047, .074), (.045, -.062, .080), .0052),
                      ((.018, -.078, .092), (.018, -.060, .097), .0058), ((.036, -.074, .083), (.037, -.052, .092), .0066), ((.053, -.062, .066), (.054, -.045, .074), .0048)])


def scrawny(p):
    y = p[:, 1]
    d = join(.08, ellipsoid(p, (0, 1.255, -.010), (.158, .145, .098)), ellipsoid(p, (0, 1.045, .040), (.142, .135, .132)))
    d = join(.05, d, ellipsoid(p, (0, .900, .000), (.122, .085, .092)))
    d = d + .004 * np.sin((y + .3 * p[:, 2]) / .040 * 2 * np.pi) * smoothstep(1.13, 1.19, y) * smoothstep(1.38, 1.32, y)
    d = cut(.010, d, ellipsoid(p, (0, 1.045, .176), (.010, .012, .012)))
    return join(.02, d, path(mirror(p), [(.012, 1.385, .058), (.09, 1.402, .036), (.178, 1.365, -.004)], [.012, .010, .018])) + .002 * noise(p, 30, 412)


def one_pauldron(p):
    """A dented iron plate on the left shoulder only, with a strap to hold it."""
    return np.maximum(dented(lambda p: shoulder(p, 2, 1.15, True), 413)(p), .05 - p[:, 0])


def wrappings(p):
    """Strips of cloth wound round the wrists and shins."""
    q = mirror(p)
    a = np.maximum(cone(q, (.60, ARM_Y, 0), (.77, ARM_Y, 0), .043, .034), np.maximum(.60 - q[:, 0], q[:, 0] - .775))
    a = a + .0045 * np.sin((q[:, 0] + .010 * np.arctan2(p[:, 1] - ARM_Y, p[:, 2])) / .024 * 2 * np.pi)
    b = np.maximum(cone(q, (LEG_X, .40, -.012), (LEG_X, .13, -.022), .052, .038), np.maximum(.12 - p[:, 1], p[:, 1] - .39))
    b = b + .0045 * np.sin((p[:, 1] + .010 * np.arctan2(q[:, 0] - LEG_X, p[:, 2])) / .028 * 2 * np.pi)
    return np.minimum(a, b)


# Orc: a slab of muscle under a small, low-slung head

def orc_head(p):
    q = p - FACE
    m = mirror(q)
    d = join(.04, ellipsoid(q, (0, .038, -.026), (.088, .084, .106)), ellipsoid(q, (0, -.062, .026), (.086, .060, .076)))
    d = join(.02, d, ellipsoid(q, (0, -.096, .066), (.056, .024, .036)))                      # jutting jaw
    d = join(.018, d, cone(m, (.000, .024, .092), (.070, .030, .054), .019, .015))            # one heavy brow
    d = join(.016, d, ellipsoid(m, (.060, -.024, .054), (.025, .018, .028)))
    d = cut(.010, d, ellipsoid(m, (.036, .000, .102), (.022, .012, .026)))
    d = join(.012, d, cone(q, (0, .012, .094), (0, -.022, .108), .013, .019), ellipsoid(m, (.018, -.026, .102), (.015, .012, .016)))
    d = cut(.003, d, ellipsoid(m, (.011, -.034, .118), (.006, .006, .010)))
    d = cut(.005, d, path(m, [(0, -.066, .108), (.034, -.068, .096), (.062, -.074, .066)], [.0055, .0055, .002]))
    d = join(.010, d, leaf(p, (.074, .004, -.020), .120, .038, .030, 30, 32))
    d = join(.06, d, cone(p, (0, 1.36, -.045), (0, 1.55, -.012), .100, .078))
    return d + .0028 * noise(p, 32, 421)


def orc_mouth(m):
    return smoothstep(.010, .005, path(m, [(0, -.066, .100), (.034, -.068, .088), (.062, -.074, .058)], [.0, .0, .0]))


def tusks(p):
    m = mirror(p - FACE)
    d = path(m, [(.036, -.084, .088), (.043, -.060, .108), (.045, -.030, .112), (.040, -.004, .106)], [.0115, .0110, .0080, .0015])
    return np.minimum(d, np.min([cone(m, (x, -.080, .090), (x, -.060, .098), .0060, .003) for x in (.008, .021)], 0))


def topknot(p):
    q = p - FACE
    d = join(.02, ellipsoid(q, (0, .100, -.040), (.050, .034, .064)), path(q, [(0, .125, -.050), (0, .178, -.074)], [.026, .020]))
    tail = path(q, [(0, .178, -.074), (.004, .205, -.120), (.010, .150, -.178), (.014, .050, -.190), (.012, -.040, -.170)], [.021, .030, .034, .026, .003])
    return join(.010, d, tail) + .0035 * np.sin(np.arctan2(q[:, 0], q[:, 1] - .10) * 9 + 14 * q[:, 1]) + .002 * noise(q * vec(1, .3, 1), 120, 422)


def knot_ring(p):
    q = rotate(p, FACE + vec(0, .160, -.066), x=-24)
    return np.maximum(np.abs(np.hypot(q[:, 0], q[:, 2]) - .026) - .007, np.abs(q[:, 1]) - .015)


def burly(p):
    m = mirror(p)
    d = join(.09, ellipsoid(p, (0, 1.250, -.012), (.232, .175, .142)), ellipsoid(p, (0, 1.030, .020), (.188, .165, .142)))
    d = join(.05, d, ellipsoid(p, (0, .885, 0), (.165, .100, .125)))
    d = join(.05, d, cone(m, (.045, 1.465, -.034), (.190, 1.395, -.016), .066, .072))
    d = join(.022, d, ellipsoid(m, (.092, 1.270, .088), (.096, .066, .052)))                  # chest
    d = d + .005 * smoothstep(.012, .0, np.abs(p[:, 0])) * (p[:, 2] > 0) * smoothstep(1.24, 1.16, p[:, 1])
    return d + .003 * noise(p, 22, 423)


def thick_arms(p):
    q = mirror(p)
    d = join(.05, ellipsoid(q, (.232, ARM_Y + .006, -.004), (.095, .092, .094)), cone(q, (.20, ARM_Y, 0), (ELBOW, ARM_Y, 0), .072, .056))
    d = join(.03, d, ellipsoid(q, (.355, ARM_Y + .014, .010), (.090, .070, .070)))
    d = join(.03, d, ellipsoid(q, (.560, ARM_Y, .0), (.120, .064, .066)), cone(q, (.60, ARM_Y, 0), (WRIST + .02, ARM_Y, 0), .056, .044))
    return join(.03, d, fit(hands, arm=1.28)(p)) + .0025 * noise(p, 24, 424)


def headband(p):
    """A strip of hide round the brow, that the antlers are tied to."""
    q = rotate(p, FACE + vec(0, .070, -.026), x=-7)
    r = np.hypot(q[:, 0] / .090, q[:, 2] / .108)
    return np.maximum(np.abs(r - .96) * .095 - .010, np.abs(q[:, 1]) - .017) + .002 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 24 + q[:, 1] * 160)


def skull_paint(p, n, c):
    """A white skull daubed over the face, and white rings on the arms."""
    q = p - FACE
    m = mirror(q)
    c = hide("5a4a2c", "39452a", orc_mouth)(p, n, c)
    mark = smoothstep(.060, .050, np.hypot(m[:, 0] * .86, (q[:, 1] - .012) * .80)) * (q[:, 2] > .03)
    mark = mark * smoothstep(.020, .026, length((m - vec(.036, .000, .09)) * vec(1, 1.1, .3))) * smoothstep(.010, .015, np.abs(m[:, 0]) + 4 * np.maximum(0, np.abs(q[:, 1] + .026) - .010))
    x = np.abs(p[:, 0])
    band = np.min([np.abs(x - at) for at in (.335, .385, .435)], 0) + .003 * noise(p, 60, 428)
    return tint(c, "c8c0a4", np.maximum(mark, smoothstep(.011, .007, band)) * smoothstep(-.8, -.2, noise(p, 60, 429)) * .85)


def war_paint(p, n, c):
    """Three fingers of red, dragged across one eye and down the arms."""
    q = p - FACE
    c = hide("5a4a2c", "39452a", orc_mouth)(p, n, c)
    k = np.abs(np.mod((q[:, 0] - .040 + .16 * q[:, 1]) / .021 + .5, 1) - .5) * .021
    mark = smoothstep(.0068, .0045, k + .0015 * noise(p, 90, 425)) * (np.abs(q[:, 0] - .040) < .031) * smoothstep(-.056, -.048, q[:, 1]) * smoothstep(.092, .080, q[:, 1]) * (q[:, 2] > .02)
    x = np.abs(p[:, 0])
    band = np.minimum(np.abs(x - .395), np.abs(x - .430)) + .003 * noise(p, 60, 426)
    return tint(c, "8a2014", np.maximum(mark, smoothstep(.010, .007, band)) * smoothstep(-.7, -.2, noise(p, 70, 427)) * .9)


def spiked_pauldrons(p):
    m = mirror(p)
    d = dented(lambda p: shoulder(p, 3, 1.52, True), 431)(p)
    for x, y, z in ((.225, .125, .040), (.225, .130, -.045), (.300, .110, .0)):
        d = np.minimum(d, cone(m, (x, ARM_Y + y - .030, z), (x + .030, ARM_Y + y + .062, z * 1.3), .017, .001))
    return d


def skull_buckle(p):
    q = p - vec(0, .955, .172)
    s = join(.012, ellipsoid(q, (0, .012, 0), (.040, .038, .030)), ellipsoid(q, (0, -.026, .006), (.024, .020, .022)))
    return cut(.004, cut(.004, s, ellipsoid(mirror(q), (.016, .008, .028), (.011, .011, .014))), ellipsoid(q, (0, -.010, .032), (.005, .008, .010)))


# Kobold: a small, horned, scaly digger with a snout and a tail

def scales(p, size, seed=441):
    """Raised scales, close together."""
    near, second, _ = cells(p, 1 / size, seed)
    return smoothstep(.0, .30, second - near)


def scaled(shape, size=.030, deep=.0034):
    return lambda p: shape(p) - deep * scales(p, size)


def scaly(back="5a2a1c", front="c49a62"):
    """Pale plates down the throat and belly, dark on the back."""
    def f(p, n, c):
        c = c * (.80 + .24 * scales(p, .030))[:, None]
        c = tint(c, back, smoothstep(.25, -.7, n[:, 2] - .5 * n[:, 1] * (np.abs(p[:, 0]) > .2)) * .65)
        belly = smoothstep(.085, .055, np.abs(p[:, 0]) + .012 * noise(p, 20, 442)) * smoothstep(.1, .5, n[:, 2]) * (p[:, 1] < 1.50) * (p[:, 1] > .80)
        plate = smoothstep(.0, .18, np.abs(np.mod(p[:, 1] / .034, 1) - .5))
        return tint(c, front, belly) * (1 - belly * .45 * (1 - plate))[:, None]
    return f


def kobold_head(p):
    q = p - FACE
    m = mirror(q)
    d = join(.04, ellipsoid(q, (0, .032, -.034), (.078, .068, .100)), ellipsoid(q, (0, -.034, -.010), (.066, .050, .076)))
    d = join(.03, d, cone(q * vec(1, 1.15, 1), (0, .000, .030), (0, -.020, .158), .054, .031))     # snout
    d = join(.010, d, ellipsoid(m, (.015, .000, .182), (.012, .012, .014)))
    d = cut(.003, d, ellipsoid(m, (.019, .002, .194), (.005, .005, .008)))
    low = join(.02, cone(q, (0, -.070, .020), (0, -.092, .138), .036, .021), cone(m, (.050, -.045, -.020), (.030, -.074, .050), .026, .018))
    d = join(.008, d, low)
    d = join(.012, d, cone(m, (.034, .046, .070), (.074, .058, -.010), .013, .012))                # brow
    d = cut(.008, d, ellipsoid(m, (.066, .020, .046), (.020, .017, .024)))
    d = join(.05, d, cone(p, (0, 1.35, -.035), (0, 1.53, -.014), .054, .050))
    return scaled(lambda p: d, .017, .0022)(p)


def kobold_mouth(m):
    return smoothstep(.016, .008, path(m, [(0, -.056, .165), (.022, -.052, .110), (.046, -.046, .040)], [.0, .0, .0]))


KOBOLD_TEETH = teeth([((.012, -.044, .172), (.013, -.070, .176), .0055), ((.024, -.042, .150), (.025, -.066, .151), .0058), ((.032, -.042, .122), (.033, -.062, .122), .0052),
                      ((.040, -.040, .092), (.041, -.058, .092), .0048), ((.010, -.082, .150), (.011, -.056, .156), .0050), ((.021, -.078, .134), (.024, -.054, .136), .0050),
                      ((.027, -.074, .106), (.031, -.052, .106), .0048)])


def swept_horns(p):
    m = mirror(p - FACE)
    d = path(m, [(.044, .080, -.040), (.060, .118, -.090), (.070, .138, -.150), (.070, .176, -.200)], [.022, .018, .012, .0015])
    d = d + .0022 * np.sin(length(m) * 330)
    return np.min([d, path(m, [(.074, -.004, -.050), (.104, .006, -.090)], [.014, .0015]), path(m, [(.070, -.040, -.040), (.096, -.044, -.076)], [.012, .0015])], 0)


def lizard_body(p):
    d = join(.08, ellipsoid(p, (0, 1.250, -.012), (.148, .145, .102)), ellipsoid(p, (0, 1.040, .012), (.122, .150, .108)))
    d = join(.05, d, ellipsoid(p, (0, .900, -.010), (.124, .088, .100)))
    return join(.03, d, cone(mirror(p), (.05, 1.392, -.012), (.175, 1.350, -.004), .036, .040))


TAIL = [(0, .915, -.050), (0, .820, -.170), (0, .650, -.290), (0, .450, -.390), (0, .290, -.480), (0, .230, -.580), (0, .270, -.660)]
TAIL_THICK = [.074, .062, .048, .036, .025, .015, .003]


def tail(p):
    d = path(p, TAIL, TAIL_THICK)
    return join(.03, d, ellipsoid(p, (0, .900, -.080), (.085, .075, .070)))


def tail_bones(p):
    """Mostly follows the hips, and swings a little with one leg."""
    k = smoothstep(.80, .30, p[:, 1]) * .28
    return {"hips": 1 - k, "upperleg.l": k}


def spines(points, count, size):
    """A row of spikes along a line down the back."""
    line = np.array(points, np.float64)
    at = np.linspace(0, len(line) - 1.001, count)
    i = at.astype(int)
    root = line[i] + (line[i + 1] - line[i]) * (at - i)[:, None]
    way = line[i + 1] - line[i]
    out = np.stack([0 * way[:, 0], way[:, 2], -way[:, 1]], 1)
    out *= np.where(out[:, 2:] > 0, -1, 1) / np.linalg.norm(out, axis=1)[:, None]
    spikes = []
    for j in range(count):
        big_ = size * (.55 + .45 * np.sin(np.pi * (j + .5) / count))
        spikes.append((root[j], root[j] + out[j] * big_ + np.array([0, -.35 * big_, 0]), .30 * big_))
    return lambda p: np.min([cone(p * vec(1.5, 1, 1), a, b, r, .001) / 1.5 for a, b, r in spikes], 0)


BACK = spines([(0, 1.420, -.060), (0, 1.300, -.108), (0, 1.140, -.100), (0, .980, -.092)], 7, .062)
TAIL_SPINES = spines([(0, .840, -.205), (0, .670, -.330), (0, .465, -.420), (0, .315, -.485)], 7, .050)


def harness(p):
    """Two straps crossed on the chest, with a brass ring where they meet."""
    form = lizard_body(p) - .008
    x, y = np.abs(p[:, 0]), p[:, 1]
    d = np.maximum(np.maximum(np.abs(form) - .007, np.abs(x * .80 - np.abs(y - 1.17) * .60) - .013), np.maximum(.95 - y, y - 1.41))
    return d


GOBLIN = paint("5f7236", wear=.30, dirt=.75, blotch=.14, extra=hide("7d5a34", "3f5020", goblin_mouth))
GOBLIN_BODY = paint("5f7236", wear=.30, dirt=.75, blotch=.14, extra=hide("7d5a34", "3f5020"))
ORC = paint("5a6648", wear=.35, dirt=.80, blotch=.16, extra=war_paint)
SHAMAN = paint("5a6648", wear=.35, dirt=.80, blotch=.16, extra=skull_paint)
KOBOLD = paint("874a30", wear=.45, dirt=.75, blotch=.14, extra=scaly())
KOBOLD_FACE = paint("874a30", wear=.45, dirt=.75, blotch=.14, extra=lambda p, n, c: tint(scaly()(p, n, c), "3a1212", kobold_mouth(mirror(p - FACE))))
IVORY = paint("cdbb8c", wear=.5, dirt=.7)
HORN = paint("5e4a36", wear=.9, dirt=.7, blotch=.2)
BRASS = paint("b08a3c", wear=.9, dirt=.7)

GOBLIN_EYE, GOBLIN_LOOK = eye((.036, .001, .072), .0170, "ffd21e")
ORC_EYE, ORC_LOOK = eye((.035, -.001, .080), .0125, "ff7a1e")
SHAMAN_EYE, SHAMAN_LOOK = eye((.035, -.001, .080), .0125, "4affc0")
KOBOLD_EYE, KOBOLD_LOOK = eye((.056, .021, .044), .0190, "b8f03a", .34)

# As in monsters.py. The goblin and the kobold are meant to be shown at about 0.8 of the size of the dead, and the orc larger.
WARRENS = {
    "goblin": (1.0, {"spine": 10, "chest": 11, "head": -20}, [
        big(goblin_head, 1.42, GOBLIN, bones=neck_bones, rough=.7),
        big(GOBLIN_TEETH, 1.42, IVORY, rough=.6),
        big(GOBLIN_EYE, 1.42, GOBLIN_LOOK, glow=True),
        big(ring_in_ear, 1.42, BRASS, rough=.4, metal=.6),
        Part(scrawny, GOBLIN_BODY, torso, .7),
        Part(lean_arms, GOBLIN_BODY, arms, .7),
        Part(lean_legs, GOBLIN_BODY, legs, .7),
        Part(claws, paint("3a3020", wear=.6), limbs, .5),
        Part(fit(vest, 1.02, 1.06), leather("5a3a22"), torso, .7),
        Part(one_pauldron, rusty_steel(), arms, **RUST),
        Part(wrappings, cloth("8a7a58"), limbs),
        Part(fit(rope_belt, .86, 1.0), paint("6b4a2c", wear=.7, dirt=.8), skirt),
        Part(fit(belt_bags, .92), leather("4a3522"), skirt, .6),
        Part(tied_rags, cloth("6a3a26"), skirt),
    ], 2.10),
    "orc": (1.06, {"spine": 9, "chest": 10, "head": -17}, [
        Part(orc_head, ORC, neck_bones, .7),
        Part(tusks, IVORY, rigid("head"), .5),
        Part(ORC_EYE, ORC_LOOK, rigid("head"), glow=True),
        Part(topknot, hair_of("2a201c"), rigid("head"), .75),
        Part(knot_ring, BRASS, rigid("head"), .4, .6),
        Part(burly, ORC, torso, .7),
        Part(thick_arms, ORC, arms, .7),
        Part(fit(fur, 1.12, 1.12), paint("4a3a2a", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), cape),
        Part(spiked_pauldrons, rusty_steel("5a5654", .6), arms, **RUST),
        Part(dented(fit(bracer, arm=1.40), 433), rusty_steel("5a5654", .6), arms, **RUST),
        Part(fit(breeches, 1.12, 1.12), cloth("4a3a2c"), legs),
        Part(fur_boots, paint("4a3526", wear=.7, dirt=.65, blotch=.15, extra=fur_paint), legs, .7),
        Part(fit(rags, 1.26, 1.26), cloth("5a2018"), skirt),
        Part(fit(wide_belt, 1.26, 1.34), leather("35241a"), skirt, .6),
        Part(skull_buckle, paint("b0a27c", wear=.5, dirt=.8), skirt, .7),
    ], 1.96),
    "kobold": (1.0, {"spine": 12, "chest": 12, "head": -24}, [
        big(kobold_head, 1.34, KOBOLD_FACE, bones=neck_bones, rough=.6),
        big(KOBOLD_TEETH, 1.34, IVORY, rough=.6),
        big(KOBOLD_EYE, 1.34, KOBOLD_LOOK, glow=True),
        big(swept_horns, 1.34, HORN, rough=.6),
        Part(scaled(lizard_body), KOBOLD, torso, .6),
        Part(scaled(lean_arms), KOBOLD, arms, .6),
        Part(scaled(lean_legs), KOBOLD, legs, .6),
        Part(scaled(tail), KOBOLD, tail_bones, .6),
        Part(BACK, HORN, torso, .6),
        Part(TAIL_SPINES, HORN, tail_bones, .6),
        Part(claws, paint("2e2620", wear=.6), limbs, .5),
        Part(harness, leather("4a3020"), torso, .6),
        Part(fit(rope_belt, .80), paint("6b4a2c", wear=.7, dirt=.8), skirt),
        Part(tied_rags, cloth("4a4632"), skirt),
    ], 2.05, -.72),
    "goblin_archer": (1.0, {"spine": 9, "chest": 9, "head": -17}, [
        big(goblin_head, 1.42, GOBLIN, bones=neck_bones, rough=.7),
        big(GOBLIN_TEETH, 1.42, IVORY, rough=.6),
        big(GOBLIN_EYE, 1.42, GOBLIN_LOOK, glow=True),
        big(hood_up, 1.42, cloth("3d4a34")),
        Part(scrawny, GOBLIN_BODY, torso, .7),
        Part(lean_arms, GOBLIN_BODY, arms, .7),
        Part(lean_legs, GOBLIN_BODY, legs, .7),
        Part(claws, paint("3a3020", wear=.6), limbs, .5),
        Part(fit(vest, 1.02, 1.06), leather("4a3a28"), torso, .7),
        Part(wrappings, cloth("6a6248"), limbs),
        Part(quiver, leather("5a351d"), rigid("chest"), .6),
        Part(arrows, paint("a89a78", wear=.5), rigid("chest")),
        Part(fit(rope_belt, .86, 1.0), paint("6b4a2c", wear=.7, dirt=.8), skirt),
        Part(tied_rags, cloth("3d4a34"), skirt),
    ], 2.10),
    "orc_shaman": (1.03, {"spine": 11, "chest": 11, "head": -20}, [
        Part(orc_head, SHAMAN, neck_bones, .7),
        Part(tusks, IVORY, rigid("head"), .5),
        Part(SHAMAN_EYE, SHAMAN_LOOK, rigid("head"), glow=True),
        Part(headband, leather("5a2a1c"), rigid("head"), .7),
        Part(antlers, paint("6a5638", wear=.8, dirt=.7, blotch=.15), rigid("head"), .7),
        Part(burly, SHAMAN, torso, .7),
        Part(thick_arms, SHAMAN, arms, .7),
        Part(fit(fur, 1.16, 1.25), paint("5a5248", wear=.6, dirt=.7, blotch=.15, extra=fur_paint), cape),
        Part(lambda p: necklace(p - vec(0, .0, .062)), IVORY, rigid("chest"), .7),
        Part(fit(lambda p: long_skirt(p, .22, .16, 9), 1.24, 1.24), cloth("463528"), gown),
        Part(fit(rags, 1.42, 1.42), cloth("2c5048"), gown),
        Part(fit(wide_belt, 1.30, 1.38), leather("35241a"), skirt, .6),
        Part(fit(belt_bags, 1.34, 1.34), leather("5a4028"), skirt, .6),
        Part(fur_boots, paint("4a3526", wear=.7, dirt=.65, blotch=.15, extra=fur_paint), legs, .7),
    ], 2.05),
}


if __name__ == "__main__":
    make(WARRENS, MOVES)
