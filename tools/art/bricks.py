"""Lays the brick walls and paved floors of the lower halls, and paints their textures.

The pieces fit together exactly as the rock blocks of tunnels.py do: 4 m blocks, each centred on a corner where four map
tiles meet, one for every combination of open and solid tiles. Every brick is a real one that sticks out by its own
amount. scripts/tunnel_mesh.gd puts them together. Run: python bricks.py
"""
import os

import numpy as np
from PIL import Image
from scipy import ndimage

from glb import Glb
from sdf import *
from tunnels import HEIGHT, OUT, TILE, WALL

LONG, HIGH, GAP = .5, .25, .035  # A brick and its mortar, in metres.
EDGE = .022  # How far a brick's edges are worn back.
COPING = .16
LINES = [-TILE / 2, -WALL, WALL, TILE / 2]  # Walls only ever stand on the inner two of these.


def luck(*key):
    """A number from 0 to 1 that is the same for the same brick wherever it is asked for."""
    h = 2166136261
    for k in key:
        h = ((h ^ (int(k) & 0xFFFF)) * 16777619) & 0xFFFFFFFF
        h ^= h >> 15
    return ((h * 2246822519) & 0xFFFFFFFF) / 2 ** 32


class Mesh:
    def __init__(self):
        self.v, self.n, self.c, self.tri = [], [], [], []

    def face(self, corners, normal, color):
        """Four corners in order around the edge. Color: shade, floor, top, tone; one for all or one for each corner."""
        p = np.array(corners, float)
        first = len(self.v)
        self.v += list(p)
        self.n += [np.array(normal, float) / np.linalg.norm(normal)] * 4
        self.c += list(color) if np.ndim(color) == 2 else [color] * 4
        flip = np.cross(p[1] - p[0], p[2] - p[0]) @ np.array(normal, float) < 0
        for t in ((0, 1, 2), (0, 2, 3)):
            self.tri.append([first + i for i in (t[::-1] if flip else t)])


def is_open(mask):
    """Which of the nine parts of the block are open: a part is only open if every tile it touches is."""
    sides = ((0,), (0, 1), (1,))
    return [[all(mask >> (x + 2 * z) & 1 for x in sides[i] for z in sides[j]) for j in range(3)] for i in range(3)]


def walls(open_):
    """Straight walls as (axis they run along, where they stand, which way they face, from, to, corner at each end)."""
    def at(axis, along, across):
        return open_[along][across] if axis == 0 else open_[across][along]
    for axis in (0, 1):
        for line in (1, 2):
            for faces in (-1, 1):
                front, back = (line, line - 1) if faces > 0 else (line - 1, line)
                parts = [at(axis, i, front) and not at(axis, i, back) for i in range(3)]
                i = 0
                while i < 3:
                    if not parts[i]:
                        i += 1
                        continue
                    j = i
                    while j + 1 < 3 and parts[j + 1]:
                        j += 1
                    ends = ["on" if end in (0, 3) else "out" if at(axis, beyond, front) else "in"
                            for end, beyond in ((i, i - 1), (j + 1, min(j + 1, 2)))]
                    yield axis, LINES[line], faces, LINES[i], LINES[j + 1], ends
                    i = j + 1


def lay_wall(m, wall, shift):
    axis, line, faces, start, end, ends = wall
    normal = np.array([0, 0, faces] if axis == 0 else [faces, 0, 0], float)
    along = np.array([1, 0, 0] if axis == 0 else [0, 0, 1], float)
    name = (axis, round((line + shift[1 - axis]) * 2) % 16, faces)

    def point(s, y, out):
        p = along * s + normal * (line * faces + out)
        p[1] = y
        return p

    def shade(s, y):
        corner = min([abs(s - e) for e, kind in ((start, ends[0]), (end, ends[1])) if kind == "in"] + [9])
        return float((.45 + .55 * smoothstep(-.1, .9, y)) * (.6 + .4 * smoothstep(0, .8, corner)))

    # The mortar, in steps so that it can sink along with the bricks.
    cuts = np.linspace(start, end, round((end - start) / .5) + 1)
    for a, b in zip(cuts, cuts[1:]):
        m.face([point(a, -.06, 0), point(b, -.06, 0), point(b, HEIGHT, 0), point(a, HEIGHT, 0)], normal,
               [[shade(a, 0) * .55, 0, 0, .3], [shade(b, 0) * .55, 0, 0, .3], [.6 * shade(b, 9), 0, 0, .3], [.6 * shade(a, 9), 0, 0, .3]])

    def brick(s0, s1, low, high, out, tone, lid=False):
        """s0 and s1 are the ends of the whole brick; it is cut where the wall stops."""
        a, b = max(s0 + GAP / 2, start), min(s1 - GAP / 2, end)
        worn = [0 if kind == "on" and cut else EDGE for kind, cut in ((ends[0], s0 + GAP / 2 < start), (ends[1], s1 - GAP / 2 > end))]
        if ends[0] == "out" and s0 <= start + .01:
            a = start - out
        if ends[1] == "out" and s1 >= end - .01:
            b = end + out
        if b - a < .05:
            return
        back = [point(a, low, 0), point(b, low, 0), point(b, high, 0), point(a, high, 0)]
        front = [point(a + worn[0], low + EDGE, out), point(b - worn[1], low + EDGE, out),
                 point(b - worn[1], high - EDGE, out), point(a + worn[0], high - EDGE, out)]
        lit = [shade(s, y) for s, y in ((a, low), (b, low), (b, high), (a, high))]
        m.face(front, normal, [[l, 0, 0, tone] for l in lit])
        up = np.array([0, 1.0, 0])
        for i, way in ((1, along), (2, up), (3, -along)):  # Nobody sees a brick from below.
            if i != 2 and not worn[i == 1]:
                continue
            k = (i + 1) % 4
            m.face([front[i], front[k], back[k], back[i]], way + normal * .5,
                   [[lit[i] * f, 0, 0, tone] for f in ((1, 1, .9, .9) if lid else (1, 1, .6, .6))])

    offset = shift[axis]
    courses = round((HEIGHT - COPING) / HIGH)
    high = (HEIGHT - COPING) / courses
    for c in range(courses):
        slip = LONG / 2 * (c % 2)
        for k in range(int(np.floor((start + offset - slip) / LONG)), int(np.ceil((end + offset - slip) / LONG))):
            key = name + (c, k % 16)
            if luck(*key, 1) < .025:
                continue  # Fallen out.
            s0 = k * LONG + slip - offset
            out = .055 + .05 * luck(*key, 2) + (.05 if luck(*key, 3) > .95 else 0)
            brick(s0, s0 + LONG, c * high + GAP / 2, (c + 1) * high - GAP / 2, out, .5 + .5 * luck(*key, 4))
    # A row of bricks on end along the top.
    for k in range(int(np.floor((start + offset) / HIGH)), int(np.ceil((end + offset) / HIGH))):
        key = name + (99, k % 32)
        s0 = k * HIGH - offset
        brick(s0, s0 + HIGH, HEIGHT - COPING, HEIGHT + .03 + .02 * luck(*key, 2), .15 + .02 * luck(*key, 3), .55 + .4 * luck(*key, 4), True)


def block(mask, px, pz):
    m = Mesh()
    open_ = is_open(mask)
    a = np.arange(-TILE / 2, TILE / 2 + .01, .25)
    part = lambda x: 0 if x < -WALL else 1 if x < WALL else 2
    solid = np.array([[not open_[part(x)][part(z)] for z in a[:-1] + .125] for x in a[:-1] + .125])
    xs, zs = np.nonzero(solid)

    def shade(x, z):
        if not len(xs):
            return 1.0
        dx = np.maximum(np.maximum(a[xs] - x, x - a[xs + 1]), 0)
        dz = np.maximum(np.maximum(a[zs] - z, z - a[zs + 1]), 0)
        return float(.4 + .6 * smoothstep(0, .9, np.hypot(dx, dz).min()))

    for i in range(len(a) - 1):
        for j in range(len(a) - 1):
            around = [(a[i], a[j]), (a[i + 1], a[j]), (a[i + 1], a[j + 1]), (a[i], a[j + 1])]
            if not solid[i, j]:
                m.face([(x, 0, z) for x, z in around], (0, 1, 0), [[shade(x, z), 1, 0, 1] for x, z in around])
    for i in range(0, len(a) - 1, 2):
        for j in range(0, len(a) - 1, 2):
            if solid[i, j]:
                m.face([(x, HEIGHT, z) for x, z in ((a[i], a[j]), (a[i + 2], a[j]), (a[i + 2], a[j + 2]), (a[i], a[j + 2]))],
                       (0, 1, 0), [.95, 0, 1, 1])
    for w in walls(open_):
        lay_wall(m, w, (px * TILE, pz * TILE))
    return m


def blocks():
    out = Glb()
    out.json["meshes"] = []
    out.json["materials"] = [{"name": "brick"}]
    array, element = 34962, 34963
    for mask in range(16):
        for px in (0, 1):
            for pz in (0, 1):
                m = block(mask, px, pz)
                name = "block_%d_%d_%d" % (mask, px, pz)
                out.json["meshes"].append({"name": name, "primitives": [{"material": 0, "indices": out.add(np.array(m.tri), "SCALAR", 5123, element), "attributes": {
                    "POSITION": out.add(np.array(m.v), "VEC3", target=array), "NORMAL": out.add(np.array(m.n), "VEC3", target=array),
                    "COLOR_0": out.add((np.clip(m.c, 0, 1) * 255).round(), "VEC4", 5121, array, normalized=True)}}]})
                out.json["nodes"].append({"name": name, "mesh": len(out.json["nodes"])})
    out.json["scenes"] = [{"nodes": list(range(64))}]
    out.save(os.path.join(OUT, "bricks.glb"))
    print("bricks", out.size // 1024, "KB")


# Tiling textures, 1 = 4 m across

def slabs(size, rows=6):
    """Rows of flagstones of different lengths: how far each spot is from its stone's edge, and the stone's number."""
    u, v = np.meshgrid(np.arange(size) / size, np.arange(size) / size)
    p = np.stack([u.ravel(), v.ravel(), 0 * u.ravel()], 1).astype(F)
    u = (u + .004 * noise(p, (14, 14, 1), 1, (14, 14, 1)).reshape(size, size)) % 1
    v = (v + .004 * noise(p, (14, 14, 1), 2, (14, 14, 1)).reshape(size, size)) % 1
    row = np.minimum((v * rows).astype(int), rows - 1)
    edge = np.minimum(v * rows - row, row + 1 - v * rows) / rows
    ident = np.zeros((size, size))
    for r in range(rows):
        lengths = np.array([.7 + .8 * luck(r, i, 5) for i in range(5)])
        ends = np.cumsum(lengths / lengths.sum())
        x = (u + luck(r, 9)) % 1
        which = np.minimum(np.searchsorted(ends, x), 4)
        near = np.minimum(ends[which] - x, x - (ends[which] - lengths[which] / lengths.sum()))
        here = row == r
        edge[here] = np.minimum(edge, near)[here]
        ident[here] = np.array([luck(r, i, 7) for i in range(5)])[which][here]
    return edge.ravel(), ident.ravel()


def texture(name, size=1024):
    u, v = np.meshgrid(np.arange(size) / size, np.arange(size) / size)
    p = np.stack([u.ravel(), v.ravel(), np.zeros(size * size)], 1).astype(F)
    tile = lambda s, seed: noise(p, (s, s, 1), seed, (s, s, 1))
    if name == "clay":
        a, _, i = cells(p, (60, 60, 1), 3, (60, 60, 1))
        pit = smoothstep(.34, .15, a) * (i > .72)
        h = .30 * tile(24, 4) + .22 * tile(60, 5) + .14 * tile(150, 6) - .55 * pit
        base = mix(hexcol("7d4433"), hexcol("9c5f45"), (.5 + .5 * tile(9, 7) + .3 * tile(30, 8))[:, None].clip(0, 1))
        base = tint(base, "57413c", smoothstep(.1, .7, tile(6, 9)) * .7)
        base = tint(base, "b08a6c", smoothstep(.35, .8, tile(18, 10)) * .4)
        base = base * (1 - .4 * pit + .10 * tile(110, 11))[:, None]
        depth = .008
    else:
        edge, ident = slabs(size)
        stone = smoothstep(.002, .010, edge)
        h = .9 * stone + .25 * ident * stone + .22 * tile(12, 4) + .16 * tile(40, 5) + .08 * tile(130, 6)
        base = mix(hexcol("5d5650"), hexcol("877b6c"), (ident * .75 + .25 * tile(9, 7) + .12)[:, None].clip(0, 1))
        base = tint(base, "6f5a48", smoothstep(0, .7, tile(7, 9)) * .5)
        base = base * (1 + .09 * tile(90, 11) + .07 * tile(30, 12))[:, None]
        base = mix(hexcol("2c2723"), base, stone[:, None])
        depth = .010
    h = h.reshape(size, size)
    cavity = h - ndimage.gaussian_filter(h, size / 170, mode="wrap")
    base = base.reshape(size, size, 3) * (1 + np.clip(cavity * .8, -.4, .3))[..., None]
    px = 1 / size
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px) * depth
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px) * depth
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    n /= np.sqrt((n * n).sum(-1, keepdims=True))
    for kind, img in (("color", base), ("normal", n * .5 + .5)):
        Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, "%s_%s.png" % (name, kind)))


if __name__ == "__main__":
    texture("clay")
    texture("paving")
    blocks()
