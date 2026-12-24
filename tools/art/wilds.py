"""Sculpts what grows and lies around the town: pines, dead trees, boulders and mountains.

There are hundreds of these, so they are light and have no textures of their own. scripts/scenery.gdshader paints
them with the ground's grass and rock, going by the color of each corner: red is how leafy it is, green how much
light reaches it, blue how much it is bark. Sizes are for a tree about 1 tall; the town makes them larger.
Run: python wilds.py [names...]
"""
import os
import sys

import mesh
from glb import Glb
from props import OUT
from sdf import *

STONE, LEAF, BARK = (0, 0, 0), (1, 0, 0), (0, 0, 1)


def pine(seed, tall=1.12, wide=.30, tiers=6, lean=.05, bare=.16):
    """Ragged tiers of drooping branches on a trunk that gave up growing straight."""
    def bend(p):
        q = p.copy()
        y = np.clip(p[:, 1] / tall, 0, 1.2)
        q[:, 0] -= lean * np.sin(y * 3 + seed)
        q[:, 2] -= lean * .7 * np.sin(y * 4 + seed * 2)
        return q

    def leaves(p):
        q = bend(p)
        a, r = np.arctan2(q[:, 0], q[:, 2]), np.hypot(q[:, 0], q[:, 2])
        d = np.full(len(p), 9, F)
        for i in range(tiers):
            k = i / (tiers - 1)
            low, high = bare + (tall - bare) * (k * .80), bare + (tall - bare) * min(k * .80 + .36, 1.0)
            reach = wide * (1 - k) ** .8 * (1 + .12 * np.sin(i * 5 + seed)) + .045
            count = 7 - i // 2
            fingers = np.abs(np.sin(a * count / 2 + i * 1.3 + seed)) ** 1.5
            reach = reach * (.66 + .42 * fingers + .10 * np.sin(a * 2 + i * 2 + seed))
            y = q[:, 1] + .16 * r * fingers
            slope = (high - low) / reach
            side = (r - reach * np.clip((high - y) / (high - low), 0, 1.3)) / np.sqrt(1 + 1 / slope ** 2)
            under = low - y + .22 * np.maximum(reach * .75 - r, 0)
            d = np.minimum(d, np.maximum(side, under))
        return (d + .012 * noise(p, 16, seed)) * .6
    trunk = lambda p: cone(bend(p), (0, -.10, 0), (0, tall * .8, 0), .042, .012) + .004 * noise(p, 20, seed)
    return [(leaves, LEAF), (trunk, BARK)]


def dead(seed, tall=1.0):
    """A bare tree with grasping branches."""
    rng = np.random.default_rng(seed)
    limbs = []

    def grow(at, way, long, thick, depth):
        points, radii = [at], [thick]
        for i in range(3):
            way = way + rng.normal(0, .30, 3) + np.array([0, .10, 0])
            way /= np.linalg.norm(way)
            at = at + way * long / 3
            points.append(at)
            radii.append(thick * (1 - .24 * (i + 1)))
            if depth and i:
                side = rng.normal(0, 1, 3) * (1, .35, 1)
                grow(at, way * .45 + side / np.linalg.norm(side) * .8, long * .62, thick * .60, depth - 1)
        limbs.append((points, radii))
    grow(np.array([0, -.08, 0]), np.array([0, 1, 0]), tall * .62, .062, 2)
    for i in range(5):  # Roots
        a = i * 2 * np.pi / 5 + seed
        limbs.append(([(0, .08, 0), (np.sin(a) * .08, .02, np.cos(a) * .08), (np.sin(a) * .17, -.06, np.cos(a) * .17)], [.035, .028, .010]))

    def wood(p):
        d = np.full(len(p), 9, F)
        for points, radii in limbs:
            d = join(.012, d, path(p, points, [max(r, .008) for r in radii]))
        return d + .004 * noise(p, 18, seed)
    return [(wood, BARK)]


def oak(seed):
    """A squat, heavy tree in full leaf."""
    rng = np.random.default_rng(seed)
    clumps = [(rng.uniform(-.21, .21), rng.uniform(.50, .84), rng.uniform(-.21, .21), rng.uniform(.13, .20)) for _ in range(10)]

    def leaves(p):
        d = np.full(len(p), 9, F)
        for x, y, z, r in clumps:
            d = join(.03, d, ellipsoid(p, (x, y, z), (r, r * .72, r)))
        return (d + .035 * noise(p, 9, seed) + .012 * noise(p, 24, seed)) * .7

    def trunk(p):
        d = path(p, [(0, -.08, 0), (.03, .20, .01), (-.01, .48, 0)], [.080, .052, .045])
        for x, y, z, r in clumps[:5]:
            d = join(.02, d, path(p, [(.02, .28, 0), (x * .6, .46, z * .6), (x, y, z)], [.036, .026, .012]))
        return d + .006 * noise(p, 16, seed)
    return [(leaves, LEAF), (trunk, BARK)]


def boulder(seed, half):
    """Split, squared-off rock."""
    def f(p):
        q = rotate(p, (0, half[1] * .45, 0), x=8 * np.sin(seed), y=seed * 40, z=10 * np.cos(seed * 2))
        d = box(q, half, .02)
        for i in range(5):  # Chipped corners
            a, b = seed * 3 + i * 1.9, .35 + .5 * np.sin(i * 2.3 + seed)
            way = vec(np.cos(a) * np.cos(b), np.sin(b), np.sin(a) * np.cos(b))
            d = np.maximum(d, q @ way - np.abs(way * vec(*half)).sum() * .68)
        return (d + .020 * noise(p, 7, seed) + .008 * noise(p, 18, seed)) * .8
    return [(f, STONE)]


def peak(seed, tall, wide=.92, trees=False):
    """A mountain with ridges running down from its top, and woods round its feet."""
    def f(p):
        a, r = np.arctan2(p[:, 0], p[:, 2]), np.hypot(p[:, 0], p[:, 2])
        flat = p * vec(1, .35, 1)
        bend = a + .5 * noise(flat, 1.6, seed)
        ridge = np.abs(np.sin(bend * 2.5 + seed)) * .6 + np.abs(np.sin(bend * 5.5 + seed * 2)) * .25
        k = np.clip(1 - r / (wide * (.74 + .34 * ridge)), 0, 1)
        h = tall * (k ** 1.25) * (1 + .20 * noise(flat, 2.6, seed + 1)) + .05 * noise(p, 5, seed + 2) * k - .11 * smoothstep(.05, .0, k)
        shelf = .10 * np.abs(np.mod(h / .19 + .4 * noise(flat, 3, seed + 3), 1) - .5) * smoothstep(0, .4, k)
        return np.maximum((p[:, 1] - h - shelf) * .42, -.08 - p[:, 1])
    parts = [(f, STONE)]
    if trees:
        rng = np.random.default_rng(seed)
        spots = [(rng.uniform(0, 2 * np.pi), rng.uniform(.62, .86), rng.uniform(.12, .20)) for _ in range(16)]

        def woods(p):
            d = np.full(len(p), 9, F)
            for a, r, t in spots:
                x, z = np.sin(a) * r, np.cos(a) * r
                d = np.minimum(d, cone(p, (x, .02, z), (x, .06 + t, z), t * .36, .006))
            return d + .008 * noise(p, 14, seed)
        parts.append((woods, LEAF))
    return parts


# The parts, half the width, the height, faces, and the step it is sculpted with.
WILDS = {
    "pine_a": (pine(1), .46, 1.25, 620, .013), "pine_b": (pine(4, 1.05, .34, 5, .07, .12), .50, 1.2, 620, .013), "pine_c": (pine(9, 1.18, .24, 7, .06, .22), .42, 1.3, 620, .013),
    "oak": (oak(3), .50, 1.1, 700, .013), "dead_a": (dead(5), .75, 1.35, 600, .009), "dead_b": (dead(12), .75, 1.35, 600, .009),
    "rock_a": (boulder(1, (.15, .055, .13)), .26, .2, 90, .008), "rock_b": (boulder(2, (.17, .13, .15)), .32, .36, 150, .010), "rock_c": (boulder(6, (.23, .11, .16)), .36, .32, 150, .010),
    "peak_a": (peak(2, 1.75), 1.15, 2.4, 1100, .026), "peak_b": (peak(5, 2.1, trees=True), 1.15, 2.8, 1300, .026), "peak_c": (peak(8, 1.45, trees=True), 1.15, 2.1, 1200, .026),
}


def save(name):
    shapes, wide, tall, count, step = WILDS[name]
    parts = [Part(f, None) for f, _ in shapes]
    s = mesh.Sculpture(parts, (-wide, -.12, -wide), (wide, tall, wide))
    v, f, _ = mesh.simplify(*s.surface(step), count)
    n = s.outward_normals(v, f)
    _, which = s._map("field", v)
    s.pool.shutdown()
    color = np.array([c for _, c in shapes], F)[which]
    big = 3.0 if name.startswith("peak") else 1.0
    shade = occlusion(parts, v + n * F(.004), n, .16 * big) * (.55 + .45 * smoothstep(-.7, .3, n[:, 1]))
    color[:, 1] = shade
    out = Glb()
    A = 34962
    out.json["meshes"] = [{"name": name, "primitives": [{"attributes": {
        "POSITION": out.add(v, "VEC3", target=A), "NORMAL": out.add(n, "VEC3", target=A),
        "COLOR_0": out.add(np.round(np.concatenate([color, np.ones((len(v), 1))], 1) * 255), "VEC4", 5121, A, True)},
        "indices": out.add(f.ravel(), "SCALAR", 5125, 34963)}]}]
    out.json["nodes"].append({"name": name, "mesh": 0})
    out.json["scenes"] = [{"nodes": [0]}]
    out.save(OUT % ("town", name))
    print(name, len(f), "faces")


if __name__ == "__main__":
    for name in sys.argv[1:] or WILDS:
        save(name)
