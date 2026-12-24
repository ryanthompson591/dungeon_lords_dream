"""Sculpting with signed distance fields.

A model is a list of Parts. Each Part is a function giving the distance from points to its surface, a paint
function and skin weights. sculpt() turns the parts into a mesh; bake() paints detail finer than the mesh into textures.
"""
import numpy as np

F = np.float32


def vec(*v):
    return np.array(v, F)


def length(p):
    return np.sqrt(np.einsum("...i,...i->...", p, p))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def mirror(p):
    """Folds space so that a shape made on the +x side appears on both sides."""
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def rotate(p, center, x=0.0, y=0.0, z=0.0):
    """Moves points into the frame of a shape turned by the given degrees about its center."""
    q = p - vec(*center)
    for axis, angle in ((2, z), (1, y), (0, x)):
        if angle:
            c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
            i, j = [(1, 2), (2, 0), (0, 1)][axis]
            a, b = q[:, i].copy(), q[:, j].copy()
            q[:, i], q[:, j] = c * a + s * b, -s * a + c * b
    return q.astype(F)


# Shapes

def ellipsoid(p, c, r):
    q = p - vec(*c)
    r = vec(*r)
    k0, k1 = length(q / r), length(q / (r * r))
    return np.where(k0 < 1e-4, -r.min(), k0 * (k0 - 1) / np.maximum(k1, 1e-6))


def cone(p, a, b, ra, rb):
    """A limb: a line from a to b whose thickness goes from ra to rb."""
    a, b = vec(*a), vec(*b)
    pa, ba = p - a, b - a
    h = np.clip(pa @ ba / (ba @ ba), 0, 1)
    return length(pa - h[:, None] * ba) - mix(ra, rb, h)


def path(p, points, radii):
    d = np.full(len(p), 1e3, F)
    for i in range(len(points) - 1):
        d = np.minimum(d, cone(p, points[i], points[i + 1], radii[i], radii[i + 1]))
    return d


def box(q, half, r=0.0):
    d = np.abs(q) - vec(*half) + r
    return length(np.maximum(d, 0)) + np.minimum(d.max(1), 0) - r


def cylinder(q, radius, half, r=0.0):
    """Upright cylinder around the y axis."""
    d = np.stack([np.hypot(q[:, 0], q[:, 2]) - radius + r, np.abs(q[:, 1]) - half + r], 1)
    return np.minimum(d.max(1), 0) + length(np.maximum(d, 0)) - r


def torus(q, major, minor, squash=1.0):
    return np.hypot(np.hypot(q[:, 0], q[:, 2] / squash) - major, q[:, 1]) - minor


# Combining shapes

def join(k, *ds):
    d = ds[0]
    for e in ds[1:]:
        h = np.maximum(k - np.abs(d - e), 0) / k
        d = np.minimum(d, e) - h * h * k * 0.25
    return d


def cut(k, d, e):
    return -join(k, -d, e)


# Noise

def _hash(i, period, seed):
    if period is not None:
        i = np.mod(i, period)
    i = i.astype(np.int64)
    h = (i[..., 0] * 374761393 + i[..., 1] * 668265263 + i[..., 2] * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 16)) * 2246822519) & 0xFFFFFFFF
    return ((h ^ (h >> 13)) & 0xFFFFFF).astype(F) / 0xFFFFFF


def noise(p, scale=1.0, seed=0, period=None):
    """Smooth noise from -1 to 1. scale is features per metre; period (in cells per axis) makes it tile."""
    q = p * F(scale) if np.isscalar(scale) else p * vec(*scale)
    period = np.array(period) if period is not None else None
    i = np.floor(q)
    f = q - i
    u = f * f * f * (f * (f * 6 - 15) + 10)
    out = 0
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1])
        w = np.prod(np.where(o, u, 1 - u), 1)
        out = out + w * _hash(i + o, period, seed)
    return (out * 2 - 1).astype(F)


def cells(p, scale=1.0, seed=0, period=None):
    """Broken-stone pattern: distance to the nearest and second nearest scattered point, and the nearest one's id."""
    q = p * F(scale) if np.isscalar(scale) else p * vec(*scale)
    period = np.array(period) if period is not None else None
    i = np.floor(q)
    f = q - i
    best, second, ident = np.full(len(p), 9, F), np.full(len(p), 9, F), np.zeros(len(p), F)
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                c = i + np.array([x, y, z])
                at = np.stack([_hash(c, period, seed + k) for k in (1, 2, 3)], 1) + vec(x, y, z)
                d = length(at - f)
                near = d < best
                second = np.where(near, best, np.minimum(second, d))
                ident = np.where(near, _hash(c, period, seed + 4), ident)
                best = np.where(near, d, best)
    return best, second, ident


# Paint: base color, then light from above, dark creases and worn edges, like a painted miniature

def paint(color, wear=.35, dirt=.5, grain=60, blotch=.12, top=.12, extra=None):
    color = vec(*[int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)])

    def f(p, n, ao, edge):
        c = np.tile(color, (len(p), 1))
        if extra:
            c = extra(p, n, c)
        v = 1 + blotch * noise(p, 14, 3) + .06 * noise(p, grain, 4) + top * n[:, 1]
        v = v * (1 - dirt * (1 - ao)) * (1 + wear * np.maximum(edge, 0) + .55 * np.minimum(edge, 0))
        shade = np.clip(v, 0, 2)[:, None]
        # Shadows lean purple-brown rather than plain grey.
        return c * shade + (1 - np.minimum(shade, 1)) * c * vec(.18, .02, .12)
    return f


def hexcol(h):
    return vec(*[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def tint(c, h, m):
    return mix(c, hexcol(h), np.clip(m, 0, 1)[:, None])


# Models

class Part:
    def __init__(self, shape, paint, bones=None, rough=0.9, metal=0.0, glow=False):
        self.shape, self.paint, self.bones, self.rough, self.metal, self.glow = shape, paint, bones, rough, metal, glow

    def find_bounds(self, lo, hi, step=0.03):
        axes = [np.arange(a, b, step, F) for a, b in zip(lo, hi)]
        g = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
        near = g[self.shape(g) < step * 1.5]
        assert len(near), "empty part"
        self.lo, self.hi = near.min(0) - step, near.max(0) + step

    def distance(self, p):
        """Exact near the part; a safe underestimate far from it."""
        far = length(np.maximum(np.maximum(self.lo - p, p - self.hi), 0))
        d = far + F(0.03)
        near = far < 0.02
        if near.any():
            d[near] = self.shape(p[near])
        return d


def field(parts, p):
    best, which = np.full(len(p), 1e3, F), np.zeros(len(p), np.int16)
    for i, part in enumerate(parts):
        d = part.distance(p)
        nearer = d < best
        best[nearer], which[nearer] = d[nearer], i
    return best, which


def normals(parts, p, e=0.0015):
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
    n = sum(v * field(parts, p + v * F(e))[0][:, None] for v in k)
    return n / np.maximum(length(n), 1e-9)[:, None]


def occlusion(parts, p, n, reach=0.16):
    out = 0.0
    for i, h in enumerate((0.15, 0.4, 1.0)):
        h *= reach
        out = out + np.clip((h - field(parts, p + n * F(h))[0]) / h, 0, 1) * (0.45, 0.35, 0.3)[i]
    return np.clip(1 - out, 0, 1)


def edges(parts, p, n, e=0.008):
    """Positive on ridges, negative in creases, roughly -1 to 1."""
    d = field(parts, p - n * F(e))[0]
    t = np.cross(n, np.where(np.abs(n[:, 1:2]) < 0.9, vec(0, 1, 0), vec(1, 0, 0)))
    t /= np.maximum(length(t), 1e-9)[:, None]
    b = np.cross(n, t)
    s = sum(field(parts, (p + v * F(e)).astype(F))[0] for v in (t, -t, b, -b)) / 4
    return np.clip((s + np.maximum(d + e, 0) * 0.3) / e * 1.6, -1, 1)
