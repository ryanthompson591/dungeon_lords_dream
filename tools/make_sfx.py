"""Builds the game's sound effects and background ambience into assets/audio.

Run: python3 tools/make_sfx.py        (needs numpy, scipy and ffmpeg, and the internet the first time)

Each effect is layered from recordings that are all public domain (CC0): Kenney's packs, OpenGameArt and SFX Kit
by Wyzowl. They come from two npm packages, which are downloaded once into the temporary folder. Names below that start
with "kit/" are from SFX Kit. Several versions of a sound are made where it repeats a lot, and the game picks
one at random. If you add a sound or change how many versions it has, change COUNTS in scripts/sfx.gd too.
"""
import glob, io, os, subprocess, tarfile, tempfile, urllib.request, wave
import numpy as np
from scipy import signal

R = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "audio")
CACHE = os.path.join(tempfile.gettempdir(), "dungeon_sfx_sources")  # Outside the project, or Godot would import it all.
PACKAGES = {
    "game": "https://registry.npmjs.org/game-sound-effects/-/game-sound-effects-0.2.5.tgz",
    "kit": "https://registry.npmjs.org/@fastmotion/sfx/-/sfx-0.7.0.tgz",
}
FOLDERS = {"rpg": "rpg-audio", "hit": "impact-sounds", "oga": "opengameart", "ui": "interface-sounds"}


def fetch():
    for name, url in PACKAGES.items():
        folder = os.path.join(CACHE, name)
        if not os.path.isdir(folder):
            data = urllib.request.urlopen(url).read()
            with tarfile.open(fileobj=io.BytesIO(data)) as tar:
                tar.extractall(folder, filter="data")


def decode(name, channels=1):
    group, file = name.split("/")
    if group == "kit":
        path = glob.glob(os.path.join(CACHE, "kit", "package", "sounds", "*", file + ".flac"))[0]
    else:
        path = os.path.join(CACHE, "game", "package", "public", "sounds", FOLDERS[group], file + ".mp3")
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", str(channels), "-ar", str(R), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, "<f4").astype(np.float64).reshape(-1, channels)


def cut(x, low=None, high=None):
    """Keeps what is below `low` Hz and above `high` Hz."""
    if low:
        x = signal.sosfiltfilt(signal.butter(2, low, "low", fs=R, output="sos"), x, axis=0)
    if high:
        x = signal.sosfiltfilt(signal.butter(2, high, "high", fs=R, output="sos"), x, axis=0)
    return x


def layer(name, gain=1.0, at=0.0, rate=1.0, low=None, high=None, start=0.0, length=None, fade=0.03, backwards=False):
    """One recording, set to a peak of `gain`. A `rate` below 1 plays it slower and deeper."""
    x = decode(name)[:, 0]
    x = x[int(start * R):][:int(length * R) if length else None]
    if rate != 1:
        x = np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)
    if backwards:
        x = x[::-1]
    x = cut(x, low, high).copy()
    n = min(int(fade * R), len(x))
    x[-n:] *= np.linspace(1, 0, n)
    return at, x / np.max(np.abs(x)) * gain


def thump(f0, f1, seconds, gain=1.0, at=0.0, fade=9):
    """A falling low note, for weight under a blow."""
    t = np.arange(int(R * seconds)) / R
    return at, np.sin(2 * np.pi * np.cumsum(np.geomspace(f0, f1, len(t))) / R) * np.exp(-fade * t) * gain


def chime(note, seconds, gain=1.0, at=0.0, bright=0.4):
    """A small bell. `note` is in half steps above middle D, the home note of the music."""
    t = np.arange(int(R * seconds)) / R
    f = 293.66 * 2 ** (note / 12)
    x = sum(g * np.sin(2 * np.pi * f * k * t) * np.exp(-4.5 * k ** 0.6 * t / seconds) for k, g in ((1, 1), (2, bright), (3.01, bright / 2), (5.4, bright / 4)))
    return at, x * np.minimum(1, t / 0.004) * gain


def mix(*layers):
    out = np.zeros(max(int(at * R) + len(x) for at, x in layers))
    for at, x in layers:
        out[int(at * R):int(at * R) + len(x)] += x
    return out


def save(name, x, level):
    """`level` is the loudness of the loudest tenth of a second, in dB, so sounds sit evenly next to each other.
    Deep rumble isn't counted, because ears and small speakers barely catch it."""
    power = np.convolve(cut(x, high=150) ** 2, np.ones(R // 10) / (R // 10))
    x = x * 10 ** (level / 20) / np.sqrt(power.max())
    x = np.tanh(x / 0.95) * 0.95
    n = min(64, len(x))
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def versions(name, level, *mixes):
    for i, x in enumerate(mixes, 1):
        save("%s_%d" % (name, i), x, level)


def effects():
    # --- The hero ---
    whips = ["fast-hard", "fast-medium", "medium-hard", "fast-soft"]
    versions("swing", -26, *[mix(layer("kit/whoosh-" + w, 1.0, rate=0.9 + i * 0.05), layer("rpg/knifeSlice" + ("2" if i % 2 else ""), 0.25, start=0.1, length=0.25, high=1500)) for i, w in enumerate(whips)])
    versions("swing_heavy", -24, *[mix(layer("kit/whoosh-medium-hard", 1.0, rate=r), layer("kit/whoosh-slow-medium", 0.5, rate=1.5, low=900)) for r in (0.7, 0.78, 0.64)])
    # Steel into bone: a crack, a dull thud and a little splinter.
    versions("hit", -20, *[mix(layer("hit/impactPunch_heavy_00%d" % i, 0.9), layer("rpg/chop", 0.7, rate=0.9 + i * 0.07), layer("hit/impactWood_light_00%d" % i, 0.5, at=0.012, rate=1.25),
        layer("hit/impactPlate_light_00%d" % i, 0.22, high=900), thump(150, 50, 0.18, 0.7)) for i in range(5)])
    versions("hurt", -20, *[mix(layer("hit/impactPunch_heavy_00%d" % i, 1.0, rate=0.85), layer("oga/squish-%d" % (i + 1), 0.3, low=3000), layer("rpg/dropLeather", 0.5, rate=1.1), thump(120, 40, 0.3, 0.9)) for i in range(3)])
    versions("block", -20, *[mix(layer("hit/impactMetal_heavy_00%d" % i, 1.0), layer("hit/impactPlate_medium_00%d" % i, 0.7, rate=0.9), layer("hit/impactWood_medium_00%d" % i, 0.6)) for i in range(3)])
    versions("dodge", -28, *[mix(layer("rpg/cloth%d" % c, 1.0, rate=1.1), layer("kit/whoosh-medium-soft", 0.6, rate=1.2)) for c in (1, 3, 4)])
    versions("step", -31, *[mix(layer("hit/footstep_concrete_00%d" % i, 1.0), layer("rpg/footstep0%d" % i, 0.5, low=2500)) for i in range(5)])
    versions("step_grass", -32, *[layer("hit/footstep_grass_00%d" % i, 1.0, high=120, length=0.3)[1] for i in range(5)])
    versions("potion", -25, mix(layer("oga/unlock-4", 0.4, rate=1.4), layer("oga/drink-4", 1.0, at=0.2), layer("oga/drink-5", 0.9, at=0.6), layer("kit/shimmer-short-soft", 0.25, at=0.9)))
    versions("equip", -26, mix(layer("rpg/beltHandle2", 0.6), layer("rpg/metalLatch", 0.6, at=0.15), layer("rpg/handleSmallLeather", 0.8)),
        mix(layer("rpg/clothBelt2", 0.8), layer("rpg/drawKnife1", 0.4, at=0.2)))
    versions("heartbeat", -19, layer("oga/heartbeat-2", 1.0, low=240)[1])

    # --- His skills and spells ---
    # The ordinary block is a dull clank. This one rings.
    versions("parry", -19, *[mix(layer("hit/impactMetal_light_00%d" % i, 0.9, rate=1.15), layer("hit/impactBell_heavy_00%d" % i, 0.5, rate=2.2), layer("rpg/drawKnife1", 0.3, high=2500, rate=1.3), chime(24 + i * 2, 0.8, 0.45), chime(31 + i * 2, 0.7, 0.25)) for i in (0, 1)])
    versions("spell_bolt", -23, *[mix(layer("oga/magic-%d" % m, 0.5, rate=1.2, length=0.5, fade=0.2), layer("kit/whoosh-fast-soft", 0.5, rate=0.8), chime(12, 0.6, 0.4), chime(16 + i * 3, 0.6, 0.35, at=0.05), thump(260, 130, 0.2, 0.4)) for i, m in enumerate((3, 1))])
    versions("spell_frost", -21, *[mix(layer("oga/ice-%d" % i, 0.9), layer("hit/impactGlass_heavy_00%d" % i, 0.7), layer("hit/impactGlass_light_00%d" % i, 0.4, at=0.08, rate=1.3), layer("kit/whoosh-medium-hard", 0.6, high=600, rate=0.9), thump(140, 45, 0.35, 0.7)) for i in (1, 2)])
    versions("spell_mend", -25, mix(layer("kit/shimmer-medium-soft", 0.5), *[chime(n, 1.0 - 0.1 * i, 0.4, at=0.1 * i, bright=0.15) for i, n in enumerate((12, 16, 19, 24))]))
    # It falls for 0.6 seconds, and the game times the blow to that.
    versions("spell_star", -18, mix(layer("kit/faller-1s-strong", 0.6, length=0.6, fade=0.02), layer("kit/reverse-whoosh-short-strong", 0.6, at=0.17, rate=0.83, length=0.43, fade=0.01), layer("oga/ground_slam-4", 0.9, at=0.6, rate=0.8), layer("hit/impactMining_002", 0.8, at=0.6, rate=0.7), layer("kit/boom-hit-medium", 0.6, at=0.6), thump(100, 30, 0.6, 1.0, at=0.6, fade=5), chime(24, 0.8, 0.2, at=0.62)))
    versions("whirl", -23, *[mix(layer("kit/whoosh-medium-hard", 1.0, rate=r), layer("kit/whoosh-fast-hard", 0.7, at=0.2, rate=r), layer("rpg/knifeSlice", 0.25, at=0.05, start=0.1, length=0.3, high=1500)) for r in (1.0, 1.1)])
    versions("learn", -23, mix(layer("hit/impactSoft_heavy_001", 0.4), chime(0, 1.0, 0.4), chime(12, 0.5, 0.45), chime(19, 0.5, 0.45, at=0.13), chime(24, 0.85, 0.6, at=0.26), chime(28, 0.85, 0.35, at=0.26)))

    # --- Monsters ---
    rattle = lambda s, n, gain, first=0.0, slower=1.0: [layer("hit/impactWood_light_00%d" % ((i * 3 + s) % 5), gain * (0.5 + 0.5 * ((i * 7 + s) % 5) / 4), at=first + slower * (0.05 * i + 0.013 * ((i * i + s) % 5)), rate=1.05 + 0.12 * ((i * 2 + s) % 5)) for i in range(n)]
    # Something gets up off the floor.
    versions("bones", -23, *[mix(*rattle(s, 13, 0.8), layer("oga/zombie-%d" % z, 0.6, at=0.35, rate=0.72, low=2600), layer("rpg/creak%d" % (s + 1), 0.35, rate=0.7)) for s, z in ((0, 4), (1, 3), (2, 5))])
    # And falls apart.
    versions("shatter", -20, *[mix(*rattle(s, 11, 0.7, 0.05, 1.3), layer("hit/impactPlank_medium_00%d" % s, 0.9), layer("rpg/chop", 0.7, rate=0.7), layer("oga/zombie-%d" % z, 0.35, rate=0.6, low=1800), thump(110, 40, 0.3, 0.8)) for s, z in ((0, 5), (1, 3), (2, 5))])
    # The warning before a blow. It has to cut through a fight, so it is short and bright.
    versions("alert", -23, *[mix(layer("rpg/drawKnife%d" % k, 0.8, high=700, rate=1.1), layer("oga/zombie-%d" % z, 0.9, rate=0.85, length=0.5, fade=0.15)) for k, z in ((1, 3), (2, 5), (1, 4), (2, 3))])
    versions("charge", -24, *[mix(layer("kit/reverse-whoosh-medium-soft", 0.8, rate=r), layer("oga/magic-%d" % m, 0.6, rate=0.75, length=0.8, fade=0.2)) for m, r in ((1, 1.0), (4, 1.1))])
    versions("bolt", -23, *[mix(layer("oga/portal-%d" % p, 0.8, rate=0.8), layer("kit/whoosh-fast-soft", 0.5), thump(200, 70, 0.25, 0.4)) for p in (1, 2)])
    versions("bolt_hit", -24, *[mix(layer("hit/impactGlass_medium_00%d" % i, 0.7, rate=0.8), layer("oga/portal-3", 0.6), thump(160, 50, 0.2, 0.6)) for i in range(2)])
    versions("roar", -18, *[mix(layer("oga/roar-%d" % a, 1.0, rate=r), layer("oga/roar-%d" % b, 0.7, rate=r * 0.7, low=1500), layer("kit/bass-rumble-medium", 0.5)) for a, b, r in ((1, 2, 0.8), (2, 3, 0.85), (3, 1, 0.75))])
    versions("slam", -18, *[mix(layer("oga/ground_slam-%d" % s, 0.9, rate=0.8), layer("hit/impactMining_00%d" % s, 0.8, rate=0.7), layer("kit/boom-hit-medium", 0.7), thump(90, 28, 0.6, 1.0, fade=5)) for s in (1, 2, 4)])

    # --- Treasure ---
    versions("chest", -23, mix(layer("oga/unlock-3", 0.7), layer("rpg/creak2", 0.8, at=0.3, rate=0.8), layer("rpg/doorClose_4", 0.5, at=0.75, rate=0.9), layer("kit/shimmer-medium-soft", 0.3, at=0.5)))
    versions("coin", -25, mix(layer("rpg/handleCoins", 1.0), layer("kit/money-coins-pour", 0.7, at=0.05)), mix(layer("rpg/handleCoins2", 1.0), layer("kit/money-coins-pour", 0.7, at=0.1, rate=1.08)))

    # --- Dreaming the dungeon ---
    versions("dig", -28, *[mix(layer("hit/impactMining_00%d" % i, 0.9, rate=0.9), layer("oga/dig-1", 0.5, rate=0.7 + i * 0.06, low=5000), layer("hit/impactSoft_heavy_00%d" % i, 0.5)) for i in range(5)])
    versions("summon", -23, *[mix(layer("kit/reverse-whoosh-short-strong", 0.6, rate=1.8), layer("kit/boom-hit-soft", 0.8, at=0.2, rate=0.8), layer("oga/zombie-%d" % z, 0.6, at=0.25, rate=0.6, low=1800), *rattle(z, 5, 0.3, 0.25)) for z in (3, 4, 5)])
    versions("put", -24, mix(layer("hit/impactWood_heavy_000", 1.0), layer("rpg/metalLatch", 0.4, at=0.08), layer("rpg/handleCoins2", 0.4, at=0.1)))
    versions("erase", -27, *[mix(layer("kit/whoosh-fast-soft", 0.9, rate=0.7 * r), layer("hit/impactSoft_medium_000", 0.6)) for r in (1.0, 1.12)])
    versions("deny", -28, mix(layer("hit/impactWood_medium_001", 0.9), layer("hit/impactWood_medium_002", 0.8, at=0.1, rate=0.85)))

    # --- Town ---
    versions("place", -26, *[mix(layer("hit/footstep_snow_00%d" % i, 0.8), layer("hit/impactMining_00%d" % i, 0.6, rate=1.3)) for i in range(3)])
    blows = lambda s, times: [layer("oga/hammer-%d" % ((i + s) % 3 + 1), 0.9, at=t, rate=0.95 + 0.05 * (i % 3)) for i, t in enumerate(times)]
    versions("hammer", -22, mix(*blows(0, (0, 0.2, 0.42)), layer("hit/impactPlank_medium_001", 0.8, at=0.62), layer("rpg/creak3", 0.3, at=0.3)))
    versions("sharpen", -23, mix(layer("hit/impactMetal_medium_000", 0.8), layer("hit/impactMetal_medium_001", 0.8, at=0.3), layer("hit/impactMetal_medium_002", 0.9, at=0.6), layer("rpg/drawKnife2", 0.6, at=0.85), layer("hit/impactBell_heavy_000", 0.12, at=0.6)))
    versions("click", -29, layer("hit/impactWood_light_002", 1.0, rate=1.2)[1])

    # --- Things heard in the dark, far off. Dull, because the stone swallows the high notes. ---
    far = lambda *l: cut(mix(*l), low=1900)
    versions("dread", -26,
        far(layer("oga/roar-2", 1.0, rate=0.55)),
        far(layer("oga/chain-1", 1.0, rate=0.6), layer("oga/chain-3", 0.7, at=1.6, rate=0.55)),
        far(layer("rpg/doorOpen_2", 1.0, rate=0.55), layer("rpg/doorClose_4", 0.9, at=2.4, rate=0.6)),
        far(layer("oga/zombie-1", 1.0, rate=0.6)),
        far(layer("oga/laugh-1", 1.0, rate=0.6)),
        far(*[layer("rpg/footstep0%d" % (i % 5), 0.9 - 0.12 * i, at=0.55 * i + 0.05 * (i % 2), rate=0.75) for i in range(6)]),
        far(layer("oga/breath-3", 1.0, rate=0.7)),
        far(layer("hit/impactMining_001", 1.0, rate=0.6), layer("hit/impactMining_003", 0.6, at=0.35, rate=0.7), layer("hit/impactMining_002", 0.4, at=0.6, rate=0.8)))
    versions("drip", -33, *[layer("kit/props-drip", 1.0, rate=r, length=0.9, fade=0.3)[1] for r in (0.8, 1.0, 1.2)])


# --- Ambience ----------------------------------------------------------------

def bed(name, seconds, level, *layers):
    """A long stereo background that loops: its last seconds fade into its first."""
    cross = 3.0
    n, c = int(seconds * R), int(cross * R)
    out = np.zeros((n + c, 2))
    for file, gain, rate, low, high in layers:
        if file == "rumble":
            x = np.cumsum(np.random.default_rng(4).normal(size=(n + c, 2)), axis=0)
        else:
            x = decode(file, 2)
            x = np.stack([np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x[:, i]) for i in (0, 1)], 1)
            # Join the recording to itself until it is long enough.
            f = min(int(1.5 * R), len(x) // 3)
            up = np.sqrt(np.linspace(0, 1, f))[:, None]
            long = x
            while len(long) < n + c + R:
                long = np.concatenate([long[:-f], long[-f:] * up[::-1] + x[:f] * up, x[f:]])
            x = long[:n + c].copy()
            x[:, 1] = np.roll(x[:, 1], int(R * 2.7))  # Different in each ear, so it surrounds you.
        x = cut(x, low, high)
        out += x / np.sqrt(np.mean(x ** 2)) * gain
    up = np.sqrt(np.linspace(0, 1, c))[:, None]
    out[:c] = out[:c] * up + out[n:] * up[::-1]
    out = out[:n]
    out *= 10 ** (level / 20) / np.sqrt(np.mean(out ** 2))
    out = np.tanh(out / 0.9) * 0.9
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(R), "-ac", "2", "-i", "-", "-map_metadata", "-1",
                    "-c:a", "libvorbis", "-q:a", "2", os.path.join(OUT, name + ".ogg")], input=out.astype("<f4").tobytes(), check=True)


def ambience():
    bed("dungeon_air", 47, -30, ("oga/wind-4", 1.0, 0.6, 900, 60), ("rumble", 0.7, 1, 120, 35))
    bed("town_air", 41, -34, ("oga/forest-2", 1.0, 1.0, None, 150), ("oga/water_flow-2", 0.35, 1.0, 4000, 200))
    bed("campfire", 23, -30, ("oga/campfire-1", 1.0, 1.0, None, 90))


if __name__ == "__main__":
    fetch()
    for old in glob.glob(os.path.join(OUT, "*.wav")):
        os.remove(old)
    effects()
    ambience()
