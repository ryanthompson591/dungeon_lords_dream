"""Sculpts the carved rock of the tunnels, and paints the rock and earth textures.

The rock is made of 4 m blocks, each centred on a corner where four map tiles meet, one for every combination of
open and solid tiles. All blocks share one stone pattern that repeats every 8 m, so neighbours always line up.
scripts/tunnel_mesh.gd puts them together. Run: python tunnels.py
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy import ndimage
from skimage import measure

from glb import Glb
from sdf import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "tunnels")
TILE, HEIGHT, STEP = 4.0, 2.4, 0.16
WALL = 0.5  # How far the rock reaches into an open tile.
REPEAT = 8  # Metres before the stone pattern repeats.
FINE = 0.04


def outline(mask):
    """Distance into the open part of the plan, with rounded corners. Bits: 1 = -x-z, 2 = +x-z, 4 = -x+z, 8 = +x+z open."""
    a = np.arange(-TILE, TILE + FINE / 2, FINE)
    x, z = np.meshgrid(a, a, indexing="ij")
    solid = ((mask >> ((x > 0) * 1 + (z > 0) * 2)) & 1) == 0
    if not solid.any():
        return None
    inner = ndimage.distance_transform_edt(~solid) * FINE > WALL + .7
    if not inner.any():
        return np.full(x.shape, -9, F)
    return (.7 - np.where(inner, -ndimage.distance_transform_edt(inner), ndimage.distance_transform_edt(~inner)) * FINE).astype(F)


def rock_field(plan):
    def f(p):
        x, y, z = p.T
        world = p
        if plan is None:
            w = np.full(len(p), 9, F)
        else:
            at = np.stack([(p[:, 0] - f.shift[0] + TILE) / FINE, (p[:, 2] - f.shift[1] + TILE) / FINE])
            w = ndimage.map_coordinates(plan, at, order=1, mode="nearest")
        # Rough-hewn blocks: each stone sticks out by its own amount, with cracks between.
        bend = np.stack([noise(world, .5, s, (4, 999, 4)) for s in (1, 2, 3)], 1) * F(.35)
        near, second, ident = cells(world + bend, (1.25, 1.7, 1.25), 11, (10, 999, 10))
        crack = smoothstep(.0, .16, second - near)
        stone = .26 * (ident - .5) + .13 * (crack - 1) + .07 * noise(world, 2, 5, (16, 999, 16))
        lean = .16 * smoothstep(1.0, HEIGHT, y) - .14 * smoothstep(.7, 0, y)
        wall = w + lean - stone * smoothstep(-.05, .35, y)
        top = y - HEIGHT - .12 * noise(world, .75, 7, (6, 999, 6)) - .10 * (ident - .5) - .05 * (crack - 1)
        rock = cut(.32, wall, -top)
        # Trodden earth with a few half-buried stones.
        fn, fs, fid = cells(world * vec(1, 0, 1) + vec(0, .5, 0), (1.5, 1, 1.5), 31, (12, 999, 12))
        slab = .055 * smoothstep(.62, .3, fn) * (fid > .55)
        floor = y - .05 * noise(world, .5, 8, (4, 999, 4)) - .02 * noise(world, 2.5, 9, (20, 999, 20)) - slab + .05
        return join(.28, rock, floor)
    return f


def block(job):
    mask, px, pz = job
    plan = outline(mask)
    f = rock_field(plan)
    f.shift = (px * TILE, pz * TILE)
    n = round(TILE / STEP)
    a = (np.arange(n + 1) * STEP - TILE / 2).astype(F)
    ys = np.arange(-.48, HEIGHT + .65, STEP, F)
    g = np.stack(np.meshgrid(a + F(f.shift[0]), ys, a + F(f.shift[1]), indexing="ij"), -1).reshape(-1, 3)
    d = f(g).reshape(n + 1, len(ys), n + 1)
    v, tri, _, _ = measure.marching_cubes(d, 0.0, spacing=(STEP,) * 3)
    v = (v + vec(a[0] + f.shift[0], ys[0], a[0] + f.shift[1])).astype(F)
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
    nrm = sum(e * f(v + e * F(.035))[:, None] for e in k)
    nrm /= np.maximum(length(nrm), 1e-9)[:, None]
    ao = 1.0
    for h, s in ((.12, .4), (.35, .4), (.9, .5)):
        ao = ao - s * np.clip((h - f(v + nrm * F(h))) / h, 0, 1)
    ground = smoothstep(.45, .8, nrm[:, 1]) * smoothstep(.5, .25, v[:, 1])
    top = smoothstep(HEIGHT - .5, HEIGHT - .12, v[:, 1]) * smoothstep(.2, .7, nrm[:, 1])
    color = np.stack([np.clip(ao, 0, 1), ground, top, np.ones(len(v))], 1)
    return "block_%d_%d_%d" % (mask, px, pz), v - vec(f.shift[0], 0, f.shift[1]), nrm, color, tri


def blocks():
    jobs = [(m, x, z) for m in range(16) for x in (0, 1) for z in (0, 1)]
    out = Glb()
    out.json["meshes"] = []
    out.json["materials"] = [{"name": "rock"}]
    with ProcessPoolExecutor(4) as pool:
        for name, v, n, c, tri in pool.map(block, jobs):
            A = 34962
            out.json["meshes"].append({"name": name, "primitives": [{"material": 0, "indices": out.add(tri.ravel(), "SCALAR", 5125, 34963), "attributes": {
                "POSITION": out.add(v, "VEC3", target=A), "NORMAL": out.add(n, "VEC3", target=A),
                "COLOR_0": out.add((c * 255).round(), "VEC4", 5121, A, normalized=True)}}]})
            out.json["nodes"].append({"name": name, "mesh": len(out.json["nodes"])})
    out.json["scenes"] = [{"nodes": list(range(len(jobs)))}]
    out.save(os.path.join(OUT, "blocks.glb"))
    print("blocks", out.size // 1024, "KB")


# Tiling textures, 1 = 4 m across

def texture(job):
    name, size = job
    u, v = np.meshgrid(np.arange(size) / size, np.arange(size) / size)
    p = np.stack([u.ravel(), v.ravel(), np.zeros(size * size)], 1).astype(F)
    tile = lambda s, seed, stretch=1: noise(p, (s, s * stretch, 1), seed, (s, s * stretch, 1))
    warp = p + np.stack([tile(6, 1), tile(6, 2), 0 * u.ravel()], 1) * F(.03)
    if name == "rock":
        a, b, i = cells(warp, (9, 14, 1), 3, (9, 14, 1))
        c, d, j = cells(warp, (26, 34, 1), 5, (26, 34, 1))
        crack, small = smoothstep(0, .13, b - a), smoothstep(0, .2, d - c)
        h = .5 * i * crack + .35 * crack + .22 * j * small + .16 * small + .10 * tile(40, 6) + .04 * tile(110, 7) + .25 * tile(7, 8)
        base = mix(hexcol("6b4a36"), hexcol("8a6a4c"), (i * .6 + j * .4)[:, None])
        base = tint(base, "4f3f45", smoothstep(-.1, .6, tile(5, 9)) * .7)
        base = tint(base, "a07850", smoothstep(.3, .7, tile(9, 10)) * .5)
        base = base * (.6 + .4 * crack * (.6 + .4 * small))[:, None] * (1 + .07 * tile(90, 11))[:, None]
        depth = .020
    else:
        a, b, i = cells(warp, (34, 34, 1), 3, (34, 34, 1))
        peb = smoothstep(.42, .2, a) * (i > .86)
        h = .5 * peb + .4 * tile(8, 4) + .28 * tile(24, 5) + .16 * tile(70, 6) + .1 * tile(150, 7)
        base = mix(hexcol("4f3826"), hexcol("73543a"), (.5 + .5 * tile(7, 8) + .3 * tile(24, 5))[:, None].clip(0, 1))
        base = mix(base, hexcol("7d6850"), (peb * .7)[:, None]) * (1 + .10 * tile(70, 6) + .05 * tile(150, 7))[:, None]
        depth = .006
    h = h.reshape(size, size)
    # Light the texture softly from its own height, so detail survives in dim places.
    cavity = h - ndimage.gaussian_filter(h, size / 170, mode="wrap")
    base = base.reshape(size, size, 3) * (1 + np.clip(cavity * 1.1, -.45, .4))[..., None]
    px = 1 / size
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px) * depth
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px) * depth
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    n /= np.sqrt((n * n).sum(-1, keepdims=True))
    for kind, img in (("color", base), ("normal", n * .5 + .5)):
        Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, "%s_%s.png" % (name, kind)))
    return name


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(2) as pool:
        print(list(pool.map(texture, [("rock", 1024), ("earth", 1024)])))
    if "textures" not in sys.argv:
        blocks()
