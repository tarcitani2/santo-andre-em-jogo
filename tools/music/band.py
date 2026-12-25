"""The band: every instrument is made of sums of sines and noise. No samples, so no third party
rights. Each function returns one mono note; `Tape` places the notes and mixes them."""

import numpy as np

RATE = 48_000
rng = np.random.default_rng(1553)
STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    """`A4`, `F#5`, `Bb3`."""
    return 12 * (int(name[-1]) + 1) + STEPS[name[0]] + name.count("#") - name[1:].count("b")


def hz(pitch):
    return 440.0 * 2.0 ** (((midi(pitch) if isinstance(pitch, str) else pitch) - 69) / 12)


def clock(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def gate(note, attack=0.003, release=0.03):
    """No note starts or ends with a click."""
    a, r = max(1, int(attack * RATE)), max(1, int(release * RATE))
    note[:a] *= np.linspace(0, 1, len(note[:a]))
    note[-r:] *= np.linspace(1, 0, len(note[-r:]))
    return note


def band(sound, low, high):
    """Keeps what is between two frequencies, with soft edges."""
    spectrum = np.fft.rfft(sound)
    f = np.fft.rfftfreq(len(sound), 1 / RATE) + 1e-9
    return np.fft.irfft(spectrum / (1 + (low / f) ** 4) / (1 + (f / high) ** 4), len(sound))


def tone(sound, curve):
    """Raises and lowers ranges. `curve` is a list of `(frequency, dB)`, joined by lines."""
    f = np.log(np.fft.rfftfreq(len(sound), 1 / RATE) + 1.0)
    at, by = zip(*curve)
    return np.fft.irfft(np.fft.rfft(sound) * 10 ** (np.interp(f, np.log(at), by) / 20), len(sound))


# Small speakers have no bass, so the songs live in the middle and the percussion shines.
SONG_CURVE = ((30, -9), (90, -7), (180, -3.5), (450, 0), (1_500, 4), (4_000, 8), (9_000, 9), (16_000, 5))


def noise(seconds, low, high):
    return band(rng.uniform(-1, 1, int(seconds * RATE)), low, high)


# --- Pitched ---

def bass(pitch, seconds):
    f, t = hz(pitch), clock(seconds)
    note = sum(np.sin(2 * np.pi * k * f * t) / k * np.exp(-t * (1.2 + 1.1 * k)) for k in range(1, 12))
    return gate(np.tanh(1.6 * note) * 0.6, 0.004, 0.035)


def rhodes(pitch, seconds, touch=1.0):
    f, t = hz(pitch), clock(seconds)
    tine = 0.12 * touch * np.sin(2 * np.pi * 7.02 * f * t) * np.exp(-14 * t)
    body = np.sin(2 * np.pi * f * t + 1.5 * touch * np.sin(2 * np.pi * f * t) * np.exp(-3.5 * t))
    return gate((body + tine) * np.exp(-1.3 * t) * 0.5, 0.003, 0.08)


def vibes(pitch, seconds):
    f, t = hz(pitch), clock(seconds)
    note = np.sin(2 * np.pi * f * t) + 0.22 * np.sin(2 * np.pi * 4 * f * t) * np.exp(-6 * t)
    note += 0.07 * np.sin(2 * np.pi * 10 * f * t) * np.exp(-25 * t)
    return gate(note * np.exp(-1.9 * t) * (1 + 0.18 * np.sin(2 * np.pi * 5.2 * t)) * 0.5, 0.002, 0.12)


def brass(pitch, seconds, shine=1.0):
    """Two players. The high partials arrive later, which is what makes it sound blown."""
    f, t = hz(pitch), clock(seconds)
    scoop = -0.35 * np.exp(-t / 0.03)
    note = np.zeros_like(t)
    for cents, lag in ((-5, 0.0), (6, 0.7)):
        wobble = 0.09 * np.sin(2 * np.pi * 5.4 * t + lag) * np.clip((t - 0.18) * 5, 0, 1)
        turn = 2 * np.pi * np.cumsum(f * 2 ** ((scoop + wobble + cents / 100) / 12)) / RATE
        for k in range(1, 17):
            if k * f > 13_000:
                break
            swell = 1 - np.exp(-t / (0.006 + 0.0045 * k / shine))
            note += np.sin(k * turn + k * lag) * swell * np.exp(-t * 0.25 * k) / k ** (1.0 + 0.25 / shine)
    return gate(np.tanh(note * 0.8) * 0.42, 0.006, 0.06)


def guitar(pitch, seconds, ring=0.992):
    """A plucked string: a burst of noise that goes round and loses its edge."""
    f = hz(pitch)
    period = int(RATE / f)
    string = band(rng.uniform(-1, 1, period), 90, 5_200)
    string -= string.mean()
    turns = []
    for _ in range(int(seconds * RATE / period) + 2):
        turns.append(string)
        string = (0.5 * string + 0.5 * np.roll(string, 1)) * ring
    raw = np.concatenate(turns)
    # The string is a whole number of samples long; this puts it in tune.
    at = clock(seconds) * RATE * (period + 0.5) * f / RATE
    note = np.interp(at, np.arange(len(raw)), raw)
    return gate(note / (np.abs(note).max() + 1e-9) * 0.6, 0.001, 0.02)


def whistle(pitch, seconds):
    f, t = hz(pitch), clock(seconds)
    wobble = 1 + 0.006 * np.sin(2 * np.pi * 5.6 * t) * np.clip(t * 6, 0, 1)
    turn = 2 * np.pi * np.cumsum(f * wobble * (1 - 0.03 * np.exp(-t / 0.02))) / RATE
    breath = noise(seconds, f * 0.8, f * 1.5) * 0.35
    return gate((np.sin(turn) + 0.05 * np.sin(2 * turn) + breath) * 0.4, 0.025, 0.07)


def strings(pitch, seconds, trembling=0.0):
    f, t = hz(pitch), clock(seconds)
    note = np.zeros_like(t)
    for cents in (-8, -2, 3, 9):
        turn = 2 * np.pi * f * 2 ** (cents / 1200) * t + rng.uniform(0, 6)
        for k in range(1, 9):
            note += np.sin(k * turn) / k ** 1.5
    if trembling:
        note *= 1 - 0.6 * (0.5 + 0.5 * np.sin(2 * np.pi * trembling * t))
    return gate(note * 0.12, min(0.12, seconds / 3), min(0.2, seconds / 3))


def bell(pitch, seconds, ratio=3.5, edge=2.0, fade=6.0):
    f, t = hz(pitch), clock(seconds)
    return gate(np.sin(2 * np.pi * f * t + edge * np.exp(-2 * fade * t) * np.sin(2 * np.pi * ratio * f * t)) * np.exp(-fade * t) * 0.5, 0.001, 0.05)


# --- Percussion ---

def surdo(f=62.0, seconds=0.5, fade=7.0):
    t = clock(seconds)
    turn = 2 * np.pi * np.cumsum(f * (1 + 0.9 * np.exp(-t / 0.018))) / RATE
    return gate(np.sin(turn) * np.exp(-fade * t) + noise(seconds, 200, 1_500) * np.exp(-90 * t) * 0.5, 0.001, 0.03)


def tamborim(seconds=0.12):
    t = clock(seconds)
    skin = np.sin(2 * np.pi * 780 * (1 + 0.12 * np.exp(-t / 0.006)) * t) + 0.5 * np.sin(2 * np.pi * 1_420 * t)
    return gate(skin * np.exp(-55 * t) * 0.6 + noise(seconds, 1_500, 7_000) * np.exp(-110 * t), 0.0008, 0.02)


def shaker(seconds=0.09, fade=42.0):
    t = clock(seconds)
    return gate(noise(seconds, 5_000, 12_000) * np.exp(-fade * t) * 1.6, 0.006, 0.02)


def pandeiro(seconds=0.16):
    """Jingles over a soft skin."""
    t = clock(seconds)
    jingles = noise(seconds, 6_500, 13_000) * (0.6 + 0.4 * np.sin(2 * np.pi * 38 * t)) * np.exp(-24 * t)
    return gate(jingles * 1.4 + np.sin(2 * np.pi * 210 * t) * np.exp(-45 * t) * 0.35, 0.001, 0.03)


def agogo(high=False, seconds=0.35):
    f, t = (1_175.0 if high else 784.0), clock(seconds)
    note = sum(level * np.sin(2 * np.pi * f * part * t) for part, level in ((1, 1), (1.51, 0.5), (2.62, 0.35), (4.1, 0.15)))
    return gate(note * np.exp(-13 * t) * 0.35, 0.0008, 0.04)


def snare(seconds=0.2):
    t = clock(seconds)
    return gate(noise(seconds, 900, 9_000) * np.exp(-24 * t) * 1.1 + np.sin(2 * np.pi * 185 * t) * np.exp(-32 * t) * 0.5, 0.001, 0.03)


def cuica(start, end, seconds):
    """The laughing drum: it glides between two notes."""
    t = clock(seconds)
    f = hz(start) * (hz(end) / hz(start)) ** np.clip(t / seconds * 1.25, 0, 1)
    turn = 2 * np.pi * np.cumsum(f) / RATE
    rub = 0.75 + 0.25 * np.sin(2 * np.pi * 31 * t)
    note = np.sin(turn) + 0.45 * np.sin(2 * turn) + 0.2 * np.sin(3 * turn)
    return gate(note * rub * np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.6 * 0.4, 0.01, 0.03)


def rise(seconds, low=300, high=7_000):
    """Air going up, before something happens."""
    t = clock(seconds) / seconds
    layers = [noise(seconds, low * 2 ** k, low * 2 ** (k + 1)) for k in range(5) if low * 2 ** k < high]
    where = t * len(layers)
    return gate(sum(layer * np.exp(-((where - k - 0.5) ** 2)) for k, layer in enumerate(layers)) * t ** 1.5 * 2, 0.01, 0.01)


# --- Mixing ---

class Tape:
    """Two channels and a room. A loop is a circle: what rings past the end lands on the start,
    so nobody hears where it begins again."""

    def __init__(self, seconds, is_loop=True):
        self.size = int(round(seconds * RATE))
        self.is_loop = is_loop
        self.dry = np.zeros((self.size, 2))
        self.wet = np.zeros((self.size, 2))

    def add(self, note, at, level=1.0, pan=0.0, room=0.12):
        start = int(round(at * RATE))
        if not self.is_loop:
            note = note[: max(0, self.size - start)]
        where = (start + np.arange(len(note))) % self.size
        # Equal power, so the middle is not louder than the sides.
        sides = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * level
        # A note may be longer than the loop itself.
        for first in range(0, len(note), self.size):
            part = slice(first, first + self.size)
            self.dry[where[part]] += note[part, None] * sides
            self.wet[where[part]] += note[part, None] * sides * room

    def master(self, loudness, seconds=1.7, ceiling=0.89, curve=None):
        """Room, then as loud as asked (RMS in dB) with the peaks rounded off."""
        t = clock(seconds)
        size = self.size if self.is_loop else self.size + len(t)
        mix = np.empty_like(self.dry)
        for side in range(2):
            echo = rng.normal(0, 1, len(t)) * np.exp(-4.2 * t) * np.clip(t / 0.012, 0, 1)
            echo = band(echo, 250, 6_000)
            echo /= np.sqrt((echo ** 2).sum())
            whole = np.zeros(size)
            # A room longer than the loop also goes round.
            np.add.at(whole, np.arange(len(echo)) % size, echo)
            around = np.fft.irfft(np.fft.rfft(self.wet[:, side], size) * np.fft.rfft(whole), size)
            mix[:, side] = self.dry[:, side] + around[: self.size]
        # Nothing useful lives below 32 Hz, and it only eats the headroom.
        for side in range(2):
            mix[:, side] = band(mix[:, side], 32, 17_000)
            if curve:
                mix[:, side] = tone(mix[:, side], curve)
        for _ in range(6):
            mix *= 10 ** (loudness / 20) / (np.sqrt((mix ** 2).mean()) + 1e-12)
            mix = np.tanh(mix / ceiling) * ceiling
        return mix
