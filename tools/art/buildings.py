"""Sculpts the town: crooked houses of stone, timber and old shingles, and the mouth of the cave.

Everything here is in metres, with the front facing +z. A building stands on 6 by 6 m of ground.
Run: python buildings.py [quick] [names...]
"""
import os
import sys

import mesh
from sdf import *
from sdf import _hash
from props import OUT, grain, rusty

K = 4.0  # Sculpted at a quarter size, so that dirt, worn edges and shadows come out as large as they should on a building.

LIGHTER = F(1.35)


def pick(*ids, seed=0):
    """A steady random number from 0 to 1 for each set of whole numbers."""
    i = np.stack([np.asarray(a, F) for a in ids] + [np.zeros_like(ids[0], F)] * (3 - len(ids)), 1)
    return _hash(i, None, seed)


def place(p, at, turn=0, lean=0):
    """Into the frame of something standing at a point, its front turned that many degrees from +z towards +x."""
    return rotate(p, at, y=turn, z=lean)


class Piece:
    def __init__(self, shape, color, extra=None, rough=.95, metal=0.0, glow=False, **k):
        self.shape, self.color, self.extra, self.rough, self.metal, self.glow = shape, color, extra, rough, metal, glow
        self.k = {"wear": .5, "dirt": .8, "blotch": .14, **k}

    def turned(self, degrees):
        """The same piece turned about the middle of the plot."""
        shape = self.shape
        self.shape = lambda p: shape(rotate(p, (0, 0, 0), y=degrees))
        return self

    def part(self, warp):
        extra = self.extra and (lambda p, n, c: self.extra(warp(p * F(K)), n, c))
        look = paint(self.color, extra=lambda p, n, c: LIGHTER * (extra(p, n, c) if extra else c), **self.k)
        if self.glow:
            look = lambda p, n, ao, edge: self.extra(warp(p * F(K)), n, np.tile(hexcol(self.color), (len(p), 1)))
        return Part(lambda p: self.shape(warp(p * F(K))) * F(.92 / K), look, None, self.rough, self.metal, self.glow)


def crooked(seed, lean=(0, 0), much=.10):
    """Nothing here was built with a level."""
    def f(p):
        y = np.clip(p[:, 1], 0, 9)
        q = p.copy()
        q[:, 0] += lean[0] * y + much * noise(p, .42, seed) * smoothstep(.2, 2.5, y)
        q[:, 2] += lean[1] * y + much * noise(p, .42, seed + 1) * smoothstep(.2, 2.5, y)
        q[:, 1] += much * .7 * noise(p * vec(1, 0, 1), .5, seed + 2) * smoothstep(.8, 2.5, y)
        return q
    return f


# Timber

def beams(*lines, w=.11):
    """Squared beams, each (from, to) or (from, to, half thickness)."""
    made = []
    for a, b, *t in lines:
        a, b = vec(*a), vec(*b)
        long = float(length(b - a))
        x = (b - a) / long
        z = np.cross(x, vec(0, 1, 0) if abs(x[1]) < .9 else vec(1, 0, 0))
        z /= length(z)
        made.append(((a + b) / 2, np.stack([x, np.cross(z, x), z]), long / 2, t[0] if t else w))

    def f(p):
        d = np.full(len(p), 9, F)
        rough = .012 * noise(p, 5, 3) + .006 * noise(p, 17, 4)
        for i, (c, axes, half, t) in enumerate(made):
            far = length(p - c) - half - t * 2
            near = far < .3
            d = np.minimum(d, np.maximum(far, .1))
            if near.any():
                q = (p[near] - c) @ axes.T
                q[:, 1] += .02 * np.sin(q[:, 0] * 1.3 + i * 2)
                d[near] = np.minimum(d[near], box(q, (half, t, t), .02) + rough[near])
        return d
    return f


def wood(p, n, c):
    """Streaks and cracks along whichever way the grain is likely to run."""
    up = noise(p * vec(1, .09, 1), 17, 21)
    across = noise(p * vec(.09, 1, 1), 17, 22)
    k = np.where(np.abs(n[:, 1]) > .7, across, up)
    return c * (1 + .24 * k)[:, None] * (1 - .35 * smoothstep(.12, .0, np.abs(k)))[:, None]


def planks(p, u, v, width, seed=0, gap=.022):
    """How deep the grooves between boards are."""
    i = np.floor(u / width)
    edge = np.abs(u / width - i - .5)
    return gap * smoothstep(.40, .49, edge) - .014 * (pick(i, seed=seed) - .5)


def boards(width, axis=0, seed=0):
    def f(p, n, c):
        u = p[:, axis] if np.isscalar(axis) else np.where(np.abs(n[:, 0]) > np.abs(n[:, 2]), p[:, 2], p[:, 0])
        return wood(p, n, c * (.72 + .5 * pick(np.floor(u / width), seed=seed))[:, None])
    return f


# Walls

class Stones:
    """Rough courses of stone over a box, or round a tower."""
    def __init__(self, at, half, tall=.30, wide=.52, seed=0, round_=False, taper=0.0, moss=.5):
        self.at, self.half, self.tall, self.wide, self.seed, self.round, self.taper, self.moss = vec(*at), half, tall, wide, seed, round_, taper, moss

    def lay(self, p):
        """The stone's row and column, and how near its edge a point is, from 0 to 1."""
        q = p - self.at
        if self.round:
            u = np.arctan2(q[:, 0], q[:, 2]) * self.half[0]
            u = u * (np.round(2 * np.pi * self.half[0] / self.wide) * self.wide / (2 * np.pi * self.half[0]))
        else:
            side = np.abs(q[:, 0]) - self.half[0] > np.abs(q[:, 2]) - self.half[2]
            u = np.where(side, q[:, 2] + 7, q[:, 0])
        v = p[:, 1] / self.tall + .12 * noise(p, 1.1, self.seed + 5)
        row = np.floor(v)
        u = u / self.wide + pick(row, seed=self.seed) * (0 if self.round else 1) + .5 * np.mod(row, 2)
        col = np.floor(u)
        edge = np.minimum((.5 - np.abs(u - col - .5)) * self.wide, (.5 - np.abs(v - row - .5)) * self.tall)
        return row, col, edge

    def shape(self, p):
        q = p - self.at
        up = np.clip((q[:, 1] + self.half[1]) / (2 * self.half[1]), 0, 1)
        if self.round:
            d = np.maximum(np.hypot(q[:, 0], q[:, 2]) - self.half[0] * (1 - self.taper * up), np.abs(q[:, 1]) - self.half[1])
        else:
            q = q.copy()
            q[:, 0] /= 1 - self.taper * up
            q[:, 2] /= 1 - self.taper * up
            d = box(q, self.half, .05)
        row, col, edge = self.lay(p)
        return d + .045 * smoothstep(.055, .0, edge) - .05 * (pick(row, col, seed=self.seed + 2) - .5) + .018 * noise(p, 4, self.seed)

    def look(self, p, n, c):
        row, col, edge = self.lay(p)
        k = pick(row, col, seed=self.seed + 3)
        c = c * (.68 + .55 * k)[:, None]
        c = tint(c, "7a6248", (pick(row, col, seed=self.seed + 4) > .72) * .35)
        c = tint(c, "2c2620", smoothstep(.045, .01, edge) * .75)
        return mossy(self.moss)(p, n, c)

    def piece(self, color="6e6a62", over=None, **k):
        look = (lambda p, n, c: over(p, n, self.look(p, n, c))) if over else self.look
        return Piece(self.shape, color, look, **k)


def mossy(much=.5, low=1.6):
    """Green at the foot of a wall and wherever rain sits."""
    def f(p, n, c):
        k = noise(p, 1.7, 61) + .6 * noise(p, 6, 62) + .8 * smoothstep(.4, .95, n[:, 1]) + .9 * smoothstep(low, .0, p[:, 1])
        return tint(c, "47502a", smoothstep(.55, 1.4, k) * much)
    return f


def plastered(p, n, c):
    """Old limewash: stained under the eaves, splashed with mud, and gone in places."""
    c = tint(c, "5f4d38", smoothstep(.05, .75, noise(p * vec(1, .35, 1), 1.9, 63)) * .45)
    c = tint(c, "4a3b2a", smoothstep(1.3, .35, p[:, 1] + .25 * noise(p, 3, 64)) * .55)
    crack = np.abs(noise(p, 2.3, 65) + .35 * noise(p, 8, 66))
    return tint(c, "4b3c2c", smoothstep(.028, .008, crack) * .6 * (noise(p, .9, 67) > .1))


def wall(at, half, color="9a8b6e"):
    """Plaster between timbers."""
    def f(p):
        d = box(p - vec(*at), half, .04) + .025 * noise(p, 1.6, 71) + .008 * noise(p, 7, 72)
        return d + .035 * smoothstep(.42, .5, noise(p, 1.5, 73))
    return Piece(f, color, plastered, wear=.25)


def gable(at, half_width, tall, half_deep, color="9a8b6e", extra=plastered):
    """The three-cornered wall under a roof, its ridge running front to back."""
    k = 1 / np.hypot(half_width, tall)

    def f(p):
        q = p - vec(*at)
        slope = (np.abs(q[:, 0]) * tall + q[:, 1] * half_width) * k - half_width * tall * k
        return np.maximum(np.maximum(slope, -q[:, 1]), np.abs(q[:, 2]) - half_deep) + .02 * noise(p, 1.8, 74)
    return Piece(f, color, extra, wear=.25)


def framing(at, half, braces=True, posts=3, w=.105):
    """Posts, rails and slanting braces over the four faces of a box."""
    (x, y, z), (a, b, c) = at, half
    lines = []
    for s in (-1, 1):
        for t in (-1, 1):
            lines.append(((x + s * a, y - b, z + t * c), (x + s * a, y + b, z + t * c), w * 1.25))
        for v in (-b, b):
            lines.append(((x - a, y + v, z + s * c), (x + a, y + v, z + s * c)))
            lines.append(((x + s * a, y + v, z - c), (x + s * a, y + v, z + c)))
        for i in range(1, posts):
            u = -a + 2 * a * i / posts
            lines.append(((x + u, y - b, z + s * c), (x + u, y + b, z + s * c), w * .85))
        lines.append(((x + s * a, y - b, z), (x + s * a, y + b, z), w * .85))
        if braces:
            for t in (-1, 1):
                lines.append(((x + t * a, y - b * .1, z + s * c), (x + t * (a - 2 * a / posts * .92), y + b, z + s * c), w * .7))
                lines.append(((x + s * a, y - b, z + t * c * .1), (x + s * a, y + b, z + t * c * .92), w * .7))
    return beams(*lines, w=w)


# Roofs

class Roof:
    """Two slopes of shingles. The ridge runs along x, or front to back with turn=90."""
    def __init__(self, at, ridge, span, length_, turn=0, sag=.14, thick=.20, row=.34, wide=.30, seed=0, patches=0.0, moss=.7):
        self.at, self.rise, self.span, self.long, self.turn, self.sag, self.thick = at, ridge, span, length_, turn, sag, thick
        self.row, self.wide, self.seed, self.patches, self.moss = row, wide, seed, patches, moss
        slope = np.hypot(ridge, span)
        self.co, self.si, self.slope = span / slope, ridge / slope, slope

    def frame(self, p):
        q = place(p, self.at, self.turn)
        x, u = q[:, 0], np.abs(q[:, 2])
        y = q[:, 1] - self.rise + self.sag * (1 - np.clip(x / self.long, -1, 1) ** 2)
        kick = .10 * smoothstep(.6, 1.0, u / self.span)              # The eaves turn up a little.
        out = y * self.co + u * self.si - kick
        along = u * self.co - y * self.si
        return x, along, out, q[:, 2] > 0

    def shingle(self, x, along, side):
        r = along / self.row + side * 40
        row = np.floor(r)
        u = x / self.wide + .5 * np.mod(row, 2) + .5 * pick(row, seed=self.seed)
        col = np.floor(u)
        return row, col, r - row, np.abs(u - col - .5)

    def shape(self, p):
        x, along, out, side = self.frame(p)
        row, col, down, edge = self.shingle(x, along, side)
        k = pick(row, col, seed=self.seed + 1)
        lift = .075 * down + .045 * (k - .5) - .035 * smoothstep(.42, .5, edge) - .05 * (k < .035)
        uneven = .06 * (pick(row, col, seed=self.seed + 2) - .5)
        d = np.maximum(np.abs(out + self.thick / 2) - self.thick / 2 - lift * (out > -self.thick / 2), np.abs(x) - self.long + .5 * uneven)
        d = np.maximum(d, along - self.slope - uneven)
        cap = np.hypot(np.maximum(np.abs(along) - .02, 0), out - .03) - .085 - .02 * np.sin(x * 9)
        return np.minimum(d, np.maximum(cap, np.abs(x) - self.long - .03)) * .8

    def look(self, p, n, c):
        x, along, out, side = self.frame(p)
        row, col, down, edge = self.shingle(x, along, side)
        k = pick(row, col, seed=self.seed + 3)
        c = c * (.62 + .62 * k)[:, None]
        c = tint(c, "6d5b46", (pick(row, col, seed=self.seed + 4) > .8) * .4)
        if self.patches:
            c = tint(c, "8a6a42", (pick(np.floor(row / 3), np.floor(col / 4), seed=self.seed + 5) < self.patches) * .8)
        c = c * (1 - .45 * smoothstep(.16, .0, down) - .3 * smoothstep(.40, .5, edge))[:, None]
        c = c * (1 + .14 * noise(p, 9, 81))[:, None]
        c = tint(c, "171310", (out < -self.thick * .7) * .75)
        k = noise(p, .9, 82) + .5 * noise(p, 4, 83) + .5 * smoothstep(self.slope * .4, self.slope, along)
        return tint(c, "4b5428", smoothstep(.35, 1.1, k) * self.moss)

    def piece(self, color, **k):
        return Piece(self.shape, color, self.look, **{"wear": .7, "blotch": .1, **k})


class Thatch(Roof):
    """A thick straw roof, cut round at the eaves."""
    def shape(self, p):
        x, along, out, side = self.frame(p)
        t = .22
        q = np.stack([np.abs(x) - self.long + .16, np.maximum(along - self.slope + .16, -9), np.abs(out + .02) - t + .16], 1)
        d = length(np.maximum(q, 0)) + np.minimum(q.max(1), 0) - .16
        straw = noise(np.stack([x * 11, along * 1.6, out * 3], 1).astype(F), 1, self.seed)
        layer = .05 * smoothstep(.8, 1.0, np.mod(along / .85 + .12 * noise(p, 1.5, 84), 1))
        ridge = np.maximum(np.abs(along) - .42 - .10 * np.abs(np.mod(x / .55, 1) - .5) * 2, np.abs(out - .13) - .14)
        d = join(.04, d, np.maximum(ridge, np.abs(x) - self.long + .02))
        return (d - .028 * straw - layer + .05 * noise(p, 1.1, 85)) * .75

    def look(self, p, n, c):
        x, along, out, side = self.frame(p)
        straw = noise(np.stack([x * 15, along * 1.4, out * 4], 1).astype(F), 1, 86)
        c = c * (1 + .32 * straw)[:, None]
        c = tint(c, "4a4030", smoothstep(-.1, .8, noise(p, .8, 87)) * .5)
        bind = np.abs(np.abs(along) - .30) < .02
        c = tint(c, "4a3420", bind * (out > .1) * .8)
        return tint(c, "4b5428", smoothstep(.45, 1.1, noise(p, 1.0, 88) + .4 * noise(p, 4, 89)) * self.moss)


class Spire:
    """A pointed roof on a tower, square or round."""
    def __init__(self, at, radius, tall, round_=False, seed=0, row=.32, wide=.28, moss=.5):
        self.at, self.radius, self.tall, self.round, self.seed, self.row, self.wide, self.moss = vec(*at), radius, tall, round_, seed, row, wide, moss
        self.slope = np.hypot(radius, tall)

    def frame(self, p):
        q = p - self.at
        if self.round:
            r = np.hypot(q[:, 0], q[:, 2])
            u = np.arctan2(q[:, 0], q[:, 2])
        else:
            r = np.maximum(np.abs(q[:, 0]), np.abs(q[:, 2]))
            u = np.where(np.abs(q[:, 0]) > np.abs(q[:, 2]), q[:, 2], q[:, 0])
        flare = .14 * self.radius * smoothstep(.72, 1.05, r / self.radius)
        y = q[:, 1] - flare
        out = (r * self.tall + (y - self.tall) * self.radius) / self.slope
        along = (r * self.radius + (self.tall - y) * self.tall) / self.slope
        return r, u, y, out, along

    def shingle(self, r, u, along):
        row = np.floor(along / self.row)
        if self.round:
            count = np.maximum(np.round(2 * np.pi * self.radius * (row + 1) * self.row / self.slope / self.wide), 5)
            k = u / (2 * np.pi) * count + .5 * np.mod(row, 2)
        else:
            k = u / self.wide + .5 * np.mod(row, 2)
        return row, np.floor(k), along / self.row - row, np.abs(np.mod(k, 1) - .5)

    def shape(self, p):
        r, u, y, out, along = self.frame(p)
        row, col, down, edge = self.shingle(r, u, along)
        lift = .075 * down + .04 * (pick(row, col, seed=self.seed) - .5) - .03 * smoothstep(.42, .5, edge)
        d = np.maximum(out - lift, along - self.slope - .05 * (pick(row, col, seed=self.seed + 1) - .5))
        d = np.maximum(d, -(out + .14 + 9 * np.maximum(0, y - self.tall * .5)))
        return np.minimum(d * .8, length(p - self.at - vec(0, self.tall + .05, 0)) - .10)

    def look(self, p, n, c):
        r, u, y, out, along = self.frame(p)
        row, col, down, edge = self.shingle(r, u, along)
        c = c * (.62 + .62 * pick(row, col, seed=self.seed + 2))[:, None]
        c = c * (1 - .45 * smoothstep(.16, .0, down) - .3 * smoothstep(.40, .5, edge))[:, None]
        return tint(c, "4b5428", smoothstep(.35, 1.1, noise(p, .9, 82) + .5 * noise(p, 4, 83)) * self.moss)

    def piece(self, color, **k):
        return Piece(self.shape, color, self.look, **{"wear": .7, "blotch": .1, **k})


# Doors, windows and other small things. Each is a list of pieces.

DARK = "4a3524"
IRON = "3f3c3a"


def arch(q, wide, tall):
    """A doorway's outline: straight sides and a round head."""
    x, y = np.abs(q[:, 0]), q[:, 1]
    return np.where(y < tall - wide, np.maximum(x - wide, -y), np.hypot(x, y - tall + wide) - wide)


def door(at, turn=0, wide=.55, tall=2.15, color="5a3f28", stone=False):
    def leaf(p):
        q = place(p, at, turn)
        return np.maximum(arch(q, wide, tall), np.abs(q[:, 2]) - .06 + planks(p, q[:, 0] + 9, q[:, 1], .24, 5))

    def frame(p):
        q = place(p, at, turn)
        a = arch(q, wide + .01, tall)
        ring = np.maximum(np.maximum(-a, a - (.20 if stone else .14)), np.abs(q[:, 2] - .03) - (.17 if stone else .13))
        if stone:
            b = np.arctan2(q[:, 0], q[:, 1] - tall + wide)
            seam = np.where(q[:, 1] > tall - wide, (.5 - np.abs(np.mod(b / .42, 1) - .5)) * .42 * wide, (.5 - np.abs(np.mod(q[:, 1] / .38, 1) - .5)) * .38)
            ring = ring + .03 * smoothstep(.03, .0, seam)
        step = box(q - vec(0, -.02, .28), (wide + .22, .10, .30), .04)
        return np.minimum(ring, step) + .012 * noise(p, 4, 91)

    def iron(p):
        q = place(p, at, turn)
        d = np.full(len(p), 9, F)
        for y in (.42, tall - wide - .02):
            d = np.minimum(d, box(q - vec(-.08, y, .07), (wide - .12, .045, .03), .01))
            d = np.minimum(d, np.maximum(np.abs(np.hypot(q[:, 0] - wide + .28, q[:, 1] - y) - .09) - .022, np.abs(q[:, 2] - .07) - .03))
        ring = np.hypot(np.hypot(q[:, 0] - wide * .62, q[:, 1] - 1.02) - .075, q[:, 2] - .11) - .018
        return np.min([d, ring, ellipsoid(q, (wide * .62, 1.10, .09), (.04, .04, .05))], 0)
    axis = 0 if turn % 180 == 0 else 2
    return [Piece(leaf, color, boards(.24, axis, 5)), Piece(frame, "68645c" if stone else DARK, mossy(.3) if stone else wood), Piece(iron, IRON, rusty_(.6), .55, .6)]


def rusty_(much):
    return lambda p, n, c: tint(c, "6b3a1e", smoothstep(-.1, .7, noise(p, 5, 92) + .5 * noise(p, 14, 93)) * much)


def lit(p, n, c):
    """Candlelight behind old glass."""
    return c * (.75 + .30 * noise(p, 2.6, 94) + .12 * noise(p, 9, 95))[:, None]


def window(at, turn=0, wide=.40, tall=.55, shutters=None, arched=False, light="b56a1c", bars=(1, 2), color=DARK):
    def outline(q):
        if arched:
            return arch(q + vec(0, tall, 0), wide, tall * 2)
        return np.maximum(np.abs(q[:, 0]) - wide, np.abs(q[:, 1]) - tall)

    def frame(p):
        q = place(p, at, turn)
        a = outline(q)
        d = np.maximum(np.maximum(-a, a - .09), np.abs(q[:, 2]) - .11)
        d = np.minimum(d, box(q - vec(0, -tall - .06, .06), (wide + .17, .05, .14), .02))
        for n_, half, i in ((bars[0], wide, 0), (bars[1], tall, 1)):
            for k in range(1, n_ + 1):
                d = np.minimum(d, np.maximum(np.maximum(np.abs(q[:, i] + half - 2 * half * k / (n_ + 1)) - .022, np.abs(q[:, 2] - .02) - .03), a))
        return d + .008 * noise(p, 6, 96)

    def glass(p):
        q = place(p, at, turn)
        return np.maximum(outline(q), np.abs(q[:, 2] + .01) - .03)

    out = [Piece(frame, color, wood), Piece(glass, light, lit, .95, glow=True)]
    if shutters:
        def leaves(p):
            q = mirror(place(p, at, turn))
            open_ = rotate(q, (wide + .11, 0, .06), y=-14)
            d = box(open_ - vec(wide * .5, 0, .02), (wide * .5, tall + .03, .03), .01) + planks(p, open_[:, 0], q[:, 1], .15, 7, .012)
            for y in (-tall * .6, tall * .6):
                d = np.minimum(d, box(open_ - vec(wide * .5, y, .06), (wide * .46, .05, .02), .01))
            return d
        out.append(Piece(leaves, shutters, wood))
    return out


def chimney(at, half, top, seed=0, smoke=False):
    x, y, z = at
    stones = Stones((x, (y + top) / 2, z), (half, (top - y) / 2, half), .22, .34, seed, moss=.4, taper=.12)

    def shape(p):
        d = stones.shape(p)
        d = np.minimum(d, box(p - vec(x, top - .02, z), (half * 1.08, .09, half * 1.08), .03) + .02 * noise(p, 5, seed))
        return cut(.03, d, box(p - vec(x, top + .1, z), (half * .5, .5, half * .5), .02))

    def look(p, n, c):
        return tint(stones.look(p, n, c), "15110f", smoothstep(top - .9, top + .1, p[:, 1]) * .75)
    return [Piece(shape, "6e6a62", look)]


def barrel(at, r=.36, tall=.95, turn=0):
    def staves(p):
        q = p - vec(*at)
        y = q[:, 1] / tall * 2 - 1
        rad = np.hypot(q[:, 0], q[:, 2]) - r * (1 - .20 * y ** 2)
        a = np.arctan2(q[:, 0], q[:, 2])
        d = np.maximum(rad + .012 * smoothstep(.42, .5, np.abs(np.mod(a * 14 / (2 * np.pi), 1) - .5)), np.abs(q[:, 1] - tall / 2) - tall / 2)
        return cut(.01, d, np.maximum(rad + .05, tall - .06 - q[:, 1]))

    def hoops(p):
        q = p - vec(*at)
        y = q[:, 1] / tall * 2 - 1
        rad = np.abs(np.hypot(q[:, 0], q[:, 2]) - r * (1 - .20 * y ** 2) - .008) - .014
        return np.maximum(rad, np.minimum(np.abs(np.abs(y) - .82) - .06, np.abs(np.abs(y) - .34) - .05) * tall / 2)
    return [Piece(staves, "6b4a2c", wood), Piece(hoops, IRON, rusty_(.7), .6, .5)]


def crate(at, half=.32, turn=0):
    def f(p):
        q = place(p, vec(*at) + vec(0, half, 0), turn)
        d = box(q, (half,) * 3, .02) + planks(p, q[:, 1] + 9, q[:, 0], .2, 8)
        near = np.sort(np.abs(q), 1)
        return np.minimum(d, np.maximum(box(q, (half + .025,) * 3, .01), half - .07 - near[:, 1]))
    return [Piece(f, "72522f", wood)]


def lantern(at):
    x, y, z = at

    def iron(p):
        q = p - vec(*at)
        d = np.minimum(box(q - vec(0, .17, 0), (.12, .025, .12), .01), box(q - vec(0, -.17, 0), (.11, .025, .11), .01))
        d = np.minimum(d, cone(q, (0, .18, 0), (0, .30, 0), .09, .02))
        near = np.abs(np.abs(q) - vec(.09, 0, .09))
        return np.minimum(d, np.maximum(np.maximum(near[:, 0], near[:, 2]) - .014, np.abs(q[:, 1]) - .17))
    return [Piece(iron, IRON, rusty_(.5), .55, .5), Piece(lambda p: box(p - vec(*at), (.075, .14, .075), .02), "e8912c", lit, glow=True)]


def sign(at, emblem, board="5c4028", ink="c9a552", size=.42, turn=0):
    """A board hanging from an iron arm, with a picture instead of words. It sticks out from a wall behind it."""
    x, y, z = at

    def hang(p):
        q = place(p, at, turn)
        d = np.maximum(np.abs(q[:, 2]) - .045, np.hypot(np.maximum(np.abs(q[:, 0]) - size * .62, 0), np.maximum(np.abs(q[:, 1]) - size * .62, 0)) - size * .38)
        return d + .008 * noise(p, 6, 97)

    def draw(p, n, c):
        q = place(p, at, turn) / F(size)
        d = emblem(q[:, 0], q[:, 1])
        c = wood(p, n, c)
        edge = np.hypot(np.maximum(np.abs(q[:, 0]) - .62, 0), np.maximum(np.abs(q[:, 1]) - .62, 0)) - .38
        c = tint(c, ink, smoothstep(.015, -.015, np.abs(edge + .10) - .03))
        return tint(c, ink, smoothstep(.02, -.02, d))

    def iron(p):
        q = place(p, at, turn)
        up = size + .16
        d = path(q, [(-size - .55, up, 0), (size * .9, up, 0)], [.032, .026])
        d = np.minimum(d, path(q, [(-size - .50, up - .42, 0), (-size * .75, up - .30, 0), (-size * .35, up, 0)], [.026, .024, .022]))
        for u in (-size * .6, size * .6):
            d = np.minimum(d, path(q, [(u, up, 0), (u, size * .9, 0)], [.018, .018]))
        return d
    return [Piece(hang, board, draw), Piece(iron, IRON, rusty_(.5), .55, .5)]


def rect(u, v, x, y, a, b):
    return np.maximum(np.abs(u - x) - a, np.abs(v - y) - b)


def disc(u, v, x, y, r):
    return np.hypot(u - x, v - y) - r


def mug_mark(u, v):
    d = np.minimum(rect(u, v, -.08, -.10, .30, .38), np.abs(disc(u, v, .28, -.08, .19)) - .055)
    foam = np.minimum(np.minimum(disc(u, v, -.28, .32, .15), disc(u, v, -.06, .38, .18)), disc(u, v, .16, .32, .14))
    return np.minimum(np.maximum(d, -(rect(u, v, -.08, .20, .34, .02))), foam)


def anvil_mark(u, v):
    d = np.minimum(rect(u, v, .06, .20, .44, .13), rect(u, v, .04, -.08, .14, .20))
    d = np.minimum(d, rect(u, v, .04, -.36, .32, .10))
    return np.minimum(d, np.maximum(np.abs(v - .22) - .13 * np.clip((u + .72) / .34, 0, 1), np.maximum(-.72 - u, u + .30)))


def moon_mark(u, v):
    moon = np.maximum(disc(u, v, -.06, .02, .50), -disc(u, v, .18, .14, .42))
    star = np.abs(u - .30) * 2.4 + np.abs(v - .20) - .22
    return np.minimum(moon, np.minimum(star, np.abs(u - .30) + 2.4 * np.abs(v - .20) - .22) * .5)


def swords_mark(u, v):
    d = np.full(len(u), 9, F)
    for s in (-1, 1):
        a, b = (u * s + v) * .7071, (v - u * s) * .7071
        d = np.minimum(d, np.maximum(np.abs(b) - .065 * smoothstep(.72, .55, a), np.abs(a) - .70))
        d = np.minimum(d, rect(a, b, -.38, 0, .05, .20))
    return d


def heap(points, r, color="6e6a62", seed=0):
    """Loose stones."""
    def f(p):
        d = np.full(len(p), 9, F)
        for i, (x, y, z) in enumerate(points):
            k = .75 + .5 * ((i * 37 + seed) % 11) / 10
            q = rotate(p, (x, y, z), x=i * 47, y=i * 71)
            d = np.minimum(d, box(q, (r * k, r * k * .7, r * k * .85), r * .3))
        return d + .03 * noise(p, 3, seed)
    return Piece(f, color, mossy(.6))


def logs(at, rows=3, long=.5, r=.10, turn=0):
    def f(p):
        q = place(p, at, turn)
        d = np.full(len(p), 9, F)
        for i in range(rows):
            for j in range(rows + 2 - i):
                x, y = (j - (rows + 1 - i) / 2) * r * 2.05, r + i * r * 1.75
                k = long * (.88 + .2 * ((i * 5 + j * 3) % 7) / 6)
                d = np.minimum(d, np.maximum(np.hypot(q[:, 0] - x, q[:, 1] - y) - r * (.85 + .15 * ((i + j * 2) % 3)), np.abs(q[:, 2]) - k))
        return d + .012 * noise(p, 9, 98)

    def look(p, n, c):
        q = place(p, at, turn)
        end = smoothstep(.6, .85, np.abs(n @ vec(np.sin(np.radians(turn)), 0, np.cos(np.radians(turn)))))
        return tint(wood(p, n, c), "a98352", end * .8)
    return Piece(f, "54402c", look)


# The buildings

def house():
    """Ryan's hero lives here: it leans, and has been mended with whatever there was."""
    stone = Stones((0, .35, 0), (2.10, .45, 1.75), .27, .46, 11)
    roof = Roof((0, 2.62, .0), 2.25, 2.12, 2.50, sag=.24, seed=12, patches=.16)
    return crooked(3, (.035, .0), .13), [
        stone.piece(), wall((0, 1.70, 0), (1.95, 1.05, 1.6), "a8977a"),
        gable((0, 2.45, 0), 1.62, 1.75, 1.93).turned(90),
        Piece(framing((0, 1.65, 0), (1.98, .95, 1.63)), DARK, wood),
        Piece(beams(((2.0, 2.5, -1.6), (2.0, 4.35, 0)), ((2.0, 2.5, 1.6), (2.0, 4.35, 0)), ((2.0, 2.5, 0), (2.0, 4.3, 0)), ((-2.0, 2.5, -1.6), (-2.0, 4.35, 0)), ((-2.0, 2.5, 1.6), (-2.0, 4.35, 0)), ((-2.0, 2.5, 0), (-2.0, 4.3, 0)), w=.09), DARK, wood),
        roof.piece("5d5148"),
        *door((-.62, .16, 1.70), color="4c5a34"), *window((.85, 1.65, 1.66), shutters="4c5a34"), *window((2.02, 1.65, .75), 90, .34, .45),
        *chimney((1.25, 2.2, -.75), .40, 5.75, 13),
        # A little window in the roof
        wall((-.55, 3.22, 1.22), (.48, .60, .55)), Roof((-.55, 3.76, 1.12), .52, .74, .85, 90, sag=.03, row=.26, seed=14).piece("5d5148"), *window((-.55, 3.25, 1.80), 0, .25, .30, bars=(1, 1)),
        logs((1.55, .0, 2.15), 3, .42, .10, 90), *barrel((-1.75, 0, 2.10), .32, .85),
        Piece(beams(((-1.36, .0, 2.55), (-1.36, 2.35, 2.35), .07), ((.12, .0, 2.55), (.12, 2.35, 2.35), .07), w=.07), DARK, wood),
        Piece(lambda p: box(rotate(p, (-.62, 2.42, 2.12), x=24), (.92, .045, .50), .02) + planks(p, p[:, 0] + 9, p[:, 1], .23, 15), "72522f", boards(.23, 0, 15)),
    ], 6.3


def manor():
    """What the house becomes: the same crooked hands built it, but this time with money."""
    hall = Stones((0, 1.15, -.30), (2.38, 1.28, 1.70), .32, .56, 191, moss=.3)
    wing = Stones((1.42, 1.15, .75), (1.02, 1.28, 1.12), .32, .56, 192, moss=.3)
    tower = Stones((-1.78, 2.60, 1.15), (.84, 2.72, .84), .34, .54, 193, True, taper=.06, moss=.35)
    roof = Roof((0, 4.18, -.30), 2.15, 2.22, 2.62, 0, sag=.12, seed=194, moss=.25)
    front = Roof((1.42, 4.20, .55), 1.85, 1.38, 1.62, 90, sag=.05, seed=195, moss=.25)
    return crooked(196, (.008, 0), .08), [
        hall.piece("757067"), wing.piece("757067"), tower.piece("757067"),
        wall((0, 3.28, -.30), (2.44, .98, 1.76), "b8a684"), wall((1.42, 3.28, .78), (1.08, .98, 1.17), "b8a684"),
        gable((1.42, 4.22, .78), 1.12, 1.55, 1.15, "b8a684"), gable((0, 4.18, 0), 1.55, 1.55, 2.38, "b8a684").turned(90),
        Piece(framing((0, 3.28, -.30), (2.47, .94, 1.79), posts=4), DARK, wood), Piece(framing((1.42, 3.28, .78), (1.11, .94, 1.20), posts=2), DARK, wood),
        Piece(beams(((.30, 4.25, 1.98), (1.42, 5.80, 1.98)), ((2.54, 4.25, 1.98), (1.42, 5.80, 1.98)), ((1.42, 4.95, 1.98), (1.42, 5.75, 1.98)), ((.82, 4.95, 1.98), (2.02, 4.95, 1.98)), w=.10), DARK, wood),
        roof.piece("5c3a2e"), front.piece("5c3a2e"), Spire((-1.78, 5.25, 1.15), 1.08, 2.45, True, 197, moss=.25).piece("5c3a2e"),
        *door((-.28, .16, 1.44), wide=.48, tall=2.00, color="4c5a34", stone=True),
        Piece(lambda p: np.minimum(box(p - vec(-.28, .02, 2.05), (.85, .10, .60), .04), box(p - vec(-.28, .14, 1.80), (.68, .10, .38), .04)) + .02 * noise(p, 3, 198), "757067", mossy(.3)),
        *window((1.42, 1.35, 1.90), 0, .52, .62, arched=True, bars=(3, 2), color="4a463f"),
        *[w for x in (1.02, 1.82) for w in window((x, 3.30, 1.98), 0, .24, .48, bars=(1, 2))], *window((-.32, 3.30, 1.52), 0, .34, .48, bars=(2, 2), shutters="4c5a34"),
        *window((1.42, 4.62, 1.97), 0, .20, .22, bars=(1, 1)),
        *[w for y in (1.75, 3.95) for w in window((-1.78, y, 1.96), 0, .15, .42, arched=True, bars=(0, 1), color="4a463f")],
        *[w for z in (-1.1, .35) for w in window((2.47, 3.30, z), 90, .30, .46, bars=(1, 2))], *window((2.42, 1.40, -.55), 90, .32, .50, arched=True, color="4a463f"),
        *window((-2.47, 3.30, -.9), -90, .30, .46, bars=(1, 2)), *window((-2.42, 1.40, -.9), -90, .32, .50, arched=True, color="4a463f"),
        *chimney((-.95, 5.0, -1.15), .40, 7.30, 199), *chimney((1.95, 5.0, -1.25), .36, 6.95, 200),
        *lantern((.52, 1.72, 1.78)), *barrel((2.62, 0, 2.05), .24, .65),
    ], 8.0


def cottage():
    stone = Stones((0, .30, 0), (1.90, .40, 1.55), .26, .44, 21)
    roof = Thatch((0, 2.38, 0), 2.00, 2.00, 2.30, sag=.16, seed=22, moss=.45)
    return crooked(23, (-.02, .01), .12), [
        stone.piece(), wall((0, 1.52, 0), (1.76, .92, 1.42), "a8976f"), gable((0, 2.35, 0), 1.44, 1.40, 1.74, "9c8a68").turned(90),
        Piece(framing((0, 1.50, 0), (1.80, .90, 1.45), posts=2), DARK, wood),
        Piece(beams(((1.80, 2.4, 0), (1.80, 3.7, 0)), ((-1.80, 2.4, 0), (-1.80, 3.7, 0)), w=.09), DARK, wood),
        roof.piece("63532f", dirt=.8),
        *door((.55, .10, 1.52), wide=.50, tall=1.95, color="6b4a2c"), *window((-.80, 1.42, 1.48), 0, .36, .38, shutters="7a3a2a", bars=(1, 1)), *window((1.83, 1.45, .55), 90, .30, .34, bars=(1, 1)),
        *chimney((-1.15, 1.9, -.60), .36, 4.85, 24),
        logs((-1.0, .0, 2.0), 3, .55, .10, 90), heap([(1.75, .1, 1.95), (1.45, .08, 2.1), (1.9, .08, 1.6)], .17, seed=4),
        Piece(lambda p: np.minimum(np.abs(length((p - vec(1.55, 1.15, 1.62)) * vec(1, 1, 1.6)) - .10) - .02, box(p - vec(1.55, 1.3, 1.6), (.02, .1, .02))), "7a6a3a", wood),
    ], 5.3


def farm():
    """Tobin's barn, with a field of turnips in front of it and a scarecrow to look after them."""
    at = vec(-.75, 0, -1.05)
    side = rotate(vec(*at)[None] + vec(0, 2.62, 0), (0, 0, 0), y=90)[0]
    stone = Stones((at[0], .26, at[2]), (1.98, .36, 1.42), .26, .46, 211)
    roof = Thatch((at[0], 2.68, at[2]), 1.70, 1.72, 2.18, sag=.14, seed=212, moss=.3)
    barn = lambda p: box(p - at - vec(0, 1.60, 0), (1.86, 1.12, 1.30), .03) + planks(p, p[:, 0] + p[:, 2] + 9, p[:, 1], .26, 213) + .015 * noise(p, 2, 214)
    in_field = lambda p: np.maximum(np.abs(p[:, 0] - 1.10) - 1.62, np.abs(p[:, 2] - 1.85) - .92)
    soil = lambda p: np.maximum(np.maximum(in_field(p), np.abs(p[:, 1]) - .17 - .06 * np.cos(p[:, 2] * 2 * np.pi / .52)), -.4 - p[:, 1]) * .8 + .03 * noise(p, 5, 215)

    def each(p):
        """The place of every turnip in its row, as if there were only one."""
        q = p.copy()
        q[:, 0] = np.mod(p[:, 0], .46) - .23
        q[:, 2] = np.mod(p[:, 2] + .26, .52) - .26
        return q
    inside = lambda p, d: np.maximum(d, in_field(p) + .12)

    def leaves(p):
        q = each(p)
        a = np.arctan2(q[:, 0], q[:, 2])
        r = np.hypot(q[:, 0], q[:, 2])
        spread = .05 + .40 * np.clip(q[:, 1] - .26, 0, .3)
        return inside(p, np.maximum(np.abs(r - spread * (.7 + .3 * np.cos(a * 5))) - .035, np.abs(q[:, 1] - .42) - .15) * .7)
    return crooked(216, (.012, 0), .10), [
        stone.piece(), Piece(barn, "74382a", boards(.26, None, 213)),
        gable(tuple(side), 1.34, 1.36, 1.82, "74382a", boards(.26, None, 217)).turned(90),
        Piece(framing(tuple(at + vec(0, 1.58, 0)), (1.90, 1.08, 1.34), posts=3), DARK, wood), roof.piece("7a6334", dirt=.6),
        *door((-1.62, .08, .30), wide=.62, tall=2.0, color="5a4a34"), *window((.35, 1.65, .28), 0, .28, .32, bars=(1, 1), shutters="5a4a34"),
        Piece(soil, "4a3222", None, wear=.2, dirt=.5),
        Piece(lambda p: inside(p, ellipsoid(each(p), (0, .22, 0), (.115, .12, .115))), "d9cdb8", lambda p, n, c: tint(c, "8a3a6a", smoothstep(.20, .28, p[:, 1])), wear=.1, dirt=.3),
        Piece(leaves, "4f7a2c", lambda p, n, c: c * (1 + .3 * noise(p, 9, 218))[:, None], wear=.2, dirt=.2),
        # A fence round the outer sides
        Piece(beams(*[((x, 0, 2.86), (x, .78, 2.86), .06) for x in (-.55, .55, 1.65, 2.76)], *[((2.76, 0, z), (2.76, .78, z), .06) for z in (.95, 1.9)],
                    *[((-.6, y, 2.88), (2.8, y + .03, 2.88), .045) for y in (.34, .62)], *[((2.78, y, .9), (2.78, y + .03, 2.9), .045) for y in (.34, .62)]), "6b4e30", wood),
        # The scarecrow
        Piece(beams(((1.72, 0, 1.75), (1.72, 1.62, 1.75), .05), ((1.10, 1.22, 1.75), (2.34, 1.28, 1.75), .045)), "6b4e30", wood),
        Piece(lambda p: np.minimum(np.maximum(cone(p, (1.72, .72, 1.75), (1.72, 1.32, 1.75), .26, .15), -9), box(p - vec(1.72, 1.22, 1.75), (.44, .10, .10), .05)) + .03 * noise(p, 6, 219), "5c6a3a", None),
        Piece(lambda p: ellipsoid(p, (1.72, 1.55, 1.75), (.17, .19, .17)) + .015 * noise(p, 6, 220), "b89a5c", None),
        Piece(lambda p: np.minimum(np.maximum(np.hypot(p[:, 0] - 1.72, p[:, 2] - 1.75) - .33, np.abs(p[:, 1] - 1.68) - .03), cone(p, (1.72, 1.68, 1.75), (1.76, 2.02, 1.72), .19, .06)), "54402c", None),
        # A haystack behind the field, and pumpkins by the door
        Piece(lambda p: np.maximum(ellipsoid(p, (2.15, .30, -.95), (.80, 1.45, .85)), -p[:, 1]) + .05 * noise(p * vec(1, .3, 1), 9, 221), "a8893f", lambda p, n, c: c * (1 + .3 * noise(p * vec(1, .2, 1), 14, 222))[:, None], wear=.2),
        Piece(lambda p: np.minimum.reduce([ellipsoid(p, (x, r * .75, z), (r, r * .8, r)) + .03 * np.abs(np.sin(np.arctan2(p[:, 0] - x, p[:, 2] - z) * 5)) for x, z, r in ((-2.55, .75, .30), (-2.35, 1.35, .24), (-2.75, 1.25, .19))]), "c8641c", None, wear=.2, dirt=.3),
        Piece(beams(*[((x, r * 1.3, z), (x + .04, r * 1.3 + .16, z), .03) for x, z, r in ((-2.55, .75, .30), (-2.35, 1.35, .24), (-2.75, 1.25, .19))]), "4a5a2a", wood),
    ], 4.6


SAIL_HEIGHT = 4.72  # Where the mill's sails turn. They are a model of their own: see "mill_sails", and Decoration.add_sails.


def mill():
    base = Stones((0, .95, -.35), (1.72, 1.08, 1.72), .32, .54, 231, True, taper=.08)
    body = lambda p: cone(p, (0, 1.95, -.35), (0, 4.95, -.35), 1.52, 1.12) + .025 * noise(p, 1.6, 232)
    ring = lambda y, r: (lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 2] + .35) - r) - .10, np.abs(p[:, 1] - y) - .09))
    return crooked(233, (.006, 0), .06), [
        base.piece("6e6a62"), Piece(lambda p: np.maximum(body(p), 1.9 - p[:, 1]), "b8a987", plastered, wear=.25),
        Piece(lambda p: np.minimum.reduce([ring(2.02, 1.55)(p), ring(3.45, 1.34)(p), ring(4.92, 1.16)(p)]), DARK, wood),
        Spire((0, 4.92, -.35), 1.42, 1.75, True, 234, moss=.3).piece("6b4630"),
        *door((0, .10, 1.36), wide=.55, tall=2.05, color="4f5f6a", stone=True), *window((0, 3.0, 1.02), 0, .26, .34, bars=(1, 1), shutters="4f5f6a"),
        *window((1.36, 2.9, -.35), 90, .24, .32, bars=(1, 1)), *window((-1.36, 2.9, -.35), -90, .24, .32, bars=(1, 1)),
        Piece(beams(((0, SAIL_HEIGHT, .2), (0, SAIL_HEIGHT, 1.62), .13)), DARK, wood),
        Piece(lambda p: np.minimum.reduce([ellipsoid(p, (x, h * .5, z), (r, h * .55, r)) for x, z, r, h in ((1.35, 1.65, .28, .62), (1.90, 1.35, .30, .66), (1.72, 1.95, .24, .50))]) + .03 * noise(p, 4, 235), "b09a6c", None),
        *barrel((-1.65, 0, 1.65), .30, .75), Piece(millstone, "7a766e", mossy(.3)),
    ], 6.7


def millstone(p):
    q = rotate(p, (-2.15, .62, .85), y=-55, x=-12)
    r = np.hypot(q[:, 0], q[:, 1])
    return np.maximum(np.maximum(r - .62, np.abs(q[:, 2]) - .11), .11 - r) + .02 * noise(p, 5, 236)


def mill_sails():
    """Four arms of laths with cloth on them, turning about a point 2.5 m up."""
    lines, cloths = [], []
    for i in range(4):
        a = np.radians(90 * i + 45)
        out, over = np.array([np.cos(a), np.sin(a), 0]), np.array([-np.sin(a), np.cos(a), 0])
        hub = np.array([0, 2.5, 0])
        lines.append((tuple(hub), tuple(hub + out * 2.45), .06))
        for k in np.linspace(.6, 2.35, 6):
            lines.append((tuple(hub + out * k), tuple(hub + out * k + over * .62), .032))
        lines.append((tuple(hub + out * .58 + over * .62), tuple(hub + out * 2.38 + over * .62), .034))
        cloths.append((hub + out * 1.48 + over * .32, out, over))

    def canvas(p):
        d = np.full(len(p), 9, F)
        for c, out, over in cloths:
            q = p - vec(*c)
            d = np.minimum(d, box(np.stack([q @ vec(*out), q @ vec(*over), q[:, 2] - .045], 1).astype(F), (.86, .28, .022), .01))
        return d + .006 * noise(p, 5, 237)
    return (lambda p: p), [Piece(beams(*lines), "5a4230", wood), Piece(canvas, "cdbd98", None, wear=.2, dirt=.4),
        Piece(lambda p: np.maximum(np.hypot(p[:, 0], p[:, 1] - 2.5) - .20, np.abs(p[:, 2]) - .14), IRON, rusty_(.5), .55, .5)], 5.0


def blacksmith():
    base = Stones((-1.15, 1.35, -.15), (1.35, 1.40, 1.75), .31, .54, 31)
    roof = Roof((-1.15, 2.65, -.15), 2.0, 1.78, 2.20, 90, sag=.12, seed=32, moss=.5)
    lean = Roof((1.35, 2.40, -1.0), .80, 1.20, 1.55, 0, sag=.08, seed=33, moss=.5)
    hearth = Stones((1.45, .55, -.85), (.95, .60, .80), .26, .42, 34, moss=.1)
    stack = Stones((1.45, 3.1, -1.25), (.55, 2.75, .55), .30, .46, 35, taper=.28, moss=.2)
    return crooked(36, (0, .01), .07), [
        base.piece("67625b"), gable((-1.15, 2.7, -.15), 1.40, 1.62, 1.73, "7a6e5a"), roof.piece("4c4f55"),
        Piece(beams(((-2.55, 2.7, 1.62), (-1.15, 4.35, 1.62)), ((.25, 2.7, 1.62), (-1.15, 4.35, 1.62)), ((-1.15, 2.7, 1.62), (-1.15, 4.3, 1.62)), ((-2.5, 2.72, 1.62), (.2, 2.72, 1.62)), w=.10), DARK, wood),
        *door((-1.45, .0, 1.66), wide=.55, tall=2.10, color="4a3424", stone=True), *window((-.32, 1.55, 1.62), 0, .30, .42, bars=(2, 2), color="3a332c"),
        # The forge, open to the street
        Piece(beams(((2.70, 0, .05), (2.70, 2.48, .05), .13), ((.32, 2.44, .05), (2.85, 2.44, .05), .12), ((2.70, 0, -1.85), (2.70, 2.45, -1.85), .12), ((2.70, 2.42, -1.95), (2.70, 2.42, .1), .11), ((2.70, 1.7, .05), (2.15, 2.4, .05), .07)), DARK, wood),
        lean.piece("4c4f55"),
        hearth.piece("5c5751", over=soot(1.0, .4)), Piece(cutout(stack.shape, lambda p: np.maximum(np.abs(p[:, 0] - 1.45) - .42, np.maximum(np.abs(p[:, 1] - 1.45) - .48, -.95 - p[:, 2] - .9))), "5c5751", soot_over(stack.look, 5.6, 1.4)),
        Piece(lambda p: ellipsoid(p, (1.45, 1.17, -.55), (.66, .17, .40)) + .05 * noise(p, 6, 37), "ff8a22", embers, glow=True),
        Piece(anvil((1.35, 0, 1.25)), "4a4a4d", rusty_(.35), .45, .65), Piece(lambda p: np.maximum(np.hypot(p[:, 0] - 1.35, p[:, 2] - 1.25) - .27 + .03 * noise(p, 5, 38), np.abs(p[:, 1] - .24) - .24), "5a4229", wood),
        *barrel((2.45, 0, 1.90), .30, .75), *crate((-2.55, 0, 2.0), .27, 14),
        Piece(tools_rack, "77736e", rusty_(.6), .5, .6),
        *sign((-.30, 2.72, 2.35), anvil_mark, size=.36, ink="b9b4aa"),
        Piece(beams(((-.99, 3.24, 1.6), (-.99, 3.24, 2.38), .05)), DARK, wood),
    ], 6.2


def soot(low, high):
    return lambda p, n, c: tint(c, "14100e", smoothstep(low - high, low + .3, p[:, 1]) * .6)


def soot_over(look, top, low):
    return lambda p, n, c: tint(look(p, n, c), "14100e", np.maximum(smoothstep(top - 1.4, top + .2, p[:, 1]), smoothstep(low + 1.2, low, p[:, 1])) * .75)


def embers(p, n, c):
    return mix(hexcol("e03a08"), hexcol("ffd070"), smoothstep(-.4, .6, noise(p, 4.5, 39))[:, None])


def cutout(shape, hole):
    return lambda p: np.maximum(shape(p), -hole(p))


def anvil(at):
    def f(p):
        q = p - vec(*at)
        d = np.minimum(box(q - vec(.04, .76, 0), (.26, .075, .11), .02), box(q - vec(0, .60, 0), (.09, .12, .08), .02))
        d = np.minimum(d, box(q - vec(0, .50, 0), (.20, .04, .13), .02))
        return np.minimum(d, cone(q, (-.20, .77, 0), (-.52, .80, 0), .075, .012))
    return f


def tools_rack(p):
    d = np.full(len(p), 9, F)
    for i, x in enumerate((.50, .75, 1.0)):
        d = np.minimum(d, path(p, [(x, 1.25, .20), (x, 2.05, .20)], [.022, .020]))
        d = np.minimum(d, box(p - vec(x, 1.22, .20), ((.09, .05, .12)[i], (.05, .14, .06)[i], .035), .01))
    return d


def tavern():
    stone = Stones((0, .95, -.05), (2.15, 1.05, 1.85), .31, .55, 41)
    roof = Roof((0, 4.45, .0), 2.75, 2.65, 2.45, 90, sag=.20, seed=42, moss=.6)
    side = Roof((1.55, 4.72, -.35), 1.35, 1.15, 1.35, 0, sag=.05, seed=43, moss=.6)
    return crooked(44, (-.018, .01), .12), [
        stone.piece("6a6358"), wall((0, 3.20, .08), (2.30, 1.22, 2.02), "a08a60"), gable((0, 4.4, .08), 2.30, 2.25, 2.00, "a08a60"),
        Piece(framing((0, 3.20, .08), (2.34, 1.18, 2.06), posts=4), DARK, wood),
        Piece(beams(((-2.3, 4.45, 2.1), (0, 6.75, 2.1)), ((2.3, 4.45, 2.1), (0, 6.75, 2.1)), ((0, 4.45, 2.1), (0, 6.7, 2.1)), ((-1.15, 5.55, 2.1), (1.15, 5.55, 2.1)), ((-.05, 5.5, 2.1), (-.95, 4.5, 2.1), .08), ((.05, 5.5, 2.1), (.95, 4.5, 2.1), .08),
                    *[((x, 1.95, 1.7), (x, 1.95, 2.42), .10) for x in (-2.1, -1.05, 0, 1.05, 2.1)]), DARK, wood),
        roof.piece("6b4630"),
        *door((-.15, .05, 1.84), wide=.68, tall=1.95, color="6b3a22"), *window((-1.42, 1.18, 1.82), 0, .42, .40, bars=(2, 1)), *window((1.22, 1.18, 1.82), 0, .42, .40, bars=(2, 1)),
        *[w for x in (-1.45, 0, 1.45) for w in window((x, 3.25, 2.10), 0, .36, .50, shutters="6e2a22" if x else None)], *window((0, 4.95, 2.12), 0, .26, .30, bars=(1, 1)),
        *window((2.36, 3.25, .0), 90, .36, .50), *window((-2.36, 3.25, .0), -90, .36, .50),
        *chimney((-1.45, 4.3, -1.0), .45, 7.65, 45),
        *barrel((-2.0, 0, 2.45), .36, .95), *barrel((-1.30, 0, 2.62), .33, .85), *crate((2.15, 0, 2.35), .30, 20), *lantern((-1.05, 1.72, 2.30)),
        *sign((1.75, 2.18, 2.72), mug_mark, size=.42), Piece(beams(((.80, 2.76, 2.1), (.80, 2.76, 2.75), .055)), DARK, wood),
    ], 7.9


def inn():
    stone = Stones((0, .40, -.10), (2.35, .50, 1.70), .28, .50, 51)
    roof = Roof((0, 4.05, -.25), 2.25, 2.30, 2.75, 0, sag=.22, seed=52, moss=.4)
    wing = Roof((1.25, 4.15, .75), 1.95, 1.42, 1.72, 90, sag=.06, seed=53, moss=.4)
    return crooked(54, (.015, 0), .11), [
        stone.piece("6e6a62"), wall((0, 2.40, -.15), (2.25, 1.68, 1.60), "93876f"), wall((1.25, 2.45, .60), (1.15, 1.70, 1.55), "93876f"),
        gable((1.25, 4.12, .60), 1.18, 1.62, 1.53, "93876f"), gable((0, 4.05, -.25), 1.62, 1.60, 2.23, "93876f").turned(90),
        Piece(framing((0, 1.60, -.15), (2.28, .86, 1.63), posts=3), DARK, wood), Piece(framing((0, 3.30, -.15), (2.28, .78, 1.63), posts=3), DARK, wood),
        Piece(framing((1.25, 1.62, .60), (1.18, .86, 1.58), posts=2, braces=False), DARK, wood), Piece(framing((1.25, 3.32, .60), (1.18, .78, 1.58), posts=2), DARK, wood),
        Piece(beams(((.05, 4.15, 2.2), (1.25, 5.8, 2.2)), ((2.45, 4.15, 2.2), (1.25, 5.8, 2.2)), ((1.25, 4.15, 2.2), (1.25, 5.75, 2.2))), DARK, wood),
        roof.piece("44505a"), wing.piece("44505a"),
        *door((-.72, .12, 1.52), wide=.56, tall=2.05, color="3f4f5c"), *window((-1.75, 1.60, 1.50), 0, .30, .48),
        *window((1.25, 1.60, 2.20), 0, .62, .50, bars=(3, 1)), *window((.72, 3.35, 2.20), 0, .28, .46, bars=(1, 1), shutters=None), *window((1.78, 3.35, 2.20), 0, .28, .46, bars=(1, 1)),
        *window((-1.75, 3.32, 1.50), 0, .30, .42, bars=(1, 1), shutters="3f4f5c"), *window((-.72, 3.32, 1.50), 0, .30, .42, bars=(1, 1)), *window((2.32, 3.3, -.7), 90, .32, .45),
        # A gallery above the door
        Piece(beams(((-2.25, 2.50, 2.25), (.05, 2.50, 2.25), .09), ((-2.2, 0, 2.25), (-2.2, 3.35, 2.25), .09), ((-.05, 2.5, 2.25), (-.05, 3.35, 2.25), .07), ((-2.25, 3.32, 2.25), (.05, 3.32, 2.25), .07), *[((x, 2.5, 2.25), (x, 3.3, 2.25), .04) for x in np.arange(-1.9, -.1, .3)]), DARK, wood),
        Piece(lambda p: box(p - vec(-1.1, 2.55, 1.88), (1.18, .05, .42), .01) + planks(p, p[:, 0] + 9, p[:, 1], .22, 55), "6b4a2c", boards(.22, 0, 55)),
        *chimney((-1.55, 4.0, -.95), .42, 7.05, 56), *lantern((-.15, 1.95, 2.05)), *barrel((2.55, 0, 2.55), .28, .75), *crate((-2.0, 0, 2.62), .25, 30),
        *sign((-1.95, 1.72, 2.62), moon_mark, size=.34, board="2c3a4c"), Piece(beams(((-2.62, 2.18, 1.4), (-2.62, 2.18, 2.66), .05), ((-2.62, 2.18, 1.45), (-2.2, 2.18, 1.45), .05)), DARK, wood),
    ], 7.3


def church():
    nave = Stones((.75, 1.75, -.35), (1.62, 1.85, 2.10), .36, .62, 61)
    tower = Stones((-1.45, 3.0, .85), (1.02, 3.10, 1.02), .36, .58, 62, taper=.06)
    roof = Roof((.75, 3.5, -.35), 2.65, 2.02, 2.42, 90, sag=.12, seed=63, moss=.5)
    spire = Spire((-1.45, 6.05, .85), 1.28, 3.1, seed=64)
    openings = lambda p: np.minimum(np.maximum(arch(p - vec(-1.45, 4.65, 0), .32, 1.05), np.abs(p[:, 2] - .85) - 2), np.maximum(arch((p - vec(0, 4.65, .85))[:, [2, 1, 0]], .32, 1.05), np.abs(p[:, 0] + 1.45) - 2))
    return crooked(65, (0, .012), .06), [
        nave.piece("66625b"), Piece(cutout(tower.shape, lambda p: np.maximum(np.minimum(openings(p), 9), 4.6 - p[:, 1])), "66625b", tower.look),
        gable((.75, 3.55, -.35), 1.62, 2.20, 2.05, "66625b", lambda p, n, c: Stones((.75, 4.6, -.35), (1.6, 3, 2.05), .36, .62, 61).look(p, n, c)),
        roof.piece("3f4652"), spire.piece("3f4652"),
        *door((-1.45, .05, 1.92), wide=.56, tall=2.35, color="4a3020", stone=True),
        *window((.95, 1.95, 1.78), 0, .55, 1.0, arched=True, light="4a4274", bars=(2, 3), color="5a554d"), Piece(lambda p: np.maximum(disc(p[:, 0], p[:, 1], .85, 4.35, .38), np.abs(p[:, 2] - 1.70) - .06), "c08a3a", rose, glow=True),
        Piece(lambda p: np.maximum(np.minimum(np.abs(disc(p[:, 0], p[:, 1], .85, 4.35, .42)) - .07, np.maximum(np.minimum(np.abs(p[:, 0] - .85), np.abs(p[:, 1] - 4.35)) - .03, disc(p[:, 0], p[:, 1], .85, 4.35, .42))), np.abs(p[:, 2] - 1.74) - .10), "5a554d", mossy(.2)),
        *[w for z in (-1.4, .1) for w in window((2.38, 1.95, z), 90, .28, .70, arched=True, light="50608a", bars=(1, 2), color="5a554d")],
        Piece(lambda p: np.minimum.reduce([box(place(p, (x, 1.1, z), t), (.22, 1.25, .30), .04) + .02 * noise(p, 4, 66) for x, z, t in ((2.42, -.65, 0), (2.42, 1.35, 0), (2.42, -2.2, 0))]), "6e6a62", mossy(.6)),
        Piece(lambda p: join(.05, cone(p, (-1.45, 5.05, .85), (-1.45, 5.35, .85), .30, .14), torus(p - vec(-1.45, 5.02, .85), .29, .05)), "8a6a2c", rusty_(.2), .45, .7),
        Piece(beams(((-2.4, 5.55, .85), (-.5, 5.55, .85), .08), ((-1.45, 5.55, .85), (-1.45, 5.3, .85), .04)), DARK, wood),
        Piece(sun_vane((-1.45, 9.45, .85)), "a88a3a", rusty_(.2), .45, .7), Piece(sun_vane((.75, 6.45, 1.95), .7), "a88a3a", rusty_(.2), .45, .7),
        Piece(lambda p: np.minimum.reduce([np.maximum(box(rotate(p, (x, .35, 2.5), z=t), (.20, .45, .07), .03), np.hypot(p[:, 0] - x, np.maximum(p[:, 1] - .55, 0)) - .26) + .015 * noise(p, 6, 67) for x, t in ((.35, 5), (1.15, -7), (1.95, 3))]), "6a675f", mossy(.8)),
        *lantern((-.72, 1.95, 2.05)),
    ], 10.1


def rose(p, n, c):
    a = np.arctan2(p[:, 0] - .85, p[:, 1] - 4.35)
    k = np.floor(a / (np.pi / 4))
    return mix(hexcol("a8452c"), hexcol("c89a3a"), (np.mod(k, 2))[:, None]) * (.8 + .25 * noise(p, 5, 68))[:, None]


def sun_vane(at, size=1.0):
    def f(p):
        q = (p - vec(*at)) / F(size)
        a = np.arctan2(q[:, 0], q[:, 1])
        ray = np.hypot(q[:, 0], q[:, 1]) - .17 - .13 * np.abs(np.cos(a * 4)) ** 3
        return np.minimum(np.maximum(ray, np.abs(q[:, 2]) - .035), cone(q, (0, -.6, 0), (0, 0, 0), .035, .03)) * size
    return f


def guild():
    hall = Stones((0, 1.95, -.30), (2.05, 2.05, 1.75), .36, .64, 71)
    left, right = (Stones((s * 1.95, 2.35, 1.05), (.92, 2.45, .92), .36, .56, 72 + s, True, taper=.10) for s in (-1, 1))
    roof = Roof((0, 3.95, -.30), 2.45, 2.20, 2.15, 90, sag=.12, seed=74, moss=.4)
    return crooked(75, (0, 0), .05), [
        hall.piece("66625c"), left.piece("66625c"), right.piece("66625c"), roof.piece("34443c"),
        *[Spire((s * 1.95, 4.70, 1.05), 1.16, 2.35, True, 76 + s).piece("34443c") for s in (-1, 1)],
        gable((0, 3.95, -.30), 2.0, 2.12, 1.78, "7a6e5a"),
        Piece(beams(((-1.5, 4.55, 1.52), (0, 6.1, 1.52)), ((1.5, 4.55, 1.52), (0, 6.1, 1.52)), ((-1.35, 4.02, 1.52), (1.35, 4.02, 1.52)), ((0, 5.2, 1.52), (0, 6.1, 1.52)), w=.10), DARK, wood),
        *door((0, .05, 1.52), wide=.82, tall=2.55, color="5a2e20", stone=True),
        *[w for s in (-1, 1) for w in window((s * 1.95, 2.9, 1.92), 0, .13, .42, arched=True, bars=(0, 1), color="4a463f")], *window((-2.09, 2.6, -.9), -90, .3, .5), *window((2.09, 2.6, -.9), 90, .3, .5),
        *[banner((s * 1.95, 1.72, 2.03)) for s in (-1, 1)],
        # A shield with crossed swords over the door
        Piece(shield, "4c5333", crest, .7, .2), Piece(swords, "a5a7aa", rusty_(.25), .4, .7),
        *[x for s in (-1, 1) for x in brazier((s * 1.12, 0, 2.55))],
        Piece(lambda p: np.minimum(box(p - vec(0, .02, 2.15), (1.25, .10, .55), .04), box(p - vec(0, .10, 1.95), (1.05, .10, .35), .04)) + .02 * noise(p, 3, 78), "66625c", mossy(.4)),
    ], 7.4


def bank():
    """Low, thick and barred, with a gold coin as big as a cartwheel over the door."""
    hall = Stones((0, 1.60, -.30), (2.20, 1.70, 1.75), .40, .74, 151)
    roof = Roof((0, 3.10, -.30), 1.90, 2.45, 2.15, 90, sag=.08, seed=152, moss=.35)
    pillars = [Stones((s * 1.12, 1.35, 2.25), (.25, 1.35, .25), .45, .60, 153 + s, True, taper=.12, moss=.3) for s in (-1, 1)]
    porch = lambda p: np.minimum(box(p - vec(0, 2.78, 1.95), (1.60, .15, .62), .04), box(p - vec(0, 2.98, 1.92), (1.72, .06, .70), .03)) + .02 * noise(p, 3, 156)
    ends = lambda p: np.minimum.reduce([box(p - vec(s * 1.12, y, 2.25), (.34, .09, .32), .03) for s in (-1, 1) for y in (.16, 2.58)]) + .015 * noise(p, 4, 157)
    steps = lambda p: np.minimum(box(p - vec(0, .02, 2.10), (1.65, .10, .72), .04), box(p - vec(0, .10, 1.95), (1.50, .10, .55), .04)) + .02 * noise(p, 3, 158)

    def coin(p):
        q = p - vec(0, 4.02, 1.62)
        r = np.hypot(q[:, 0], q[:, 1])
        d = np.maximum(r - .52, np.abs(q[:, 2]) - .07 - .035 * smoothstep(.40, .44, r))
        return np.maximum(d, -np.maximum(np.abs(q[:, 0]), np.abs(q[:, 1])) + .13) * .85
    return crooked(159, (0, .006), .05), [
        hall.piece("716d66"), *[x.piece("8a857a") for x in pillars], roof.piece("3a4a58"),
        gable((0, 3.10, -.30), 2.2, 1.70, 1.80, "8d8468"),
        Piece(beams(((-2.1, 3.12, 1.54), (0, 4.78, 1.54)), ((2.1, 3.12, 1.54), (0, 4.78, 1.54)), ((-2.1, 3.16, 1.54), (2.1, 3.16, 1.54)), w=.10), DARK, wood),
        Piece(porch, "8a857a", mossy(.3)), Piece(ends, "8a857a", mossy(.2)), Piece(steps, "716d66", mossy(.4)),
        Piece(coin, "d0a03a", rusty_(.12), .38, .8),
        *door((0, .05, 1.50), wide=.66, tall=2.25, color="3d2c22", stone=True),
        *[w for s in (-1, 1) for w in window((s * 1.72, 1.62, 1.48), 0, .27, .48, bars=(3, 1), color=IRON)],
        *[w for s in (-1, 1) for z in (-1.2, .3) for w in window((s * 2.23, 1.75, z), s * 90, .26, .36, bars=(3, 0), color=IRON)],
        *[x for s in (-1, 1) for x in lantern((s * .78, 2.28, 2.20))],
        *chimney((1.25, 2.9, -1.35), .34, 5.25, 160),
        *crate((-2.35, 0, 2.15), .30, 12), *barrel((2.30, 0, 2.10), .30, .78),
    ], 5.4


def banner(at):
    x, y, z = at

    def f(p):
        q = p - vec(*at)
        sheet = np.abs(q[:, 2] + .05 * np.sin(q[:, 0] * 9 + q[:, 1] * 2) + .55 * q[:, 0] ** 2) - .025
        d = np.maximum(np.maximum(sheet, np.abs(q[:, 0]) - .34), np.maximum(q[:, 1] - .75, -.85 + .40 * np.abs(np.abs(q[:, 0]) - .17) * 2.2 - q[:, 1] - .10))
        return np.minimum(d * .8, path(q, [(-.45, .77, .02), (.45, .77, .02)], [.04, .04]))

    def look(p, n, c):
        q = p - vec(*at)
        c = tint(c, "b9954a", smoothstep(.05, -.02, swords_mark(q[:, 0] / .27, (q[:, 1] - .1) / .27)))
        c = tint(c, "b9954a", smoothstep(.02, .01, np.abs(np.abs(q[:, 0]) - .29) - .012))
        return c * (1 + .12 * noise(p, 8, 79))[:, None]
    return Piece(f, "6e2420", look)


def shield(p):
    q = p - vec(0, 4.72, 1.60)
    x = np.abs(q[:, 0])
    outline = np.maximum(x - .46, np.maximum(q[:, 1] - .45, np.hypot(x + .35, q[:, 1] - .15) - .92))
    return np.maximum(outline, np.abs(q[:, 2] - .10 + .25 * x ** 2) - .06) * .85


def crest(p, n, c):
    q = p - vec(0, 4.72, 1.60)
    x = np.abs(q[:, 0])
    outline = np.maximum(x - .46, np.maximum(q[:, 1] - .45, np.hypot(x + .35, q[:, 1] - .15) - .92))
    return tint(c, "b9954a", smoothstep(-.09, -.07, outline))


def swords(p):
    q = p - vec(0, 4.72, 1.82)
    d = np.full(len(p), 9, F)
    for s in (-1, 1):
        a, b = (q[:, 0] * s + q[:, 1]) * .7071, (q[:, 1] - q[:, 0] * s) * .7071
        z = q[:, 2] - .02 * s
        d = np.minimum(d, np.maximum(np.maximum(np.abs(b) - .05 * smoothstep(.85, .62, a), np.abs(z) - .02), np.maximum(a - .85, -.42 - a)))
        d = np.minimum(d, np.maximum(np.maximum(np.abs(a + .42) - .035, np.abs(b) - .17), np.abs(z) - .035))
        d = np.minimum(d, np.maximum(np.maximum(np.abs(a + .58) - .16, np.abs(b) - .032), np.abs(z) - .03))
    return d * .8


def brazier(at):
    x, y, z = at

    def iron(p):
        q = p - vec(*at)
        bowl = np.maximum(np.abs(length(q - vec(0, 1.12, 0)) - .27) - .02, q[:, 1] - 1.12)
        d = np.minimum(bowl, torus(q - vec(0, 1.12, 0), .27, .03))
        for a in (0, 120, 240):
            c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
            d = np.minimum(d, cone(q, (s * .30, 0, c * .30), (s * .12, .95, c * .12), .028, .024))
        return d
    return [Piece(iron, IRON, rusty_(.5), .55, .6), Piece(lambda p: ellipsoid(p - vec(*at), (0, 1.12, 0), (.23, .13, .23)) + .05 * noise(p, 7, 80), "ff8a22", embers, glow=True)]


def cave():
    """The way down: a hole in the hill, propped open, that somebody marked with skulls."""
    def rock(p):
        q = p * vec(1, 1, 1)
        d = ellipsoid(q, (0, -.4, -1.6), (4.9, 4.7, 4.2)) + .55 * noise(p, .55, 101)
        near, second, ident = cells(p + .35 * np.stack([noise(p, .9, 102), noise(p, .9, 103), noise(p, .9, 104)], 1), .72, 105)
        d = d - .38 * (ident - .5) + .30 * smoothstep(.16, .0, second - near) + .06 * noise(p, 2.6, 106)
        hole = np.maximum(arch(p - vec(0, -.3, 0), 1.45 + .12 * noise(p, 1.1, 107), 3.25), -1.4 - p[:, 2])
        d = cut(.25, d, hole)
        floor = np.maximum(np.maximum(np.abs(p[:, 0]) - 1.7, np.abs(p[:, 1] + .08) - .13), np.abs(p[:, 2] - .3) - 2.0) + .05 * noise(p, 1.8, 110)
        return np.minimum(np.maximum(d, -.35 - p[:, 1]) * .6, floor)

    def look(p, n, c):
        near, second, ident = cells(p, .72, 105)
        c = c * (.75 + .45 * ident)[:, None]
        c = tint(c, "0a0808", smoothstep(2.5, .9, p[:, 2]) * (arch(p - vec(0, -.3, 0), 1.75, 3.5) < 0) * .97)
        k = smoothstep(.45, .9, n[:, 1]) + .35 * noise(p, 1.2, 108)
        return tint(c, "46502a", smoothstep(.45, 1.0, k) * .8)

    def skulls(p):
        d = np.full(len(p), 9, F)
        for x, y, z, s, t in ((0, 3.68, 2.92, .42, 0), (-1.95, 1.95, 2.95, .30, -14), (1.95, 1.95, 2.95, .30, 14)):
            q = rotate(p, (x, y, z), x=-8, y=t) / F(s)
            k = join(.25, ellipsoid(q, (0, .15, -.1), (.85, .80, .95)), ellipsoid(q, (0, -.55, .30), (.50, .42, .46)))
            k = cut(.10, k, ellipsoid(mirror(q), (.34, .02, .86), (.25, .23, .35)))
            k = cut(.06, k, ellipsoid(q, (0, -.32, .95), (.11, .17, .2)))
            k = np.maximum(k, -np.maximum(np.maximum(np.abs(np.mod(q[:, 0] / .16, 1) - .5) * .16 - .012, q[:, 1] + .66), .5 - q[:, 2]))
            d = np.minimum(d, k * s)
        return d * .8
    timber = beams(((-1.75, -.3, 2.45), (-1.55, 3.05, 2.45), .22), ((1.75, -.3, 2.45), (1.55, 3.05, 2.45), .22), ((-2.25, 3.18, 2.45), (2.25, 3.30, 2.45), .24), ((-1.6, 2.2, 2.45), (-.85, 3.1, 2.45), .12), ((1.6, 2.2, 2.45), (.85, 3.1, 2.45), .12),
                   ((-1.55, -.3, .9), (-1.45, 2.9, .9), .18), ((1.55, -.3, .9), (1.45, 2.9, .9), .18), ((-1.8, 2.95, .9), (1.8, 2.95, .9), .18), ((-1.95, -.3, 2.95), (-1.95, 1.75, 2.95), .06), ((1.95, -.3, 2.95), (1.95, 1.75, 2.95), .06))
    stones = [(-2.6, .1, 3.0), (2.7, .15, 2.9), (-3.2, .1, 2.6), (3.3, .1, 2.4), (-2.35, .05, 3.6), (2.3, .0, 3.55)]
    return (lambda p: p), [Piece(rock, "4c4a45", look), Piece(timber, "4a3826", wood), Piece(skulls, "9a8c68", lambda p, n, c: tint(c, "3a2e20", smoothstep(-.1, .6, noise(p, 3, 109)) * .5)), heap(stones, .36, "4c4a45", 5),
                           # The dream's own light, far inside
                           Piece(lambda p: ellipsoid(p, (0, 1.1, -1.35), (1.0, 1.5, .22)) + .08 * noise(p, 2.5, 116), "3a1c66", lambda p, n, c: c * (.04 + np.clip(.8 + .6 * noise(p, 2.2, 117), 0, 1.3) * smoothstep(1.25, .2, length((p - vec(0, 1.0, -1.2)) * vec(1, .8, 0))))[:, None], glow=True),
                           *lantern((-1.12, 2.55, 2.75)), *lantern((1.12, 2.55, 2.75))], 4.6


def campfire():
    def charred(p, n, c):
        return tint(wood(p, n, c), "120e0c", smoothstep(.75, .25, np.hypot(p[:, 0], p[:, 2]) + .1 * noise(p, 6, 111)) * .9)
    lines = [((np.cos(a) * .62, .05, np.sin(a) * .62), (-np.cos(a) * .10, .42, -np.sin(a) * .10), .075) for a in np.radians([10, 82, 154, 226, 298])]
    ring = [(np.cos(a) * .95, .06, np.sin(a) * .95) for a in np.arange(0, 2 * np.pi, 2 * np.pi / 11)]
    logs_ = lambda p: np.min([cone(p, a, b, r, r * .8) for a, b, r in lines], 0) + .014 * noise(p, 10, 112)
    return (lambda p: p), [heap(ring, .19, "66625c", 6), Piece(logs_, "54402c", charred), Piece(lambda p: ellipsoid(p, (0, .04, 0), (.62, .13, .62)) + .05 * noise(p, 7, 113), "ff7a1a", lambda p, n, c: tint(embers(p, n, c), "1a1210", smoothstep(-.1, .35, noise(p, 5, 114) + .8 * np.hypot(p[:, 0], p[:, 2]) - .3)), glow=True)], .6


def fountain():
    """A mossy basin with a pillar and a bowl in the middle. The game adds the water."""
    ring = Stones((0, .20, 0), (1.10, .34, 1.10), .27, .44, 120, round_=True)
    rim = lambda p: torus((p - vec(0, .56, 0)) * vec(1, 1.5, 1), 1.02, .13) * .7 + .02 * noise(p, 4, 121)
    inside = lambda p: cylinder(p - vec(0, .55, 0), .88, .42, .05)

    def pillar(p):
        around = np.arctan2(p[:, 0], p[:, 2])
        d = join(.08, cylinder(p - vec(0, .25, 0), .30, .16, .04), cone(p, (0, .2, 0), (0, 1.35, 0), .19, .13), ellipsoid(p, (0, 1.0, 0), (.21, .08, .21)))
        d = d + .014 * np.cos(around * 8) * smoothstep(.45, .55, p[:, 1])
        bowl = cut(.05, ellipsoid(p, (0, 1.52, 0), (.58, .26, .58)), cylinder(p - vec(0, 1.85, 0), .47, .30, .08))
        bowl = np.maximum(bowl, p[:, 1] - 1.64)
        knob = np.minimum(cone(p, (0, 1.35, 0), (0, 1.86, 0), .09, .06), ellipsoid(p, (0, 1.93, 0), (.12, .13, .12)))
        return join(.05, d, bowl, knob) * .85 + .012 * noise(p, 6, 122)

    def wet(p, n, c):
        c = tint(c, "3f4a26", smoothstep(.05, .8, noise(p, 2.2, 123) + .35 * n[:, 1]) * .75)
        return tint(c, "26302a", smoothstep(.55, .25, p[:, 1]) * (np.hypot(p[:, 0], p[:, 2]) < .92) * .8)
    floor = lambda p: cylinder(p - vec(0, .06, 0), .98, .08) + .01 * noise(p, 5, 124)
    basin = ring.piece("77736a")
    basin.shape = cutout(basin.shape, inside)
    return (lambda p: p), [basin, Piece(cutout(rim, inside), "88837a", wet), Piece(pillar, "88837a", wet), Piece(floor, "4c5048", wet)], 2.1


def bench():
    """Two boards to sit on and one to lean on. The seat is .46 m up."""
    legs = beams(((-.72, -.2, -.20), (-.72, .40, -.20), .065), ((.72, -.2, -.20), (.72, .40, -.20), .065), ((-.72, -.2, .24), (-.72, .40, .24), .065), ((.72, -.2, .24), (.72, .40, .24), .065),
                 ((-.72, .36, -.24), (-.72, .36, .28), .05), ((.72, .36, -.24), (.72, .36, .28), .05), ((-.72, .3, -.24), (-.74, .98, -.36), .05), ((.72, .3, -.24), (.70, .96, -.36), .05), ((-.72, .14, .02), (.72, .14, .02), .035))

    def slabs(p):
        rough = .010 * noise(p, 7, 130)
        d = np.minimum(box(rotate(p, (.01, .43, .15), y=1.2), (.95, .035, .125), .018), box(rotate(p, (-.02, .43, -.12), y=-1), (.93, .035, .125), .018))
        return np.minimum(d, np.minimum(box(rotate(p, (0, .86, -.29), x=-10, z=1.2), (.93, .10, .032), .018), box(rotate(p, (.02, .63, -.25), x=-10, z=-.8), (.90, .07, .032), .018))) + rough
    grain_ = lambda p, n, c: tint(c * (1 + .28 * noise(p * vec(.09, 1, 1), 17, 131))[:, None], "46502a", smoothstep(.35, .9, noise(p, 1.7, 132)) * .4)
    return (lambda p: p), [Piece(legs, "4a3826", wood), Piece(slabs, "7a5c3a", grain_)], 1.05


def signpost():
    """A post with a board cut to a point. It points to +x."""
    post = beams(((0, -.3, 0), (.03, 2.05, 0), .075))

    def board(p):
        q = rotate(p, (.22, 1.66, .10), z=3)
        tip = (np.abs(q[:, 1]) * .8 + q[:, 0] - .72) * .78
        notch = (-.62 - q[:, 0] + .10 * np.cos(q[:, 1] * 25)) * .8
        return np.maximum(np.maximum(box(q, (.9, .21, .035), .012), tip), notch) + .008 * noise(p, 7, 140)

    def carved(p, n, c):
        q = rotate(p, (.22, 1.66, .10), z=3)
        c = c * (1 + .28 * noise(p * vec(.09, 1, 1), 17, 141))[:, None]
        # Scratches that pass for writing, over a painted edge
        line = (np.abs(np.abs(q[:, 1]) - .055) < .030) * (np.abs(q[:, 0] + .05) < .42) * (noise(q * vec(1, .2, 0), 13, 142) > -.15)
        return tint(c, "20150d", line * .8)
    nails = lambda p: np.minimum(ellipsoid(p, (0, 1.75, .145), (.025, .025, .02)), ellipsoid(p, (.02, 1.56, .145), (.025, .025, .02)))
    stones = [(-.14, .02, .10), (.15, .0, .08), (.02, .02, -.17)]
    return (lambda p: p), [Piece(post, "54402c", wood), Piece(board, "86683f", carved), Piece(nails, IRON, None, .55, .5), heap(stones, .13, "66625c", 8)], 2.1


def tent():
    """A soldiers' tent in Lord Goldworth's red and gold, with a lamp burning inside. For the raiders' camp."""
    TALL = 3.25

    def wide(y):
        return 2.35 * np.clip(1 - y / TALL, 0, 1) ** 1.12 + .04

    def cloth(p):
        y = p[:, 1]
        folds = .035 * np.sin(p[:, 2] * 5.2 + .8 * np.sin(y * 2)) * smoothstep(2.9, .6, y) + .03 * noise(p, 1.3, 180)
        sag = .10 * smoothstep(1.9, 0, np.abs(p[:, 2]))
        side = (np.abs(p[:, 0]) - wide(y + sag) - folds) * .72
        d = np.maximum(np.maximum(side, np.abs(p[:, 2]) - 2.25 - .03 * noise(p, 2, 181)), -.2 - y)
        hollow = np.maximum(np.maximum((np.abs(p[:, 0]) - wide(y + .10) * .52 + .16 * y) * .7, 1.0 - p[:, 2]), y - 2.35)
        return cut(.05, d, hollow)

    def striped(p, n, c):
        c = tint(c, "b08a3c", smoothstep(.05, .02, np.abs(np.abs(p[:, 2]) - 1.95) - .10) * (np.abs(n[:, 2]) < .7))
        hem = smoothstep(.03, .0, np.abs(p[:, 1] - .32 - .10 * np.abs(np.mod(p[:, 2] / .5, 1) - .5)) - .05)
        c = tint(c, "b08a3c", hem * (np.abs(n[:, 2]) < .7))
        c = tint(c, "2a120f", smoothstep(2.15, 1.5, p[:, 2]) * (np.abs(p[:, 0]) < wide(p[:, 1]) * .5) * (p[:, 2] > .95) * .85)
        c = tint(c, "33241a", smoothstep(.55, .0, p[:, 1] + .25 * noise(p, 2.5, 182)) * .6)
        return c * (1 + .14 * noise(p, 6, 183))[:, None]
    poles = beams(((-.42, -.2, 2.33), (.10, 3.85, 2.30), .055), ((.42, -.2, 2.36), (-.10, 3.85, 2.36), .055), ((0, 3.22, -2.45), (0, 3.22, 2.45), .06), ((0, 3.2, -2.36), (0, 3.7, -2.36), .05),
                  *[((s * 2.35, .55, z), (s * 2.95, -.1, z * 1.1), .02) for s in (-1, 1) for z in (-1.7, 0, 1.7)], *[((s * 2.90, -.2, z * 1.1), (s * 2.99, .28, z * 1.1), .045) for s in (-1, 1) for z in (-1.7, 0, 1.7)])

    def pennant(p):
        q = p - vec(.03, 3.72, 2.33)
        long = q[:, 0] / 1.15
        return np.maximum(np.maximum(np.abs(q[:, 2] - .07 * np.sin(q[:, 0] * 6)) - .02, np.abs(q[:, 1]) - .24 * (1 - long)), -q[:, 0]) * .7
    return (lambda p: p), [
        Piece(cloth, "7d2520", striped, wear=.3), Piece(poles, "54402c", wood), Piece(pennant, "c79a34", None, wear=.2),
        Piece(lambda p: box(p - vec(0, .85, 1.02), (.62, .80, .03), .02), "ff9a3c", lambda p, n, c: c * (.10 + .75 * smoothstep(1.0, .1, np.hypot(p[:, 0], p[:, 1] - .75)))[:, None], glow=True),
        *crate((1.45, 0, 2.95), .30, 20), *barrel((-1.55, 0, 2.90), .28, .72),
    ], 4.0


def torch():
    """A torch as tall as a man, driven into the ground. The game adds its flame, 2.2 m up."""
    pole = beams(((0, -.3, 0), (.02, 2.0, 0), .05))
    basket = lambda p: np.minimum.reduce([torus(p - vec(.02, y, 0), r, .018) for y, r in ((1.92, .10), (2.12, .15))] + [cone(p, (.02 + .09 * np.cos(a), 1.88, .09 * np.sin(a)), (.02 + .16 * np.cos(a), 2.18, .16 * np.sin(a)), .016, .014) for a in np.radians([0, 72, 144, 216, 288])])
    return (lambda p: p), [Piece(pole, "4a3826", wood), Piece(basket, IRON, rusty_(.4), .55, .6), Piece(lambda p: ellipsoid(p, (.02, 2.08, 0), (.12, .11, .12)) + .03 * noise(p, 9, 184), "ff7a1a", embers, glow=True),
                           heap([(-.13, .02, .08), (.13, .0, .07), (.0, .02, -.15)], .12, "66625c", 9)], 2.3


def store():
    """The general store: a wide shop window under a striped awning, and goods spilling onto the street."""
    stone = Stones((0, .35, -.25), (2.20, .45, 1.60), .27, .46, 151)
    roof = Roof((0, 3.05, -.25), 1.95, 2.10, 2.55, 0, sag=.18, seed=152, patches=.10, moss=.4)
    front = Roof((.95, 3.15, .55), 1.45, 1.00, 1.45, 90, sag=.05, seed=153, moss=.4)
    tilt = lambda p: rotate(p, (.75, 2.38, 1.98), x=26)
    return crooked(154, (.012, .01), .09), [
        stone.piece("6e6a62"), wall((0, 1.90, -.25), (2.08, 1.22, 1.48), "a89468"), wall((.95, 3.35, .50), (.78, .75, 1.10), "a89468"),
        Piece(framing((0, 1.88, -.25), (2.11, 1.18, 1.51), posts=2), DARK, wood),
        roof.piece("7a4a34"), front.piece("7a4a34"),
        *door((-1.25, .12, 1.34), wide=.52, tall=2.05, color="3f5a4c"),
        *window((.75, 1.45, 1.32), 0, .98, .55, bars=(4, 1)), *window((.95, 3.45, 1.62), 0, .30, .36, bars=(1, 1), shutters="3f5a4c"), *window((2.14, 1.75, -.35), 90, .34, .45),
        Piece(lambda p: box(tilt(p), (1.32, .035, .62), .02) + .03 * np.sin(p[:, 0] * 9.4) * smoothstep(-.1, .6, tilt(p)[:, 2]), "b9a987",
              lambda p, n, c: tint(c, "8e2f28", smoothstep(-.1, .1, np.sin(p[:, 0] * 9.4 + 1.2)) * .95) * (1 + .1 * noise(p, 8, 155))[:, None], wear=.2),
        Piece(beams(((-.50, 0, 2.48), (-.50, 2.14, 2.48), .055), ((2.00, 0, 2.48), (2.00, 2.14, 2.48), .055), ((-.52, 2.12, 2.48), (2.02, 2.12, 2.48), .05)), DARK, wood),
        # A trestle of goods under the awning
        Piece(lambda p: box(p - vec(.80, .74, 1.95), (.85, .04, .30), .01) + planks(p, p[:, 2] + 9, p[:, 0], .2, 156), "72522f", wood),
        Piece(beams(((.05, 0, 1.75), (.05, .72, 1.75), .04), ((.05, 0, 2.15), (.05, .72, 2.15), .04), ((1.55, 0, 1.75), (1.55, .72, 1.75), .04), ((1.55, 0, 2.15), (1.55, .72, 2.15), .04)), DARK, wood),
        Piece(lambda p: np.minimum.reduce([ellipsoid(p, (.15 + .21 * i, .88 + .02 * (i % 2), 1.86 + .16 * (i % 2)), (.12, .12, .12)) for i in range(4)]), "a8402c", None),
        Piece(lambda p: np.minimum(ellipsoid(p, (1.15, .92, 1.95), (.17, .20, .15)), ellipsoid(p, (1.45, .88, 1.98), (.15, .15, .14))) + .02 * noise(p, 7, 157), "a8936a", None),
        *barrel((-2.15, 0, 1.85), .34, .90), *barrel((-1.98, 0, 2.52), .28, .72), *crate((2.45, 0, 1.75), .30, 12), *crate((2.42, .60, 1.72), .22, 34),
        *chimney((-1.45, 2.8, -.90), .36, 5.55, 158), *lantern((-1.95, 1.90, 1.55)),
        *sign((-1.10, 2.95, 1.95), sack_mark, size=.36, ink="d8b65a", board="2f4438"), Piece(beams(((-1.85, 3.46, 1.2), (-1.85, 3.46, 1.98), .05)), DARK, wood),
    ], 6.0


def sack_mark(u, v):
    """A tied sack with a coin on it."""
    body = np.hypot(u / 1.05, (v + .14) / 1.0) - .40
    neck = np.maximum(np.abs(u) - .13 - .35 * np.clip(v - .28, 0, 1), np.abs(v - .34) - .16)
    return np.maximum(np.minimum(body, neck), -(np.abs(disc(u, v, 0, -.14, .20)) - .03))


def treasury():
    """A squat strongroom: thick walls, barred slits and an iron door that nobody could carry away."""
    vault = Stones((0, 1.55, -.25), (2.25, 1.65, 1.90), .42, .74, 161, moss=.35)
    corners = [Stones((x * 2.12, 1.75, z), (.52, 1.88, .52), .40, .60, 162 + i, taper=.05, moss=.4) for i, (x, z) in enumerate(((-1, 1.52), (1, 1.52), (-1, -2.02), (1, -2.02)))]
    roof = Spire((0, 3.42, -.25), 2.35, 1.95, seed=167, moss=.3)
    return crooked(168, (0, 0), .04), [
        vault.piece("5f5d5c"), *[c.piece("6a6763") for c in corners],
        # A ledge round the top, on stone teeth
        Piece(lambda p: np.minimum(box(p - vec(0, 3.26, -.25), (2.45, .13, 2.10), .03), np.maximum(box(p - vec(0, 3.02, -.25), (2.40, .13, 2.05), .02), .09 - np.abs(np.mod(np.where(np.abs(p[:, 0]) / 2.4 > np.abs(p[:, 2] + .25) / 2.05, p[:, 2], p[:, 0]) / .5, 1) - .5) * .5)) + .02 * noise(p, 4, 169), "6a6763", mossy(.3)),
        roof.piece("39424c"),
        *[Spire((x * 2.12, 3.60, z), .66, 1.05, seed=170 + i, moss=.3).piece("39424c") for i, (x, z) in enumerate(((-1, 1.52), (1, 1.52), (-1, -2.02), (1, -2.02)))],
        *door((0, .10, 1.68), wide=.78, tall=2.30, color="4a4d52", stone=True),
        # Iron straps and rivets across the door, and a lock as big as a head
        Piece(lambda p: np.minimum(np.maximum(np.minimum.reduce([np.abs(p[:, 1] - y) - .07 for y in (.55, 1.15, 1.75)]), np.maximum(np.abs(p[:, 0]) - .74, np.abs(p[:, 2] - 1.78) - .035)),
                                   np.minimum.reduce([ellipsoid(p, (x, y, 1.82), (.045, .045, .03)) for x in (-.6, -.3, .3, .6) for y in (.55, 1.15, 1.75)])), IRON, rusty_(.35), .5, .7),
        Piece(lambda p: np.maximum(np.maximum(disc(p[:, 0], p[:, 1], 0, 1.15, .24), np.abs(p[:, 2] - 1.84) - .06), -np.minimum(disc(p[:, 0], p[:, 1], 0, 1.20, .055), rect(p[:, 0], p[:, 1], 0, 1.09, .025, .09))), "b08a3a", rusty_(.15), .4, .8),
        *[w for s in (-1, 1) for w in window((s * 1.28, 2.05, 1.66), 0, .13, .42, bars=(1, 3), color="3a3836")], *[w for s in (-1, 1) for w in window((s * 2.26, 2.05, -.25), 90 * s, .13, .42, bars=(1, 3), color="3a3836")],
        # A gilded chest over the door
        Piece(chest_mark, "c09a40", rusty_(.12), .4, .8),
        *[x for s in (-1, 1) for x in brazier((s * 1.18, 0, 2.55))],
        Piece(lambda p: np.minimum(box(p - vec(0, .02, 2.25), (1.30, .10, .55), .04), box(p - vec(0, .12, 2.02), (1.10, .10, .35), .04)) + .02 * noise(p, 3, 174), "66625c", mossy(.3)),
    ], 5.9


def chest_mark(p):
    q = p - vec(0, 2.80, 1.72)
    base = box(q - vec(0, -.12, 0), (.34, .14, .09), .02)
    lid = np.maximum(np.maximum(np.hypot(q[:, 0] / 1.7, q[:, 1] - .03) - .20, .05 - q[:, 1]), np.abs(q[:, 2]) - .09)
    return np.minimum(np.minimum(base, lid), box(q - vec(0, .02, .08), (.06, .08, .04), .01)) * .8


def altar():
    """A black slab on a carved foot, stained with what was given before. It stands inside the cave mouth."""
    def foot(p):
        d = np.minimum(box(p - vec(0, .10, 0), (.95, .12, .62), .03), box(p - vec(0, .26, 0), (.80, .08, .48), .03))
        block = box(p - vec(0, .56, 0), (.62, .28, .34), .04)
        groove = np.abs(np.mod(p[:, 0] / .26, 1) - .5) * .26 - .022
        return np.minimum(d, cut(.02, block, np.maximum(groove, .34 - .03 - np.abs(p[:, 2])))) + .018 * noise(p, 5, 181)

    def slab(p):
        d = box(p - vec(0, .93, 0), (.92, .10, .52), .03) + .016 * noise(p, 4, 182)
        return cut(.03, d, ellipsoid(p, (0, 1.08, 0), (.52, .13, .30)))

    def stained(p, n, c):
        k = smoothstep(.75, .1, np.hypot(p[:, 0] / 1.1, p[:, 2] / .65) + .25 * noise(p, 4, 183)) * smoothstep(.80, .92, p[:, 1])
        run = smoothstep(.1, .5, noise(p * vec(1, .12, 1), 6, 184)) * smoothstep(.45, .85, p[:, 1])
        return tint(c, "4a0f10", np.clip(k + run * .6, 0, 1) * .8)

    def rune(p):
        q = p - vec(0, .56, .36)
        ring = np.abs(np.hypot(q[:, 0], q[:, 1]) - .17) - .018
        cross = np.minimum(np.abs(q[:, 0] - q[:, 1]) * .707, np.abs(q[:, 0] + q[:, 1]) * .707) - .014
        return np.maximum(np.minimum(ring, np.maximum(cross, np.hypot(q[:, 0], q[:, 1]) - .17)), np.abs(q[:, 2]) - .03)

    def candles(p):
        return np.minimum.reduce([np.maximum(np.hypot(p[:, 0] - x, p[:, 2] - z) - r - .012 * noise(p, 14, 185), np.abs(p[:, 1] - 1.0 - h / 2) - h / 2) for x, z, r, h in WICKS])
    skulls = lambda p: np.minimum.reduce([np.minimum(ellipsoid(p, (x, .32, .50), (.10, .11, .12)), box(p - vec(x, .23, .56), (.055, .05, .05), .02)) for x in (-.68, .68)])
    eyes = lambda p, n, c: tint(c, "120d0a", np.max([smoothstep(.040, .028, np.hypot(p[:, 0] - x - s * .042, p[:, 1] - .315)) * (p[:, 2] > .55) for x in (-.68, .68) for s in (-1, 1)], 0) * .95)
    return (lambda p: p), [Piece(foot, "4a474c", mossy(.25)), Piece(slab, "38353b", stained, .7), Piece(rune, "9a4cff", lit, glow=True),
        Piece(candles, "d9cba6", None, wear=.1), Piece(lambda p: np.minimum.reduce([ellipsoid(p, (x, 1.06 + h, z), (.022, .05, .022)) for x, z, r, h in WICKS]), "ffb648", lit, glow=True),
        Piece(skulls, "b8a988", eyes)], 1.5


WICKS = ((-.78, -.34, .055, .26), (-.66, -.42, .045, .15), (.78, -.34, .055, .22), (.68, -.42, .040, .33), (-.80, .36, .045, .12))


# Half the width and depth, faces, texture size, and the step it is sculpted with.
BUILDINGS = {
    "house": (house, (3.0, 3.0), 11000, 2048, .042), "manor": (manor, (3.2, 3.1), 14000, 2048, .046), "cottage": (cottage, (2.8, 2.8), 9000, 2048, .042), "blacksmith": (blacksmith, (3.1, 3.0), 12000, 2048, .044),
    "farm": (farm, (3.1, 3.0), 14000, 2048, .042), "mill": (mill, (3.0, 3.0), 10000, 2048, .044), "mill_sails": (mill_sails, (2.6, .3), 3000, 1024, .026),
    "tavern": (tavern, (3.1, 3.1), 13000, 2048, .046), "inn": (inn, (3.2, 3.1), 13000, 2048, .046), "church": (church, (3.1, 3.0), 12000, 2048, .050),
    "store": (store, (3.1, 3.0), 12000, 2048, .044), "treasury": (treasury, (3.1, 3.1), 12000, 2048, .046), "altar": (altar, (1.1, .8), 4000, 1024, .014),
    "guild": (guild, (3.3, 3.1), 13000, 2048, .048), "bank": (bank, (3.1, 3.1), 12000, 2048, .046), "cave": (cave, (5.8, 6.2), 11000, 2048, .060), "campfire": (campfire, (1.3, 1.3), 1800, 512, .022),
    "fountain": (fountain, (1.3, 1.3), 5000, 1024, .022), "bench": (bench, (1.1, .6), 1800, 512, .014), "sign": (signpost, (1.2, .4), 1400, 512, .014),
    "tent": (tent, (3.2, 3.3), 7000, 1024, .040), "torch": (torch, (.4, .4), 900, 512, .012),
}


if __name__ == "__main__":
    quick = "quick" in sys.argv
    for name in [a for a in sys.argv[1:] if a in BUILDINGS] or BUILDINGS:
        make, (w, d), faces, size, step = BUILDINGS[name]
        warp, pieces, top = make()
        parts = [x.part(warp) for x in pieces]
        low, high = tuple(v / K for v in (-w, -.35, -d)), tuple(v / K for v in (w, top + .4, d + (.4 if name != "campfire" else 0)))
        out = OUT % ("props" if name == "altar" else "town", name)
        mesh.save_static(out, [(name, parts, low, high, step / K * (1.9 if quick else 1), faces // (2 if quick else 1), size // (4 if quick else 1), (0, 0, 0))], K)
