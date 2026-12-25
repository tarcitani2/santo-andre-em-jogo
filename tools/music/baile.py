"""The song of the secret cast: a baile funk that breaks the menu, goes silent, turns a key and
explodes. Same rules of `band`: sums of sines and noise, no samples, a tune of its own.

Everything is counted in beats of 60/130 s from the first sample, because the animation reads the
same table. See the animation of the secret cast, in client/scripts, for who follows it:

     0, 2, 3    the page breaks          12 to 30     nine sections of two beats, one for each
     4 to 7.5   everything is sucked in  30 to 32.25  nine hits, one every quarter of a beat
     7.5 to 8   nothing                  33.5 to 34   nothing but breath
     8          a key falls              34, 35, 36   the letters land, bells at 38
     11         the lock turns           34 to 66     the part that goes round
"""

import band as b
from band import np, RATE, clock, gate, hz, midi, noise

TEMPO = 130
BEAT = 60.0 / TEMPO
DROP, ANTHEM, ROUND = 12, 34, 32
# The part that goes round is written once more after the end, long enough for what only happens
# the first time to be over when the player comes back. See `Music.turning`.
AGAIN = 13
rng = np.random.default_rng(1553)


def at_phase(f):
    return 2 * np.pi * np.cumsum(f) / RATE


def dirt(sound, how=2.5):
    return np.tanh(sound * how) / np.tanh(how)


def fit(sound):
    return sound / (np.abs(sound).max() + 1e-9)


# --- Drums ---

def kick(seconds=0.34, low=50.0, hard=1.0):
    t = clock(seconds)
    f = low + 190 * np.exp(-t / 0.022) * hard + 34 * np.exp(-t / 0.09)
    body = dirt(np.sin(at_phase(f)) * np.exp(-6.5 * t), 3.2)
    return gate(body + noise(seconds, 1_800, 9_000) * np.exp(-260 * t) * 0.7, 0.0006, 0.04)


def atabaque(pitch=230.0, seconds=0.22, slap=1.0):
    """The hand drum that carries the baile."""
    t = clock(seconds)
    f = pitch * (1 + 0.55 * np.exp(-t / 0.012))
    skin = np.sin(at_phase(f)) + 0.45 * np.sin(at_phase(f * 1.59)) + 0.25 * np.sin(at_phase(f * 2.14))
    return gate(dirt(skin * np.exp(-19 * t), 1.8) * 0.8 + noise(seconds, 1_400, 6_500) * np.exp(-150 * t) * slap, 0.0006, 0.03)


def clap(seconds=0.24):
    t = clock(seconds)
    hands = sum(np.where(t >= late, np.exp(-150 * np.maximum(t - late, 0)), 0) * loud for late, loud in ((0, 1), (0.009, 0.8), (0.019, 0.7)))
    return gate(noise(seconds, 900, 7_500) * (hands + 0.55 * np.exp(-19 * t)) * 1.5, 0.0005, 0.04)


def crack(seconds=0.2):
    t = clock(seconds)
    return gate(dirt(noise(seconds, 1_100, 10_000) * np.exp(-26 * t) * 1.6 + np.sin(at_phase(205 + 130 * np.exp(-t / 0.01))) * np.exp(-28 * t), 1.8), 0.0005, 0.03)


def hat(seconds=0.05, fade=75.0):
    t = clock(seconds)
    return gate(noise(seconds, 7_000, 14_000) * np.exp(-fade * t) * 1.8, 0.0008, 0.015)


def eight(pitch, seconds, slide_to=None, slide_at=0.55, dirty=3.4):
    """The long distorted bass, which glides to another note before it ends."""
    t = clock(seconds)
    f = np.full(len(t), hz(pitch))
    if slide_to is not None:
        f = f * (hz(slide_to) / hz(pitch)) ** (np.clip((t / seconds - slide_at) / max(1e-6, 1 - slide_at) * 1.4, 0, 1) ** 1.5)
    f = f * (1 + 1.1 * np.exp(-t / 0.012))
    turn = at_phase(f)
    note = np.sin(turn) + 0.16 * np.sin(2 * turn)
    # The dirt is what a small speaker hears of a bass.
    dirty_part = b.band(dirt(note * np.exp(-0.8 * t), dirty * 2.2), 130, 3_200)
    return gate(note * np.exp(-1.1 * t) * 0.75 + dirty_part * 0.62, 0.002, 0.03)


# --- Tunes ---

def cowbell(pitch, seconds=0.3):
    """Two squares that do not agree, out of a small clean filter and then out of a dirty one."""
    f, t = hz(pitch), clock(seconds)
    note = np.zeros(len(t))
    for ratio, level in ((1.0, 1.0), (1.504, 0.75)):
        for k in range(1, 24, 2):
            if k * f * ratio > 12_000:
                break
            note += np.sin(2 * np.pi * k * f * ratio * t) / k * level
    strike = np.exp(-60 * t) * 0.8 + np.exp(-8.5 * t)
    return gate(dirt(b.band(note, f * 0.8, 5_200) * strike, 1.9) * 0.6, 0.0006, 0.04)


def lead_brass(pitch, seconds, shine=2.4):
    return dirt(b.brass(pitch, seconds, shine), 1.7) * 0.6


VOWELS = {"e": ((520, 1.0, 90), (1_850, 0.55, 140), (2_550, 0.4, 180), (3_600, 0.18, 250)),
    "i": ((320, 1.0, 70), (2_250, 0.5, 150), (3_000, 0.4, 200), (3_800, 0.16, 260)),
    "o": ((430, 1.0, 80), (820, 0.75, 100), (2_600, 0.14, 180), (3_400, 0.08, 250)),
    "a": ((760, 1.0, 110), (1_250, 0.7, 120), (2_600, 0.3, 180), (3_500, 0.15, 250))}


def mouth(sound, vowel):
    """What the throat makes, through the shape of a mouth."""
    f = np.fft.rfftfreq(len(sound), 1 / RATE)
    shape = sum(level / (1 + ((f - at) / wide) ** 2) for at, level, wide in VOWELS[vowel])
    return np.fft.irfft(np.fft.rfft(sound) * shape, len(sound))


def throats(pitches, seconds, bend, breath=0.12):
    """Many people at once: each one starts when it can and never quite in tune."""
    size = int(seconds * RATE)
    whole = np.zeros(size)
    t = clock(seconds)
    for pitch in pitches:
        late = rng.uniform(0, 0.012)
        f = hz(pitch) * 2 ** (rng.normal(0, 0.22) / 12) * bend(t) * (1 + 0.008 * np.sin(2 * np.pi * rng.uniform(4, 6.5) * t + rng.uniform(0, 6)))
        turn = at_phase(f) + rng.uniform(0, 6)
        voice = sum(np.sin(k * turn) / k ** 0.8 for k in range(1, 26))
        whole += voice * np.clip((t - late) / 0.015, 0, 1)
    return whole / len(pitches) + noise(seconds, 800, 6_000) * breath * 4


def hey(seconds=0.42, people=9, high=0):
    """The crowd shouts it: air, "e", and it closes in an "i"."""
    t = clock(seconds)
    pitches = [rng.uniform(50, 68) + high for _ in range(people)]
    raw = throats(pitches, seconds, lambda x: 1 + 0.10 * np.sin(np.pi * np.clip(x / seconds * 1.3, 0, 1)) - 0.12 * np.clip(x / seconds - 0.6, 0, 1))
    turn = np.clip((t / seconds - 0.4) / 0.3, 0, 1)
    voice = mouth(raw, "e") * (1 - turn) + mouth(raw, "i") * turn * 0.9
    air = noise(seconds, 900, 5_000) * np.exp(-((t - 0.012) / 0.02) ** 2) * 1.2
    return gate(dirt(fit(voice) * np.minimum(1, t / 0.02) * np.exp(-3.2 * np.maximum(t - 0.16, 0) / seconds), 1.6) * 0.8 + air * 0.3, 0.002, 0.08)


def choir(pitch, seconds, vowel="o", people=7):
    t = clock(seconds)
    tuned = [midi_of(pitch)] * people
    raw = throats(tuned, seconds, lambda x: 1 - 0.05 * np.exp(-x / 0.03), 0.03)
    return gate(dirt(fit(mouth(raw, vowel)), 1.3) * np.minimum(1, t / 0.035) * 0.7, 0.01, 0.07)


def third(pitch):
    """The one that belongs to the scale of A minor, over any of its notes."""
    return 4 if midi_of(pitch) % 12 in (0, 5, 7) else 3


def midi_of(pitch):
    return midi(pitch) if isinstance(pitch, str) else pitch


def orchestra(pitch, seconds=0.45, middle=None):
    """Everybody hits one chord at the same time. Without a middle it is neither sad nor happy."""
    root = midi_of(pitch)
    t = clock(seconds)
    note = np.zeros(len(t))
    for step in (0, 7, 12, 19, 24) + ((12 + middle,) if middle else ()):
        f = hz(root + step) * (1 + 0.012 * np.exp(-t / 0.02))
        for cents in (-9, 7):
            turn = at_phase(f * 2 ** (cents / 1200))
            note += sum(np.sin(k * turn + k) / k for k in range(1, 9))
    return gate(dirt(fit(note) * np.exp(-6.5 * t) + noise(seconds, 500, 6_000) * np.exp(-60 * t) * 0.4, 1.9) * 0.7, 0.0015, 0.05)


def zap(start, end, seconds=0.3):
    """A toy laser."""
    t = clock(seconds)
    f = start * (end / start) ** ((t / seconds) ** 0.55)
    turn = at_phase(f)
    return gate(sum(np.sin(k * turn) / k for k in (1, 2, 3, 5)) * np.exp(-6 * t) * 0.5, 0.001, 0.03)


def spring(seconds=0.5, low=150.0):
    """The boing of a cartoon."""
    t = clock(seconds)
    f = low * (1 + 0.9 * t / seconds) * (1 + 0.32 * np.sin(2 * np.pi * (24 - 18 * t / seconds) * t))
    turn = at_phase(f)
    return gate(dirt(np.sin(turn) + 0.5 * np.sin(3 * turn) + 0.25 * np.sin(5 * turn), 1.4) * np.exp(-5 * t) * 0.6, 0.002, 0.05)


def shouted(pitch, seconds):
    return choir(pitch, seconds, "a", 8)


# --- Things that break ---

def glass(seconds=1.6, pieces=70, low=1_900, high=9_500, spread=0.35):
    """A burst and then pieces that fall, each one with its own small note."""
    t = clock(seconds)
    whole = noise(seconds, 2_500, 13_000) * np.exp(-38 * t) * 1.3
    for piece in range(pieces):
        start = abs(rng.normal(0, spread)) if piece > 8 else 0.0
        length = rng.uniform(0.05, 0.3)
        first = int(start * RATE)
        x = clock(length)
        f = np.exp(rng.uniform(np.log(low), np.log(high)))
        bit = (np.sin(2 * np.pi * f * x) + 0.5 * np.sin(2 * np.pi * f * 1.47 * x)) * np.exp(-x * rng.uniform(18, 50)) * rng.uniform(0.05, 0.24)
        bit[:24] *= np.linspace(0, 1, 24)
        bit = bit[: max(0, len(whole) - first)]
        whole[first: first + len(bit)] += bit
    return gate(whole * 0.7, 0.0005, 0.1)


def tear(seconds=0.35):
    """Paper: noise that comes in small bites."""
    t = clock(seconds)
    bites = np.interp(np.arange(len(t)), np.arange(0, len(t) + 260, 260), rng.uniform(0, 1, len(t) // 260 + 2) ** 3)
    return gate(noise(seconds, 1_200, 9_000) * bites * np.exp(-5 * t) * 2.6, 0.001, 0.05)


def boom(seconds=1.6, low=36.0, top=170.0):
    t = clock(seconds)
    f = low + top * np.exp(-t / 0.05)
    body = dirt(np.sin(at_phase(f)) * np.exp(-2.6 * t), 3.0)
    dust = b.band(noise(seconds, 60, 1_600), 60, 1_600) * np.exp(-6 * t) * 1.6
    return gate(body + dust + noise(seconds, 1_500, 9_000) * np.exp(-90 * t), 0.0006, 0.25)


def slam(seconds=0.6, hard=1.0):
    """A fist on a metal door."""
    t = clock(seconds)
    door = sum(np.sin(2 * np.pi * f * t + k) * np.exp(-t * fade) for k, (f, fade) in enumerate(((187, 11), (311, 14), (523, 18), (877, 24), (1_390, 30))))
    return gate(dirt(boom(seconds, 44, 210 * hard)[: len(t)] * 1.1 + door * 0.22 + noise(seconds, 700, 9_000) * np.exp(-42 * t) * 1.1, 1.8), 0.0006, 0.1)


def drone(seconds, pitch="A1"):
    t = clock(seconds)
    f = hz(pitch)
    note = np.zeros(len(t))
    for ratio, wide in ((1.0, 0.31), (1.0595, 0.47), (1.414, 0.23)):
        turn = 2 * np.pi * f * ratio * t
        note += sum(np.sin(k * turn + k * wide * np.sin(2 * np.pi * wide * t)) / k ** 1.2 for k in range(1, 9))
    return gate(note * 0.2 * (0.7 + 0.3 * np.sin(2 * np.pi * 5 * t)), 0.12, 0.05)


def metal(seconds, parts, fades, level=1.0):
    t = clock(seconds)
    return gate(sum(np.sin(2 * np.pi * f * t + k) * np.exp(-t * fade) / (1 + 0.35 * k) for k, (f, fade) in enumerate(zip(parts, fades))) * level, 0.0004, 0.05)


def key_ting(high=1.0, seconds=1.6):
    return metal(seconds, [f * high for f in (3_120, 4_870, 6_430, 8_260, 10_100)], (4.2, 5.5, 8, 12, 18), 0.4)


def heart(seconds=0.4, low=47.0):
    t = clock(seconds)
    beat = np.sin(at_phase(low + 55 * np.exp(-t / 0.03))) * np.exp(-11 * t)
    return gate(dirt(beat, 2.2) + b.band(noise(seconds, 90, 420), 90, 420) * np.exp(-30 * t) * 1.2, 0.002, 0.08)


def scrape(seconds=0.2):
    """Teeth of a key going past the pins."""
    t = clock(seconds)
    teeth = np.zeros(len(t))
    for index in range(5):
        x = np.maximum(t - 0.036 * index, 0)
        teeth += np.where(t >= 0.036 * index, np.exp(-x * 190), 0) * (0.6 + 0.12 * index)
    return gate(noise(seconds, 2_200, 9_500) * teeth * 1.6 + metal(seconds, (2_310, 3_720), (40, 55), 0.12), 0.0006, 0.02)


def clack(seconds=0.7):
    """The lock gives in: the bolt, then its weight."""
    whole = metal(seconds, (412, 688, 1_130, 1_870, 3_050), (15, 19, 26, 34, 48), 0.5)
    t = clock(seconds)
    whole += noise(seconds, 900, 9_000) * np.exp(-120 * t) * 1.7 + dirt(np.sin(at_phase(58 + 150 * np.exp(-t / 0.02))) * np.exp(-9 * t), 2.6) * 0.9
    second = int(0.055 * RATE)
    whole[second:] += (noise(seconds, 700, 6_000) * np.exp(-150 * t))[: len(whole) - second] * 1.0
    return gate(dirt(whole, 1.7), 0.0005, 0.12)


def siren(seconds, low, high, first, last):
    """The horn of the baile: each turn is shorter than the one before."""
    t = clock(seconds) / seconds
    turns = np.cumsum(first * (last / first) ** t) / RATE
    # From 0 to 1 all along, so it also gets higher.
    f = low * (high / low) ** (0.62 * t + 0.38 * (0.5 - 0.5 * np.cos(2 * np.pi * turns)))
    turn = at_phase(f)
    return gate(dirt(np.sin(turn) + 0.4 * np.sin(2 * turn) + 0.3 * np.sin(3 * turn), 1.6) * 0.5, 0.05, 0.004)


def backwards(sound):
    """What rang now arrives."""
    return gate(sound[::-1].copy(), 0.02, 0.003)


def sucked(seconds, low=90, high=2_600):
    t = clock(seconds) / seconds
    f = low * (high / low) ** (t ** 2.2)
    turn = at_phase(f)
    air = b.rise(seconds, 260, 9_000)
    return gate((np.sin(turn) + 0.5 * np.sin(2 * turn) + 0.33 * np.sin(3 * turn)) * t ** 1.4 * 0.45 + fit(air) * 0.7, 0.05, 0.003)


def till(seconds=1.4):
    """The till opens and the bells do not stop."""
    whole = np.zeros(int(seconds * RATE))
    for index, pitch in enumerate("E6 A6 C#7 E7 A7 E7 A7 C#7".split()):
        start = int((0.0 if index < 2 else 0.055 * (index - 1)) * RATE)
        note = b.bell(pitch, 0.9, 2.76, 1.6, 5.0) * (0.9 if index < 2 else 0.6)
        whole[start: start + len(note)] += note[: len(whole) - start]
    t = clock(seconds)
    return gate(whole * 0.7 + noise(seconds, 2_000, 11_000) * np.exp(-60 * t) * 0.5, 0.0005, 0.1)


# --- Putting it together ---

class Booth:
    """A tape with two groups: what hits, and what ducks when it hits."""

    def __init__(self, beats):
        self.size = int(round(beats * BEAT * RATE))
        self.hits = b.Tape(beats * BEAT, False)
        self.tune = b.Tape(beats * BEAT, False)
        self.duck = np.ones(self.size)

    def hit(self, note, beat, level=1.0, pan=0.0, room=0.08):
        self.hits.add(note, beat * BEAT, level, pan, room)

    def play(self, note, beat, level=1.0, pan=0.0, room=0.15):
        self.tune.add(note, beat * BEAT, level, pan, room)

    def wide(self, make, beat, level=1.0, room=0.15):
        """Twice, never equal, one on each side."""
        self.play(make(), beat, level * 0.75, -0.75, room)
        self.play(make(), beat, level * 0.75, 0.75, room)

    def push(self, beat, depth=0.65, seconds=0.2):
        first = int(round(beat * BEAT * RATE))
        t = clock(seconds)[: max(0, self.size - first)]
        self.duck[first: first + len(t)] *= 1 - depth * np.exp(-t / (seconds * 0.35)) * np.clip(1.15 - t / seconds, 0, 1)

    def sound(self, seconds=1.1, wet=1.0):
        echo_t = clock(seconds)
        whole = np.zeros((self.size, 2))
        for tape, duck, level in ((self.hits, None, 1.0), (self.tune, self.duck, 1.35)):
            for side in range(2):
                echo = rng.normal(0, 1, len(echo_t)) * np.exp(-5.6 / seconds * echo_t) * np.clip(echo_t / 0.006, 0, 1)
                echo = b.band(echo, 260, 7_500)
                echo /= np.sqrt((echo ** 2).sum())
                size = self.size + len(echo)
                around = np.fft.irfft(np.fft.rfft(tape.wet[:, side], size) * np.fft.rfft(echo, size), size)[: self.size]
                part = (tape.dry[:, side] + around * wet) * level
                whole[:, side] += part if duck is None else part * duck
        return whole


STEP = 0.25
# The beat of the baile over sixteen steps: "tum, tcha, tcha, tum tum, tcha".
KICKS = "9..3....7.8....."
HANDS = "...8..8...3.9..6"
TOMS = "..3.4.2.5..4..75"
HATS = "4363436343634366"


def baile(s, bar_at, level=1.0, fill=False, steps=16):
    """One bar of the groove, or part of it."""
    for step in range(steps):
        beat = bar_at + step * STEP
        if KICKS[step].isdigit():
            loud = int(KICKS[step]) / 9
            s.hit(kick(), beat, 0.95 * loud * level, 0, 0.02)
            s.push(beat, 0.6 * loud)
        if HANDS[step].isdigit():
            loud = int(HANDS[step]) / 9
            s.hit(clap(), beat, 0.5 * loud * level, 0.08, 0.16)
            s.hit(crack(), beat, 0.42 * loud * level, -0.08, 0.1)
            s.hit(atabaque(262 if step != 12 else 214), beat, 0.5 * loud * level, -0.3, 0.1)
        if TOMS[step].isdigit():
            pitch = (170, 205, 236, 300)[(step * 5) % 4]
            s.hit(atabaque(pitch, 0.2, 0.5), beat, 0.55 * int(TOMS[step]) / 9 * level, 0.45, 0.12)
        s.hit(hat(0.05, 60 if step % 4 == 2 else 95), beat, 0.17 * int(HATS[step]) / 6 * level, 0.35 - 0.7 * (step % 2), 0.04)
    if fill:
        for index in range(6):
            s.hit(atabaque(180 + 38 * index, 0.18), bar_at + 2.5 + index * STEP, (0.4 + 0.07 * index) * level, -0.6 + 0.24 * index, 0.14)


# Half a bar for each one of the cast: the chord goes up and the voice that shouts it changes.
CLIMB = ["A2", "C3", "D3", "E3", "G3", "A3", "C4", "D4", "E4"]
COLOURS = ["brass", "bell", "crowd", "zap", "horn", "spring", "choir", "steel", "all"]
# The cowbell, in sixteenths over two bars: step, note.
RIFF = [(0, "A4"), (3, "A4"), (6, "C5"), (8, "A4"), (11, "G4"), (12, "E4"), (14, "G4"),
    (16, "A4"), (19, "A4"), (22, "D5"), (24, "C5"), (26, "A4"), (28, "G4"), (30, "G#4")]


def colour(s, name, root, beat):
    p = midi(root)
    if name in ("brass", "all"):
        for index, up in enumerate((0, 7, 12, 19)):
            s.play(lead_brass(p + 12 + up, 0.42), beat, 0.3, -0.5 + 0.33 * index, 0.2)
    if name == "bell":
        for index in range(4):
            s.play(b.bell(p + 36 + (0, third(p), 7, 12)[index], 0.5, 2.76, 2.6, 6), beat + index * 0.125, 0.42, -0.6 + 0.4 * index, 0.3)
    if name in ("crowd", "all"):
        s.wide(lambda: hey(0.42, 8, 2), beat, 0.6, 0.2)
    if name in ("zap", "all"):
        s.play(zap(2_900, 210, 0.34), beat, 0.36, 0.3, 0.2)
    if name == "horn":
        s.play(siren(0.85, 520, 1_500, 5, 9), beat, 0.27, -0.2, 0.25)
    if name == "spring":
        s.play(spring(0.6, hz(p)), beat, 0.5, 0.1, 0.18)
    if name == "choir":
        for up, pan in ((0, -0.5), (7, 0.5), (12, 0)):
            s.play(shouted(p + up, 0.5), beat, 0.34, pan, 0.25)
    if name == "steel":
        s.play(metal(0.8, [hz(p) * k for k in (2, 3.01, 4.9, 7.3, 10.6)], (6, 8, 11, 15, 20), 0.55), beat, 0.55, -0.1, 0.28)


def broken():
    """Beats 0 to 7.5: three cracks, and then it all goes down the drain."""
    s = Booth(7.5)
    s.hit(boom(1.9, 34, 190), 0, 1.25, 0, 0.12)
    s.hit(glass(1.6, 90), 0, 0.85, 0.2, 0.25)
    s.hit(tear(0.45), 0, 0.8, -0.3, 0.1)
    s.hit(slam(0.7), 0, 0.7, 0, 0.12)
    s.hit(boom(1.0, 46, 260), 2, 1.0, -0.2, 0.12)
    s.hit(glass(1.2, 60, 2_900, 11_500, 0.25), 2, 0.85, -0.45, 0.25)
    s.hit(tear(0.3), 2, 0.7, 0.4, 0.1)
    s.hit(crack(), 2, 0.7)
    s.hit(boom(1.3, 40, 320), 3, 1.2, 0.2, 0.12)
    s.hit(glass(1.5, 110, 2_200, 12_500, 0.4), 3, 1.0, 0.45, 0.28)
    s.hit(tear(0.5), 3, 0.85, -0.4, 0.1)
    s.hit(slam(0.7), 3, 0.7, 0, 0.12)
    s.play(drone(4.3 * BEAT), 0.1, 0.36, 0, 0.2)
    for index in range(9):
        s.play(metal(0.25, (rng.uniform(3_000, 8_500), rng.uniform(5_000, 11_000)), (26, 38), 0.4), rng.uniform(0.7, 3.9), rng.uniform(0.1, 0.24), rng.uniform(-0.9, 0.9), 0.4)
    long = 3.5 * BEAT
    s.play(sucked(long), 4, 0.8, 0, 0.2)
    s.play(siren(long, 420, 2_300, 2.2, 15), 4, 0.34, 0, 0.22)
    # Snares that run faster and faster.
    beat, gap = 4.0, 0.5
    while beat < 7.47:
        share = (beat - 4) / 3.5
        s.hit(crack(0.13), beat, 0.2 + 0.5 * share, 0.25 * np.sin(beat * 9), 0.06)
        s.hit(atabaque(150 + 330 * share, 0.12), beat, 0.18 + 0.3 * share, -0.3, 0.06)
        beat += gap
        gap = max(0.055, gap * 0.885)
    for start, take, pan in ((4.6, glass(1.1, 60), 0.6), (5.7, glass(0.9, 60, 3_000, 12_000), -0.6), (6.1, boom(0.64, 45, 120), 0)):
        note = backwards(take)
        s.play(note, 7.5 - len(note) / RATE / BEAT, 0.7, pan, 0.15)
    sound = s.sound()
    # The drain closes at once.
    sound[-240:] *= np.linspace(1, 0, 240)[:, None]
    return sound


def lock():
    """Beats 8 to 12, in the dark: a key falls, two hearts, and somebody opens."""
    s = Booth(4)
    s.play(key_ting(), 0, 0.5, 0.15, 0.7)
    for beat, high, level, pan in ((0.36, 1.12, 0.2, 0.3), (0.58, 1.07, 0.13, 0.4), (0.70, 1.19, 0.08, 0.45)):
        s.play(key_ting(high, 0.8), beat, level, pan, 0.8)
    for beat, level in ((1, 0.62), (2, 0.8)):
        s.hit(heart(), beat, level, 0, 0.05)
        s.hit(heart(0.3, 40), beat + 0.38, level * 0.6, 0, 0.05)
    s.play(scrape(), 2.5, 0.42, 0.05, 0.25)
    s.hit(clack(), 3, 1.0, 0, 0.35)
    note = backwards(np.concatenate([lead_brass("A3", 0.5 * BEAT)]) * 0.6 + glass(0.5 * BEAT, 20) * 0.8 + fit(noise(0.5 * BEAT, 500, 9_000) * np.exp(-9 * clock(0.5 * BEAT))) * 0.6)
    s.play(note, 3.5, 0.62, 0, 0.1)
    sound = s.sound(2.4, 1.0)
    sound[-120:] *= np.linspace(1, 0, 120)[:, None]
    return sound


def drop():
    """Beats 12 to 33.5: nine introductions, nine shots and the climb."""
    s = Booth(21.5)
    for bar in range(4):
        baile(s, bar * 4, 0.95)
    baile(s, 16, 0.95, steps=8)
    for index, (root, name) in enumerate(zip(CLIMB, COLOURS)):
        beat = index * 2
        s.hit(slam(0.62), beat, 1.0, 0, 0.12)
        s.hit(glass(0.4, 16, 3_000, 9_000, 0.08), beat, 0.28, 0.3, 0.12)
        s.push(beat, 0.55, 0.16)
        s.play(orchestra(midi(root) + 12, 0.5, third(root)), beat, 0.62, 0, 0.18)
        colour(s, name, root, beat)
        s.hit(slam(0.3, 0.6), beat + 1, 0.42, 0, 0.08)
        s.play(orchestra(midi(root) + 12, 0.2), beat + 1, 0.2, 0.3, 0.12)
        if index % 2 == 1:
            s.wide(lambda: hey(0.32, 6), beat + 1.5, 0.3, 0.2)
        # The bass stays home and bites the note of whoever arrives.
        low = midi(root) - 12 if midi(root) < 52 else midi(root) - 24
        s.play(eight("A1", 0.72 * BEAT), beat, 0.5, 0, 0.0)
        s.play(eight("A1", 0.95 * BEAT, low, 0.35), beat + 0.75, 0.5, 0, 0.0)
        s.play(eight(low, 0.24 * BEAT, dirty=5), beat + 1.75, 0.5, 0, 0.0)
    for turn in range(3):
        for step, pitch in RIFF:
            beat = turn * 8 + step * STEP
            if beat < 18:
                s.play(cowbell(pitch, 0.26), beat, 0.36, 0.22, 0.14)
                s.play(cowbell(midi(pitch) + 12, 0.16), beat + STEP / 2, 0.1, -0.5, 0.2)
    for index in range(9):
        beat, up = 18 + index * STEP, (0, 2, 3, 5, 7, 8, 10, 11, 12)[index]
        s.hit(slam(0.16, 0.7), beat, 0.62 + 0.03 * index, 0, 0.05)
        s.hit(crack(0.12), beat, 0.4, 0, 0.05)
        s.play(orchestra(57 + up, 0.12), beat, 0.6 + 0.03 * index, 0.5 * (-1) ** index, 0.12)
        s.play(cowbell(69 + up, 0.16), beat, 0.4, -0.4 * (-1) ** index, 0.12)
        s.play(zap(500 + 260 * index, 1_400 + 420 * index, 0.1), beat, 0.22, 0.3, 0.1)
        s.push(beat, 0.4, 0.08)
    long = 1.25 * BEAT
    s.play(sucked(long, 160, 3_400), 20.25, 0.46, 0, 0.15)
    s.play(siren(long, 700, 2_500, 6, 20), 20.25, 0.27, 0, 0.15)
    for index in range(20):
        share = index / 20
        s.hit(crack(0.09), 20.25 + share * 1.25, 0.2 + 0.34 * share, 0.3 * np.sin(index * 2.1), 0.05)
        if index % 2 == 0:
            s.hit(kick(0.12), 20.25 + share * 1.25, 0.34 + 0.3 * share, 0, 0.0)
    s.wide(lambda: hey(0.3, 8, 4), 21.0, 0.36, 0.1)
    sound = s.sound()
    sound[-200:] *= np.linspace(1, 0, 200)[:, None]
    return sound


def breath():
    """Everybody fills the lungs."""
    seconds = 0.42 * BEAT
    t = clock(seconds) / seconds
    air = mouth(noise(seconds, 500, 7_000), "a") * 1.6 + noise(seconds, 2_500, 8_000) * 0.25
    note = gate(air * t ** 2.4, 0.03, 0.008)
    return np.stack([note, note], 1) * 0.16


# Eight bars: chord, root of the bass, tune in sixteenths (step, length, note).
HYMN = [
    ("A3 C#4 E4", "A1", [(0, 3, "A4"), (3, 3, "C#5"), (6, 4, "E5"), (10, 2, "E5"), (12, 4, "F#5")]),
    ("F#3 A3 C#4", "F#1", [(0, 3, "E5"), (3, 3, "C#5"), (6, 5, "A4"), (12, 2, "C#5"), (14, 2, "D5")]),
    ("F#3 A3 D4", "D2", [(0, 3, "F#5"), (3, 3, "F#5"), (6, 4, "A5"), (10, 2, "F#5"), (12, 4, "D5")]),
    ("G#3 B3 E4", "E1", [(0, 6, "E5"), (6, 4, "G#5"), (10, 6, "B5")]),
    ("A3 C#4 E4", "A1", [(0, 3, "A5"), (3, 3, "A5"), (6, 4, "E5"), (10, 2, "C#5"), (12, 4, "E5")]),
    ("F#3 A3 C#4", "F#1", [(0, 3, "F#5"), (3, 3, "E5"), (6, 5, "C#5"), (12, 2, "A4"), (14, 2, "B4")]),
    ("F3 A3 C4", "F1", [(0, 3, "C5"), (3, 3, "F5"), (6, 4, "A5"), (10, 6, "C6")]),
    ("G3 B3 D4", "G1", [(0, 3, "B5"), (3, 3, "G5"), (6, 2, "D5"), (8, 5, "B5")]),
]


def hymn():
    """The 32 beats that go round, with room at the end for what is still ringing."""
    s = Booth(ROUND + 5)
    for bar, (chord, root, line) in enumerate(HYMN):
        home = bar * 4
        baile(s, home, 0.92, fill=bar in (3, 7))
        notes = [midi(p) for p in chord.split()]
        for step, long in ((0, 2.6), (3, 2.6), (6, 3.4), (10, 1.6), (12, 3.0)):
            for index, p in enumerate(notes):
                s.play(lead_brass(p, long * STEP * BEAT, 1.8), home + step * STEP, 0.105, -0.6 + 0.6 * index, 0.14)
        for index, p in enumerate(notes):
            s.play(b.strings(p + 12, 3.9 * BEAT), home, 0.13, 0.5 - 0.5 * index, 0.3)
        for step, long, pitch in line:
            beat, seconds, p = home + step * STEP, long * STEP * BEAT * 0.95, midi(pitch)
            s.play(lead_brass(p, seconds, 3.0), beat, 0.36, 0.12, 0.22)
            s.play(lead_brass(p - 12, seconds, 2.0), beat, 0.2, -0.2, 0.18)
            s.wide(lambda: choir(p - 12, seconds, "o", 6), beat, 0.27, 0.28)
            if bar >= 4:
                s.play(b.whistle(p + 12, seconds), beat, 0.13, -0.35, 0.3)
        low = midi(root)
        following = midi(HYMN[(bar + 1) % 8][1])
        s.play(eight(low, 1.35 * BEAT), home, 0.6, 0, 0.0)
        s.play(eight(low, 0.5 * BEAT), home + 1.5, 0.5, 0, 0.0)
        s.play(eight(low, 0.48 * BEAT, dirty=4.5), home + 2, 0.55, 0, 0.0)
        s.play(eight(low + 12, 1.4 * BEAT, following, 0.45), home + 2.5, 0.52, 0, 0.0)
        # The cowbell answers in the holes, always inside the chord.
        for step, index, up in ((2, 0, 12), (5, 1, 12), (9, 2, 12), (11, 1, 12), (15, 2, 12)):
            s.play(cowbell(notes[index] + up, 0.22), home + step * STEP, 0.2, 0.45, 0.14)
        if bar % 2 == 1:
            s.wide(lambda: hey(0.4, 8), home + 3, 0.42, 0.22)
            s.wide(lambda: hey(0.3, 7, 2), home + 3.5, 0.3, 0.22)
        if bar in (0, 4):
            s.hit(slam(0.6), home, 0.62, 0, 0.12)
            s.play(glass(0.9, 30, 4_000, 11_000), home, 0.22, -0.4, 0.3)
    s.play(b.cuica("A4", "E5", 0.2), 15, 0.22, 0.6, 0.3)
    s.play(b.cuica("E5", "A5", 0.26), 15.5, 0.22, 0.6, 0.3)
    s.play(siren(1.9 * BEAT, 500, 1_700, 3, 8), 30, 0.15, -0.3, 0.25)
    s.play(b.rise(1.9 * BEAT), 30, 0.32, 0, 0.1)
    return s.sound()


def landing():
    """Only the first time: the biggest hit, the two that follow and the till."""
    s = Booth(8)
    s.hit(boom(2.4, 33, 260), 0, 1.35, 0, 0.14)
    s.hit(glass(1.8, 120, 2_400, 11_000, 0.5), 0, 0.75, 0.3, 0.3)
    s.hit(slam(0.8), 0, 0.9, 0, 0.14)
    s.wide(lambda: hey(0.7, 14, 3), 0, 0.75, 0.3)
    for beat, root, middle in ((0, "A3", 4), (1, "E4", None), (2, "A4", 4)):
        s.hit(slam(0.7), beat, 0.95, 0, 0.14)
        s.play(orchestra(root, 0.5, middle), beat, 0.6, 0, 0.2)
        s.hit(crack(0.2), beat, 0.5, 0, 0.1)
    s.hit(boom(1.0, 42, 240), 1, 0.8, -0.2, 0.1)
    s.hit(boom(1.2, 38, 280), 2, 0.95, 0.2, 0.1)
    s.play(till(), 4, 0.75, 0.25, 0.3)
    sound = s.sound()
    # All of it is over when the player comes back to beat 42.
    fade = int(1.2 * RATE)
    sound[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 1.5
    return sound


# As `band.SONG_CURVE`, with more floor: here the bass is half of the fun.
CURVE = ((30, -9), (70, -5.5), (180, -3), (400, 0), (1_500, 4), (4_000, 5.5), (9_000, 5), (16_000, 1.5))


def sz():
    """Beats 0 to 34 once, 34 to 66 and then the beginning of the round once more."""
    beats = ANTHEM + ROUND + AGAIN
    whole = np.zeros((int(round(beats * BEAT * RATE)), 2))

    def lay(sound, beat, level=1.0):
        first = int(round(beat * BEAT * RATE))
        sound = sound[: max(0, len(whole) - first)]
        whole[first: first + len(sound)] += sound * level

    lay(broken(), 0, 0.95)
    lay(lock(), 8, 0.62)
    lay(drop(), DROP, 1.0)
    round_ = hymn()
    first_time = landing()
    lay(round_, ANTHEM, 1.2)
    lay(first_time, ANTHEM, 0.9)
    lay(round_, ANTHEM + ROUND, 1.2)
    # The tone of the whole, without letting it ring into what must be silent.
    quiet = [(7.5, 8.0), (33.5, 34.0)]
    for side in range(2):
        whole[:, side] = b.tone(b.band(whole[:, side], 30, 16_500), CURVE)
    loud = whole[int(DROP * BEAT * RATE): int(30 * BEAT * RATE)]
    whole *= 10 ** (LOUDNESS / 20) / np.sqrt((loud ** 2).mean())
    whole = np.tanh(whole / CEILING) * CEILING
    for start, end in quiet:
        first, last = int(round(start * BEAT * RATE)), int(round(end * BEAT * RATE))
        whole[first: last - 24] = 0.0
        whole[last - 24: last] *= np.linspace(0, 1, 24)[:, None]
    air = breath()
    first = int(round(33.54 * BEAT * RATE))
    whole[first: first + len(air)] += air
    return whole


LOUDNESS, CEILING = -13.5, 0.84
