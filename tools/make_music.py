"""Composes and renders the game's music into assets/music.

Run: python3 tools/make_music.py [track ...]
Needs numpy, scipy, ffmpeg, and fluidsynth with the MIT-licensed FluidR3 soundfont
(on Ubuntu: apt install fluidsynth fluid-soundfont-gm).

Every track is built on one tune, THEME. It is sad on the title screen, a music box in the dream, slow and
low in the dungeon, brass in the boss fight, and turned to a major key in the town. Tracks loop without a
gap, because whatever still rings at the end is folded back onto the start. "crawl" and "fight" share a
tempo, length and chords, so the game can fade the second in over the first.
"""
import os, struct, subprocess, sys, tempfile, warnings
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from scipy import signal
from scipy.io import wavfile

warnings.filterwarnings("ignore", category=wavfile.WavFileWarning)

R = 44100
FONT = os.environ.get("SOUNDFONT", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "music")
TAIL = 7.0  # Seconds of ringing kept past the last beat.

# General MIDI instruments.
CELESTA, MUSIC_BOX, BELLS, GUITAR = 8, 10, 14, 24
CELLO, BASSES, TREMOLO, PIZZICATO, HARP, TIMPANI = 42, 43, 44, 45, 46, 47
STRINGS, SLOW_STRINGS, CHOIR, VOICES = 48, 49, 52, 53
TROMBONE, TUBA, HORNS, BRASS = 57, 58, 60, 61
OBOE, ENGLISH_HORN, BASSOON, FLUTE, RECORDER = 68, 69, 70, 73, 74
GLASS, FIDDLE, TAIKO, TOMS, PIANO = 92, 110, 116, 117, 0
DRUMS = -1

STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def pitch(name):
    sharp = name.count("#") - name.count("b")
    return 12 * (int(name[-1]) + 1) + STEPS[name[0]] + sharp


def tune(text, start=0.0, vel=80, up=0):
    """'D4:1 A4:2 -:1' becomes [(beat, length, pitch, velocity)]. '-' is a rest."""
    out, at = [], start
    for word in text.replace("|", " ").split():
        name, length = word.split(":")
        length = float(length)
        if name != "-":
            out.append((at, length, pitch(name) + up, vel))
        at += length
    return out


def chord(names, start, length, vel=60):
    return [(start, length, pitch(n), vel) for n in names.split()]


def arpeggio(names, start, beats, step, vel=55, order=(0, 1, 2, 3, 2, 1)):
    notes = [pitch(n) for n in names.split()]
    return [(start + i * step, step * 2.5, notes[order[i % len(order)] % len(notes)], vel + (10 if i == 0 else 0))
            for i in range(int(round(beats / step)))]


def hits(pattern, start, step, note, vel=100):
    """A drum line: 'X' is loud, 'x' softer, 'o' softest and '.' silent."""
    loud = {"X": 1.0, "x": 0.72, "o": 0.45}
    return [(start + i * step, step, note, int(vel * loud[c])) for i, c in enumerate(pattern.replace(" ", "")) if c in loud]


THEME = ("D4:1 A4:2 G4:.5 F4:.5 | F4:2 D4:1 F4:1 | G4:1 Bb4:2 A4:.5 G4:.5 | A4:3 C#4:1 |"
         "D4:1 D5:2 C5:.5 Bb4:.5 | Bb4:2 F4:1 G4:1 | G4:1 F4:1 E4:1 C#4:1 | D4:4")
HOPE = ("A4:1 C5:2 Bb4:.5 A4:.5 | G4:2 E4:1 G4:1 | F4:1 A4:2 G4:.5 F4:.5 | D4:3 F4:1 |"
        "G4:1 Bb4:2 A4:.5 G4:.5 | A4:1 C5:1 F5:2 | D5:2 Bb4:1 G4:1 | A4:3 -:1")
# Bass note, then a close chord, for each bar of the two tunes above.
THEME_CHORDS = [("D2", "A3 D4 F4"), ("Bb1", "Bb3 D4 F4"), ("G2", "Bb3 D4 G4"), ("A1", "A3 C#4 E4"),
                ("D2", "A3 D4 F4"), ("Bb1", "Bb3 D4 F4"), ("A1", "A3 C#4 G4"), ("D2", "A3 D4 F4")]
HOPE_CHORDS = [("F2", "A3 C4 F4"), ("C2", "G3 C4 E4"), ("D2", "A3 D4 F4"), ("Bb1", "Bb3 D4 F4"),
               ("G2", "Bb3 D4 G4"), ("A1", "A3 C4 F4"), ("Bb1", "Bb3 D4 G4"), ("A1", "A3 C#4 E4")]


# --- Rendering ---------------------------------------------------------------

class Part:
    """One instrument. `level` is how loud it sits in the mix, in dB, whatever the soundfont's own volume."""

    def __init__(self, program, notes, level, pan=0.0, room=0.3, swell=0.0, low=None, high=None, loose=0.012):
        self.program, self.notes, self.level, self.pan, self.room = program, notes, level, pan, room
        self.swell, self.low, self.high, self.loose = swell, low, high, loose


def _varlen(n):
    out = [n & 127]
    while n > 127:
        n >>= 7
        out.append(n & 127 | 128)
    return bytes(reversed(out))


def midi(part, bpm, rng):
    """A one-track MIDI file. Notes are nudged in time and loudness so they don't sound typed in."""
    ppq, channel = 960, 9 if part.program == DRUMS else 0
    to_ticks = lambda beat: max(0, int(round(beat * ppq)))
    events = [(0, 0, bytes([0xC0 | channel, 48 if part.program == DRUMS else part.program]))]
    for at, length, note, vel in part.notes:
        late = abs(rng.normal(0, part.loose)) * bpm / 60 if part.loose else 0
        a, b = to_ticks(at + late), to_ticks(at + late + length * 0.98)
        v = int(np.clip(vel + rng.normal(0, 4), 1, 127))
        events += [(a, 2, bytes([0x90 | channel, note, v])), (b, 1, bytes([0x80 | channel, note, 0]))]
    if part.swell:
        # Long notes grow and fade like a bow or a breath, instead of holding one volume.
        for at, length in sorted({(n[0], n[1]) for n in part.notes if n[1] >= 1}):
            for i in range(17):
                level = 127 * (1 - part.swell * (1 - np.sin(np.pi * (0.12 + 0.8 * i / 16))))
                events.append((to_ticks(at + length * i / 17), 0, bytes([0xB0 | channel, 11, int(level)])))
    events.sort(key=lambda e: (e[0], e[1]))
    body, now = b"\x00\xff\x51\x03" + struct.pack(">I", int(60e6 / bpm))[1:], 0
    for at, _, data in events:
        body += _varlen(at - now) + data
        now = at
    body += b"\x00\xff\x2f\x00"
    return b"MThd" + struct.pack(">IHHH", 6, 0, 1, ppq) + b"MTrk" + struct.pack(">I", len(body)) + body


def play(part, bpm, samples, seed):
    with tempfile.TemporaryDirectory() as tmp:
        mid, wav = os.path.join(tmp, "a.mid"), os.path.join(tmp, "a.wav")
        with open(mid, "wb") as f:
            f.write(midi(part, bpm, np.random.default_rng(seed)))
        subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.5", "-R", "0", "-C", "0", "-r", str(R), "-O", "float",
                        "-T", "wav", "-F", wav, FONT, mid], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        sound = wavfile.read(wav)[1].astype(np.float64)
    out = np.zeros((samples, 2))
    n = min(samples, len(sound))
    out[:n] = sound[:n]
    return out


def loudness(x):
    """RMS of the parts that are actually sounding, in dB."""
    block = R // 10
    power = np.mean(x[:len(x) // block * block].reshape(-1, block * x.shape[1]) ** 2, axis=1)
    return 10 * np.log10(np.mean(power[power > power.max() * 0.01]) + 1e-12)


def fold(x, length):
    """Adds whatever rings past the loop's end back onto its start."""
    out = x[:length].copy()
    rest = x[length:]
    out[:len(rest)] += rest
    return out


def hall(seconds, dark, seed=5):
    """The echo of a stone room: noise that dies away, the high notes first."""
    rng = np.random.default_rng(seed)
    n = int(R * seconds)
    t = np.arange(n) / R
    out = np.zeros((n, 2))
    for band, fade in [((60, 400), 1.0), ((400, 1800), 0.8), ((1800, 6000), 0.45 * dark)]:
        sos = signal.butter(2, band, "band", fs=R, output="sos")
        out += signal.sosfilt(sos, rng.normal(size=(n, 2)), axis=0) * np.exp(-6.9 * t / (seconds * fade))[:, None]
    out[:int(R * 0.018)] = 0  # The walls are a few steps away.
    return out / np.sqrt(np.sum(out ** 2, axis=0))


def render(name, bpm, beats, parts, extra=(), room=2.8, dark=1.0, loops=True, level=-19.0):
    length = int(round(beats * 60 / bpm * R))
    total = length + int(TAIL * R)
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        sounds = list(pool.map(lambda p: play(p[1], bpm, total, p[0]), enumerate(parts)))
    dry, wet = np.zeros((total, 2)), np.zeros((total, 2))
    for p, x in list(zip(parts, sounds)) + list(extra):
        x = np.pad(x[:total], ((0, max(0, total - len(x))), (0, 0)))
        if p.low:
            x = signal.sosfilt(signal.butter(2, p.low, "low", fs=R, output="sos"), x, axis=0)
        if p.high:
            x = signal.sosfilt(signal.butter(2, p.high, "high", fs=R, output="sos"), x, axis=0)
        x = x * 10 ** ((p.level - loudness(x)) / 20)
        x = x * [np.cos((p.pan + 1) * np.pi / 4) * 2 ** 0.5, np.sin((p.pan + 1) * np.pi / 4) * 2 ** 0.5]
        dry += x
        wet += x * p.room
    echo = hall(room, dark)
    mixed = np.pad(dry, ((0, len(echo)), (0, 0)))
    mixed[:total + len(echo) - 1] += signal.fftconvolve(wet, echo, axes=0)
    if loops:
        mixed = fold(mixed, length)
    else:
        mixed = mixed[:total]
        mixed[-R:] *= np.linspace(1, 0, R)[:, None]
    if loops:  # Filter from the loop's own end, so the first instant is already settled.
        lead = mixed[-R * 2:]
        mixed = signal.sosfilt(signal.butter(2, 28, "high", fs=R, output="sos"), np.concatenate([lead, mixed]), axis=0)[len(lead):]
    mixed *= 10 ** ((level - loudness(mixed)) / 20)
    mixed = np.tanh(mixed / 0.9) * 0.9  # Rounds off the few peaks that would clip.
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(R), "-ac", "2", "-i", "-",
                    "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4", path],
                   input=mixed.astype("<f4").tobytes(), check=True)
    print("%-10s %5.1f s  peak %.2f  %d KB" % (name, len(mixed) / R, np.abs(mixed).max(), os.path.getsize(path) // 1024))


def drone(seconds, notes, seed, wobble=0.07):
    """A low hum that never quite settles: detuned waves that drift in and out."""
    rng = np.random.default_rng(seed)
    t = np.arange(int(R * seconds)) / R
    out = np.zeros((len(t), 2))
    for note in notes:
        for side in (0, 1):
            for _ in range(3):
                f = 440 * 2 ** ((pitch(note) - 69 + rng.normal(0, 0.09)) / 12)
                # Whole numbers of cycles, so the hum joins up with itself when the track loops.
                f = round(f * seconds) / seconds
                drift = max(1, round(wobble * rng.uniform(0.5, 1.5) * seconds)) / seconds
                wave = sum(np.sin(2 * np.pi * f * k * t + rng.uniform(0, 6.28)) / k ** 1.6 for k in range(1, 7))
                out[:, side] += wave * (0.6 + 0.4 * np.sin(2 * np.pi * drift * t + rng.uniform(0, 6.28)))
    return out


# --- The tracks --------------------------------------------------------------

def bars(chords, start, build, beats=4):
    out = []
    for i, c in enumerate(chords):
        out += build(c, start + i * beats)
    return out


def held(c, at): return chord(c[1], at, 4)
def bass(c, at): return chord(c[0], at, 4, 70)


def title():
    """The man who lost everything: a lone cello, then the strings, then a little hope."""
    A, B, C, D = 0, 32, 64, 96
    harp = lambda c, at: arpeggio(c[0].replace("1", "2") + " " + c[1], at, 4, 0.5, 52, (0, 1, 2, 3, 2, 3, 2, 1))
    every = THEME_CHORDS + THEME_CHORDS + HOPE_CHORDS + THEME_CHORDS
    render("title", 72, 128, [
        Part(CELLO, tune(THEME, A, 82, -12), -21, -0.15, 0.4, 0.45),
        Part(ENGLISH_HORN, tune(THEME, B, 74), -23, 0.25, 0.45, 0.35),
        Part(STRINGS, tune(HOPE, C, 80), -21, -0.2, 0.4, 0.4),
        Part(STRINGS, tune(HOPE, C, 60, 12), -28, -0.3, 0.5, 0.4),
        Part(FLUTE, tune(THEME, D, 66, 12), -25, 0.2, 0.55, 0.35),
        Part(CELLO, tune("D3:4 | D3:4 | Bb2:4 | A2:4 | D3:4 | Bb2:4 | A2:4 | D3:4", D, 70), -24, -0.2, 0.4, 0.4),
        Part(HARP, bars(every, 0, harp), -27, 0.35, 0.4),
        Part(SLOW_STRINGS, bars(every[8:], B, held), -27, 0.0, 0.4, 0.3),
        Part(SLOW_STRINGS, bars(every[:8], A, held), -33, 0.0, 0.5, 0.3),
        Part(BASSES, bars(every, 0, bass), -26, 0.05, 0.25, 0.3),
        Part(CHOIR, bars(HOPE_CHORDS, C, held), -29, 0.0, 0.7, 0.4),
        Part(HORNS, tune("A3:4 | G3:4 | F3:4 | F3:4 | G3:4 | A3:4 | Bb3:4 | A3:4", C, 64), -29, 0.3, 0.5, 0.4),
    ])


def dream():
    """Asleep and turning into stone. A music box plays the tune over chords that drift out of key."""
    ways = [("D3", "A3 D4 F4 E5"), ("Bb2", "A3 D4 F4 D5"), ("Eb3", "Bb3 D4 G4 F5"), ("A2", "G3 C#4 E4 Bb4"),
            ("D3", "A3 D4 F4 E5"), ("G2", "Bb3 D4 F4 A4"), ("Eb3", "G3 Bb3 D4 A4"), ("A2", "A3 D4 E4 G4")]
    glitter = lambda c, at: arpeggio(c[1], at + 0.5, 3.5, 0.5, 48, (0, 2, 1, 3, 2, 3, 1))
    box = ("D5:1 A5:2 G5:.5 F5:.5 | -:4 | F5:1 D5:1 G5:2 | -:4 | D5:1 D6:2 C6:.5 Bb5:.5 | -:4 | Bb5:1 A5:1 G5:2 | -:2 E5:1 C#5:1")
    render("dream", 62, 96, [
        Part(MUSIC_BOX, tune(box, 0, 74) + tune(box, 64, 70), -24, 0.2, 0.7),
        Part(CELESTA, bars(ways * 3, 0, glitter), -30, -0.35, 0.7),
        Part(VOICES, tune("A4:4 F4:4 G4:4 E4:4 A4:4 Bb4:4 G4:4 E4:4", 32, 66), -24, 0.1, 0.8, 0.5),
        Part(CELLO, tune("D3:1 A3:2 G3:.5 F3:.5 | F3:4 | Eb3:1 Bb3:3 | A3:4 | D3:1 D4:2 C4:.5 Bb3:.5 | Bb3:4 | G3:4 | A3:4", 32, 64), -26, -0.2, 0.6, 0.5),
        Part(CHOIR, bars(ways * 3, 0, lambda c, at: chord(" ".join(c[1].split()[:3]), at, 4, 52)), -30, 0.0, 0.8, 0.5),
        Part(GLASS, bars(ways * 3, 0, lambda c, at: chord(c[1], at, 4.4, 48)), -30, 0.0, 0.6, 0.3, low=3500),
        Part(SLOW_STRINGS, bars(ways * 3, 0, lambda c, at: chord(c[0], at, 4.2, 60)), -27, 0.0, 0.5, 0.3),
        Part(BELLS, [(at, 6, pitch("D4"), 50) for at in (0, 32, 64)] + [(at, 6, pitch("A3"), 42) for at in (28, 60, 92)], -33, -0.4, 0.9),
    ], room=4.2, dark=1.2)


# Four bars on each, shared by the crawl and the fight laid over it.
CRAWL_ROOTS = ["D", "D", "Eb", "D", "Bb", "Eb", "A", "D"]


def crawl():
    """Alone in the dark. Mostly held breath: hums, scraping strings, and pieces of the tune too low to sing."""
    seconds = 128 * 60 / 80
    root = lambda octave: [(i * 16, 15, pitch(r + str(octave)), 62) for i, r in enumerate(CRAWL_ROOTS)]
    # Two notes a half step apart, high up. They rub against each other.
    scrape = []
    for at, low in [(8, "A5"), (24, "D6"), (40, "Bb5"), (56, "A5"), (72, "F5"), (88, "Bb5"), (104, "E5"), (118, "C#6")]:
        scrape += [(at, 7, pitch(low), 46), (at + 1, 6, pitch(low) + 1, 42)]
    fragment = ("D2:2 A2:4 G2:1 F2:1 | -:8 | D2:2 A2:4 Ab2:2 | -:8 | Eb2:2 Bb2:4 A2:1 G2:1 | -:8 | D2:2 D3:4 C3:1 Bb2:1 | A2:8 |"
                "Bb1:2 F2:4 Eb2:1 D2:1 | -:8 | Eb2:2 Bb2:4 A2:2 | -:8 | A1:2 E2:4 Eb2:2 | C#2:8 | D2:8 | -:8")
    piano = [(at, 6, pitch(n), v) for at, n, v in [(4, "D1", 74), (5.5, "Eb5", 40), (20, "A1", 60), (21.5, "Bb5", 38), (36, "Eb1", 74),
             (37.5, "A5", 40), (52, "D1", 70), (53, "C#6", 36), (54, "D6", 32), (68, "Bb0", 74), (69.5, "E5", 40), (84, "Eb1", 70),
             (85.5, "A5", 38), (100, "A0", 76), (101.5, "Bb5", 40), (116, "D1", 70), (117, "Eb6", 34)]]
    sighs = [(at, 5, pitch(n), 54) for at, n in [(12, "F4"), (12, "E4"), (44, "G4"), (44, "Gb4"), (76, "F4"), (76, "E4"), (108, "E4"), (108, "Eb4")]]
    rumble = []
    for at in (30, 62, 94, 125):
        rumble += [(at + i * 0.125, 0.2, pitch("D2"), 25 + i * 4) for i in range(16 if at < 125 else 20)]
    hum = Part(None, None, -25, 0, 0.2, low=420)
    render("crawl", 80, 128, [
        Part(BASSES, root(1) + root(2), -24, 0.0, 0.4, 0.4),
        Part(TREMOLO, scrape, -31, 0.45, 0.9, 0.7),
        Part(BASSOON, tune(fragment, 0, 66, 12), -28, -0.4, 0.8, 0.5),
        Part(CELLO, tune(fragment, 0, 66), -25, -0.3, 0.6, 0.5),
        Part(PIANO, piano, -26, 0.2, 0.9, low=2600),
        Part(VOICES, sighs, -28, -0.1, 1.0, 0.8),
        Part(TIMPANI, rumble, -29, 0.2, 0.7),
        Part(BELLS, [(at, 8, pitch(n), 56) for at, n in [(0, "D4"), (48, "Ab3"), (64, "D4"), (112, "Eb4")]], -31, 0.5, 1.0, low=3000),
    ], [(hum, drone(seconds, ["D1", "D2", "A2"], 3))], room=4.8, dark=0.9, level=-21)


def fight():
    """Laid over the crawl when something wakes. Same bars, so it can come and go at any moment."""
    low, stabs, drums, tick, horns = [], [], [], [], []
    shape = [0, 0, 1, 0, 3, 0, 1, -1]
    for i, r in enumerate(CRAWL_ROOTS):
        at, base = i * 16, pitch(r + "2")
        base -= 12 if base > pitch("G2") else 0
        for beat in range(32):
            step = shape[beat % 8]
            low += [(at + beat * 0.5, 0.4, base + step, 96 if beat % 4 == 0 else 78), (at + beat * 0.5, 0.4, base + 12 + step, 88 if beat % 4 == 0 else 70)]
        stabs += [(at + b, 0.6, base + 12 + n, 96) for b in (3.5, 7.5, 11.5, 14.5, 15.5) for n in (0, 6 if b in (7.5, 15.5) else 7, 12)]
        drums += hits("X..x..x. X..x.xx. X..x..x. X.x.xxXX", at, 0.5, 48, 112)
        tick += hits("..x...x...x.x.x.", at, 0.5, 60, 80) + hits("..x...x.x.xxxxxx", at + 8, 0.5, 60, 80)
        horns += [(at, 6, base + 12, 78), (at + 6, 2, base + 13, 84), (at + 8, 6, base + 12, 78), (at + 14, 2, base + 11, 88)]
    render("fight", 80, 128, [
        Part(STRINGS, low, -21, -0.25, 0.3, high=70),
        Part(PIZZICATO, low, -27, 0.3, 0.3),
        Part(BRASS, stabs, -25, 0.25, 0.4),
        Part(TAIKO, drums, -20, 0.0, 0.3),
        Part(TOMS, tick, -29, 0.4, 0.4),
        Part(TROMBONE, horns, -26, -0.3, 0.5, 0.5),
        Part(TREMOLO, [(i * 16 + 8, 8, pitch(r + "5") + s, 70) for i, r in enumerate(CRAWL_ROOTS) for s in (0, 1)], -29, 0.4, 0.5, 0.6),
    ], room=2.2, dark=0.9, level=-20)


def boss():
    """The tune as a threat: brass over a gallop, then a choir, then everything at once."""
    roots = ["D", "Bb", "G", "A", "D", "Bb", "A", "D"]
    minor = {"D": "D4 F4 A4", "Bb": "D4 F4 Bb4", "G": "D4 G4 Bb4", "A": "C#4 E4 A4", "Eb": "Eb4 G4 Bb4"}
    slow = THEME  # Read in half time below: every beat lasts two.
    def broad(start, up=0, vel=96): return [(start + a * 2, l * 2, n, v) for a, l, n, v in tune(slow, 0, vel, up)]
    gallop, drums, snare, crash, choir, stabs = [], [], [], [], [], []
    rows = [["D"] * 8] + [[r for r in roots for _ in (0, 1)]] * 2 + [["Eb", "Eb", "D", "D", "Eb", "Eb", "A", "A"]] + [[r for r in roots for _ in (0, 1)]]
    at = 0
    for section, row in enumerate(rows):
        for i, r in enumerate(row):
            base = pitch(r + "2")
            base -= 12 if base > pitch("A2") else 0
            figure = [0, 12, 0, 0, 12, 0, 1, 0] if r in ("D", "A") else [0, 12, 0, 0, 12, 0, 7, 0]
            for k, n in enumerate(figure):
                gallop.append((at + k * 0.5, 0.42, base + n, 98 if k in (0, 4) else 80))
            drums += hits("X..xX.x." if i % 4 != 3 else "X.xxX.XX", at, 0.5, 45, 115)
            if section > 0:
                snare += hits("..X...X." if i % 4 != 3 else "..X..xXX", at, 0.5, 38, 92)
            if section >= 2:
                choir += chord(minor[r], at, 4, 84)
            if section in (0, 3):
                stabs += [(at + b, 0.45, base + 12 + n, 104) for b in ((0, 1.5, 3) if i % 2 else (0,)) for n in (0, 7, 12)]
            at += 4
        crash.append((sum(len(x) for x in rows[:section]) * 4, 4, 49, 100))
    A, B, last = 32, 96, 192
    render("boss", 150, at, [
        Part(STRINGS, gallop, -21, -0.3, 0.25, high=60),
        Part(BASSES, gallop, -24, 0.1, 0.2),
        Part(TAIKO, drums, -20, 0.0, 0.3),
        Part(DRUMS, snare + crash, -28, 0.15, 0.4),
        Part(HORNS, broad(A, 0, 100) + broad(last, 0, 104), -21, 0.25, 0.4, 0.25),
        Part(TROMBONE, broad(A, -12) + broad(B, -12, 88) + broad(last, -12, 104), -23, -0.25, 0.4, 0.25),
        Part(STRINGS, broad(B, 12, 92) + broad(last, 12, 98), -23, -0.2, 0.4, 0.25),
        Part(CHOIR, choir, -24, 0.0, 0.6, 0.25),
        Part(BRASS, stabs, -23, 0.2, 0.35),
        Part(TUBA, [(n[0], 3.8, n[2], 84) for n in gallop[::8]], -26, 0.0, 0.3, 0.2),
        Part(BELLS, [(s, 6, pitch("D4"), 90) for s in (0, A, B, 160, last)], -29, 0.4, 0.7),
    ], room=2.4, level=-17.5)


TOWN_A = "D4:1 A4:1.5 G4:.5 | F#4:1 E4:.5 F#4:.5 D4:1 | G4:1 B4:1.5 A4:.5 | A4:2 E4:1 | D5:1 C#5:.5 B4:.5 A4:1 | B4:1 D5:1 B4:1 | G4:1 F#4:.5 E4:.5 C#4:1 | D4:3"
TOWN_B = "B4:1.5 C#5:.5 D5:1 | A4:2 F#4:1 | G4:1.5 A4:.5 B4:1 | F#4:2 D4:1 | B4:1 D5:1 G5:1 | F#5:1.5 E5:.5 D5:1 | E5:1 C#5:1 A4:1 | B4:.5 A4:.5 G4:1 E4:1"
TOWN_A_CHORDS = [("D2", "D3 A3 D4 F#4"), ("D2", "D3 A3 D4 F#4"), ("G2", "G3 B3 D4 G4"), ("A2", "E3 A3 C#4 E4"),
                 ("B2", "F#3 B3 D4 F#4"), ("G2", "G3 B3 D4 G4"), ("A2", "E3 A3 C#4 G4"), ("D2", "D3 A3 D4 F#4")]
TOWN_B_CHORDS = [("G2", "G3 B3 D4 G4"), ("D2", "D3 A3 D4 F#4"), ("E2", "E3 B3 E4 G4"), ("B2", "F#3 B3 D4 F#4"),
                 ("G2", "G3 B3 D4 G4"), ("F#2", "D3 A3 D4 F#4"), ("A2", "E3 A3 C#4 E4"), ("A2", "E3 A3 C#4 G4")]


def town():
    """Daylight, and something of his own. The same tune in a major key, as a slow country dance."""
    rows = [TOWN_A_CHORDS, TOWN_A_CHORDS, TOWN_B_CHORDS, TOWN_A_CHORDS, TOWN_B_CHORDS, TOWN_A_CHORDS]
    every = sum(rows, [])
    pick = lambda c, at: arpeggio(c[1], at, 3, 0.5, 58, (0, 2, 1, 3, 1, 2))
    low = lambda c, at: chord(c[0], at, 1.6, 78) + chord(c[1].split()[0], at + 2, 0.8, 56)
    S = 24
    answer = "F#4:3 | A4:3 | B4:3 | C#5:2 A4:1 | F#4:3 | G4:3 | E4:3 | F#4:3"
    render("town", 102, len(every) * 3, [
        Part(GUITAR, bars(every, 0, pick, 3), -23, -0.3, 0.25),
        Part(HARP, bars(every[S // 3 * 2:], S * 2, lambda c, at: chord(c[1], at, 2.8, 50), 3), -30, 0.4, 0.4),
        Part(RECORDER, tune(TOWN_A, S, 78, 12) + tune(TOWN_A, S * 5, 78, 12), -23, 0.2, 0.35, 0.25),
        Part(FIDDLE, tune(TOWN_B, S * 2, 76) + tune(answer, S * 3, 60) + tune(TOWN_B, S * 4, 78), -24, -0.2, 0.35, 0.35),
        Part(FLUTE, tune(TOWN_A, S * 3, 72, 12) + tune(TOWN_B, S * 4, 60, 12), -25, 0.3, 0.4, 0.3),
        Part(PIZZICATO, bars(every, 0, low, 3), -23, 0.05, 0.2),
        Part(SLOW_STRINGS, bars(every[16:], S * 2, lambda c, at: chord(" ".join(c[1].split()[1:]), at, 3, 54), 3), -30, 0.0, 0.4, 0.25),
        Part(TAIKO, [n for b in range(16, 48) for n in hits("x..o.o", b * 3, 0.5, 60, 60)], -33, 0.1, 0.3),
        Part(DRUMS, [n for b in range(16, 48) for n in hits("..o.oo", b * 3, 0.5, 54, 60)], -37, -0.4, 0.3),
    ], room=1.8, dark=1.2)


# --- Short pieces, played once -------------------------------------------------

def stings():
    render("level_up", 120, 5, [
        Part(HARP, [(i * 0.125, 2, pitch(n), 80) for i, n in enumerate("D4 F#4 A4 D5 F#5 A5 D6".split())], -22, 0.2, 0.5),
        Part(HORNS, tune("D4:.5 A4:.5 D5:3", 0.5, 100), -19, -0.2, 0.4),
        Part(STRINGS, chord("D3 A3 F#4 A4", 1.5, 3, 92), -21, 0, 0.4),
        Part(TIMPANI, hits("X..X", 0.5, 0.33, pitch("D3"), 100), -23, 0, 0.4)], loops=False, room=2.0, level=-17)
    render("built", 120, 4, [
        Part(GUITAR, [(i * 0.12, 2, pitch(n), 84) for i, n in enumerate("D3 A3 D4 F#4 A4".split())], -20, -0.2, 0.3),
        Part(RECORDER, tune("F#5:.5 A5:.5 D6:2", 0.5, 84), -22, 0.2, 0.4)], loops=False, room=1.5, level=-18)
    render("fallen", 66, 8, [
        Part(CELLO, tune("A3:1 F3:1 Eb3:1 D3:4", 0, 92), -20, -0.1, 0.5, 0.3),
        Part(CHOIR, chord("D3 A3 Eb4", 3, 4, 80), -23, 0, 0.8, 0.4),
        Part(BASSES, chord("D1 D2", 3, 4, 96), -20, 0, 0.4, 0.2),
        Part(BELLS, [(0, 6, pitch("D3"), 100), (3, 6, pitch("D3"), 110)], -22, 0.2, 0.8)], loops=False, room=4.0, level=-18)
    render("asleep", 70, 6, [
        Part(MUSIC_BOX, tune("D5:.5 A5:.75 G5:.25 F5:.5 E5:2", 0, 80), -21, 0.2, 0.7),
        Part(CHOIR, chord("D3 A3 E4", 0.5, 4, 66), -25, 0, 0.8, 0.6),
        Part(SLOW_STRINGS, chord("D2 D3", 0, 5, 70), -26, 0, 0.5, 0.5)], loops=False, room=4.0, level=-20)
    render("boss_wakes", 90, 7, [
        Part(BRASS, chord("D2 Ab2 D3 Eb3", 1, 4, 118), -17, 0, 0.5, 0.2),
        Part(TIMPANI, [(i * 0.0625, 0.1, pitch("D2"), 40 + i * 5) for i in range(16)] + chord("D2", 1, 3, 127), -20, 0, 0.5),
        Part(CHOIR, chord("D4 Eb4 A4", 1, 4, 110), -20, 0, 0.7, 0.2),
        Part(TAIKO, hits("X...X.X.", 1, 0.5, 43, 127), -19, 0, 0.4),
        Part(TREMOLO, chord("D5 Eb5 A5", 0, 5, 100), -23, 0.2, 0.6, 0.4)], loops=False, room=3.5, level=-16)


TRACKS = {f.__name__: f for f in (title, dream, crawl, fight, boss, town, stings)}

if __name__ == "__main__":
    for which in sys.argv[1:] or TRACKS:
        TRACKS[which]()
