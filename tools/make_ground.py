"""Paints the town's repeating ground textures into assets/ground (needs numpy and Pillow).
Run: python3 tools/make_ground.py
Each picture's alpha channel is its height, which the ground shader uses to make one kind of ground poke through another."""
import os
import numpy as np
from PIL import Image, ImageDraw

SIZE = 512
BIG = SIZE * 2  # Drawn at double size, then shrunk to smooth the edges.
rng = np.random.default_rng(11)
out = os.path.join(os.path.dirname(__file__), "..", "assets", "ground")
os.makedirs(out, exist_ok=True)


def cloud(size, rough, low=2, high=256):
    """Repeating noise from 0 to 1. A larger rough is smoother."""
    f = np.hypot(np.fft.fftfreq(size)[:, None], np.fft.rfftfreq(size)[None, :]) * size
    amount = np.where((f >= low) & (f <= high), 1.0 / np.maximum(f, 1) ** rough, 0)
    x = np.fft.irfft2(np.fft.rfft2(rng.normal(size=(size, size))) * amount, s=(size, size))
    return np.clip(x / x.std() * 0.2 + 0.5, 0, 1)


def tint(value, *stops):
    """Colours a 0 to 1 picture with evenly spaced colours."""
    at = np.linspace(0, 1, len(stops))
    return np.stack([np.interp(value, at, [s[i] for s in stops]) for i in range(3)], -1)


def save(name, color, height):
    rgba = np.dstack([color, 40 + 215 * height]).clip(0, 255).astype(np.uint8)
    Image.fromarray(rgba).save(os.path.join(out, name + ".png"))


def painted(base, base_height, shapes):
    """Draws polygons over a base, repeating across the edges. Each shape is (points, colour, height)."""
    color = Image.fromarray(np.dstack([base, 40 + 215 * base_height]).clip(0, 255).astype(np.uint8))
    pen = ImageDraw.Draw(color)
    for points, rgb, height in shapes:
        fill = tuple(int(np.clip(c, 0, 255)) for c in rgb) + (int(40 + 215 * np.clip(height, 0, 1)),)
        low, high = points.min(0), points.max(0)
        for dx in (-BIG, 0, BIG):
            for dy in (-BIG, 0, BIG):
                if low[0] + dx < BIG and high[0] + dx > 0 and low[1] + dy < BIG and high[1] + dy > 0:
                    pen.polygon([(x + dx, y + dy) for x, y in points], fill=fill)
    return np.asarray(color.resize((SIZE, SIZE), Image.BOX))


def grass():
    patch = cloud(BIG, 1.6, 2, 24)
    shapes = []
    n = 15000
    for i in range(n):
        up = i / n  # Later blades lie on top and catch more light.
        x, y = rng.uniform(0, BIG, 2)
        turn = rng.normal(-np.pi / 2, 0.75)
        length, width = rng.uniform(22, 52), rng.uniform(2.5, 5)
        along = np.array([np.cos(turn), np.sin(turn)])
        side = np.array([-along[1], along[0]]) * width
        bend = side * rng.uniform(-2.5, 2.5)
        root = np.array([x, y])
        points = np.array([root - side, root + along * length * 0.6 - side * 0.7 + bend * 0.5, root + along * length + bend * 1.6, root + along * length * 0.6 + side * 0.7 + bend * 0.5, root + side])
        dry = patch[int(y), int(x)] + rng.normal(0, 0.12)
        color = tint(np.array(dry), (54, 84, 34), (84, 112, 44), (126, 132, 58))
        shapes.append((points, color * (0.5 + 0.55 * up + rng.normal(0, 0.07)), 0.15 + 0.8 * up))
    base = np.ones((BIG, BIG, 3)) * (38, 48, 24)
    rgba = painted(base, np.zeros((BIG, BIG)), shapes)
    Image.fromarray(rgba).save(os.path.join(out, "grass.png"))


def stones(count, small, large, tones):
    shapes = []
    for i in range(count):
        size = small + (large - small) * rng.random() ** 3
        middle = rng.uniform(0, BIG, 2)
        turns = np.sort(rng.uniform(0, 2 * np.pi, 8))
        ring = np.stack([np.cos(turns), np.sin(turns) * 0.8], -1) * size * rng.uniform(0.8, 1.1, (8, 1))
        color = np.array(tones[rng.integers(len(tones))]) * rng.uniform(0.8, 1.1)
        shapes += [(middle + ring + (2, 4), color * 0.42, 0.35), (middle + ring, color * 0.82, 0.7), (middle + ring * 0.68 - (size * 0.1, size * 0.16), color * 1.08, 0.85)]
    return shapes


def dirt():
    soil = 0.55 * cloud(BIG, 1.3, 2) + 0.45 * cloud(BIG, 0.5, 24)
    base = tint(soil, (74, 54, 36), (122, 93, 62), (156, 126, 88))
    rgba = painted(base, soil * 0.55, stones(260, 4, 22, [(150, 138, 118), (128, 116, 100), (164, 146, 116)]))
    Image.fromarray(rgba).save(os.path.join(out, "dirt.png"))


def rock():
    # Cracked slabs: each spot belongs to its nearest point, and cracks run where two are equally near.
    points = rng.uniform(0, SIZE, (46, 2))
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    x += (cloud(SIZE, 1.4, 2, 14) - 0.5) * 50
    y += (cloud(SIZE, 1.4, 2, 14) - 0.5) * 50
    away = []
    for px, py in points:
        dx, dy = np.abs(x - px) % SIZE, np.abs(y - py) % SIZE
        away.append(np.hypot(np.minimum(dx, SIZE - dx), np.minimum(dy, SIZE - dy)))
    away = np.array(away)
    owner = away.argmin(0)
    near = np.partition(away, 1, axis=0)
    crack = np.clip((near[1] - near[0]) / 9, 0, 1)
    grain = 0.6 * cloud(SIZE, 1.2) + 0.4 * cloud(SIZE, 0.5, 16)
    height = np.clip((0.25 + 0.5 * grain + 0.35 * rng.random(len(points))[owner]) * (0.3 + 0.7 * crack), 0, 1)
    save("rock", tint(height, (48, 44, 42), (112, 106, 98), (164, 158, 146)), height)


def ripples():
    ridged = 1 - np.abs(cloud(256, 1.5, 3, 20) * 2 - 1) * 2.2
    Image.fromarray((np.clip(ridged, 0, 1) ** 3 * 255).astype(np.uint8)).save(os.path.join(out, "ripples.png"))


grass()
dirt()
rock()
ripples()
