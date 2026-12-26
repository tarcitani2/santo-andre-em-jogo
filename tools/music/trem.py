"""The song of the Christmas train: the lights go out, a lamp comes on in the dark and "Jingle
Bells" (James Pierpont, 1857, public domain) goes around the board as a baile funk.

Same tempo and instruments of `baile`. Everything is counted in beats of 60/130 s, because the
show in client/scripts/train reads the same table:

     0, 1, 2, 3   one light less each time    8 to 24     the lap, with the tune
     4            the lamp                    24 to 27.5  it leaves the ground
     5 to 7.5     the engine wakes up         27.5 to 28  nothing
     7.75 to 8    nothing                     28          the lights are back
"""

import baile as f
import band as b
from baile import BEAT, STEP, Booth
from band import np, RATE, clock, gate, hz, midi, noise

LENGTH, TAIL = 32, 2.6
# One bar of the tune for each two beats: step in eighths of a beat, length, note.
CHORUS = [
    [(0, 4, "E5"), (4, 4, "E5"), (8, 8, "E5")],
    [(0, 4, "E5"), (4, 4, "E5"), (8, 8, "E5")],
    [(0, 4, "E5"), (4, 4, "G5"), (8, 6, "C5"), (14, 2, "D5")],
    [(0, 16, "E5")],
    [(0, 4, "F5"), (4, 4, "F5"), (8, 6, "F5"), (14, 2, "F5")],
    [(0, 4, "F5"), (4, 4, "E5"), (8, 4, "E5"), (12, 2, "E5"), (14, 2, "E5")],
    [(0, 4, "E5"), (4, 4, "D5"), (8, 4, "D5"), (12, 4, "E5")],
    [(0, 8, "D5"), (8, 8, "G5")],
]
ENDING = [
    [(0, 4, "F5"), (4, 4, "F5"), (8, 6, "F5"), (14, 2, "F5")],
    [(0, 4, "F5"), (4, 4, "E5"), (8, 4, "E5"), (12, 2, "E5"), (14, 2, "E5")],
    [(0, 4, "G5"), (4, 4, "G5"), (8, 4, "F5"), (12, 4, "D5")],
    [(0, 16, "C5")],
]
CHORDS = ["C3 E3 G3", "C3 E3 G3", "C3 E3 G3", "C3 E3 G3", "F3 A3 C4", "C3 E3 G3", "D3 F#3 A3", "G3 B3 D4"]
ROOTS = ["C2", "C2", "C2", "C2", "F1", "C2", "D2", "G1"]


def horn(seconds, level=1.0, high=1.0):
    """The electric horn: three trumpets of compressed air, all at once and a little out of tune."""
    t = clock(seconds)
    note = np.zeros(len(t))
    for pipe, loud in ((311, 1.0), (370, 0.9), (466, 0.8), (622, 0.25)):
        bend = high * (1 - 0.05 * np.exp(-t / 0.025) - 0.03 * np.clip((t - seconds + 0.12) / 0.12, 0, 1))
        turn = f.at_phase(pipe * bend)
        note += loud * sum(np.sin(k * turn + 0.4 * k) / k ** 1.05 for k in range(1, 8))
    return gate(f.dirt(note * 0.3 + noise(seconds, 900, 5_000) * 0.1, 1.5) * 0.6 * level, 0.02, 0.1)


def joint(seconds=0.2, heavy=1.0):
    """Two wheels over a gap of the rail: tac-tac."""
    t = clock(seconds)
    whole = np.zeros(len(t))
    for start, loud in ((0.0, 1.0), (0.062, 0.8)):
        since = np.clip(t - start, 0, None)
        body = np.sin(2 * np.pi * 145 * since) * np.exp(-34 * since) + noise(seconds, 900, 6_000) * np.exp(-75 * since) * 0.8
        whole += np.where(t >= start, body, 0) * loud
    return gate(whole * heavy, 0.001, 0.03)


def motor(seconds, low=1.0):
    """The motors of the city train singing a scale while they take the weight."""
    t = clock(seconds)
    steps = np.array([262, 294, 330, 349, 392, 440, 494, 523]) * low
    place = np.clip((t / seconds * len(steps)).astype(int), 0, len(steps) - 1)
    turn = f.at_phase(steps[place] * (1 + 0.003 * np.sin(2 * np.pi * 11 * t)))
    song = np.sin(turn) + 0.5 * np.sin(2 * turn) + 0.35 * np.sin(5 * turn)
    return gate(b.band(song, 200, 4_000) * 0.4 * (0.35 + 0.65 * t / seconds), 0.05, 0.12)


def station():
    """Din-don: somebody is about to speak."""
    size = int(1.5 * RATE)
    whole = np.zeros(size)
    for at, pitch in ((0.0, "E6"), (0.42, "C6")):
        note = b.bell(pitch, 1.0, 2.0, 1.2, 3.0)
        first = int(at * RATE)
        whole[first: first + len(note)] += note[: size - first]
    return whole


def sleigh(seconds=0.22):
    """A handful of small bells shaken at once."""
    t = clock(seconds)
    bells = sum(np.sin(2 * np.pi * k * t + k) * np.exp(-t * fade) for k, fade in ((4_310, 16), (5_170, 18), (6_240, 22), (7_480, 26), (8_900, 30)))
    return gate(bells * 0.16 + noise(seconds, 6_500, 13_000) * np.exp(-34 * t) * 0.7, 0.002, 0.04)


def wind(seconds):
    t = clock(seconds)
    air = noise(seconds, 180, 700) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.31 * t)) + noise(seconds, 700, 1_500) * (0.35 + 0.35 * np.sin(2 * np.pi * 0.47 * t + 1))
    return gate(air * 1.5, 0.8, 0.5)


def ho(pitch, seconds=0.36):
    """Somebody large laughs."""
    raw = f.throats([midi(pitch)] * 5, seconds, lambda x: 1.06 - 0.16 * x / seconds, 0.05)
    t = clock(seconds)
    return gate(f.dirt(f.fit(f.mouth(raw, "o")) * np.minimum(1, t / 0.02) * np.exp(-3.4 * t / seconds), 1.5) * 0.9, 0.004, 0.08)


def dying(seconds=0.5, from_=880.0):
    """The current goes away."""
    t = clock(seconds)
    turn = f.at_phase(from_ * np.exp(-5.2 * t))
    return gate((np.sin(turn) + 0.4 * np.sin(3 * turn)) * np.exp(-4 * t) * 0.5, 0.002, 0.06)


def dark(s):
    s.play(wind(9 * BEAT), 0, 0.5, 0, 0.2)
    for beat in range(4):
        s.hit(f.clack(0.6), beat, 0.85, -0.5 + 0.33 * beat, 0.35)
        s.play(dying(0.55, 990 - 150 * beat), beat + 0.05, 0.42, 0.5 - 0.33 * beat, 0.35)
    # Far away, and then not so far.
    s.play(b.band(horn(1.25 * BEAT, 1.0, 0.97), 300, 1_600), 2.55, 0.16, -0.7, 0.9)
    s.hit(f.slam(0.7), 4, 0.95, 0, 0.3)
    s.play(f.drone(3.6 * BEAT, "C2"), 4, 0.75, 0, 0.1)
    at, gap = 5.0, 0.5
    while at < 7.5:
        s.hit(joint(0.24, 0.7 + 0.12 * (at - 5)), at, 0.75, 0.2, 0.18)
        at += gap
        gap = max(0.125, gap * 0.82)
    for index in range(6):
        s.hit(sleigh(), 6 + index * 0.25, 0.2 + 0.05 * index, 0.5 - 0.2 * index, 0.2)
    s.play(b.rise(2.4 * BEAT), 5.2, 0.4, 0, 0.1)
    s.play(motor(2.6 * BEAT), 5.0, 0.34, -0.1, 0.2)
    s.play(horn(1.0 * BEAT, 1.0), 6.75, 0.62, 0.1, 0.35)


def groove(s, home, bars, tune, step_up=0):
    """The baile under it, and the tune once in brass, once in cowbell and once in bells."""
    for bar in range(bars):
        beat = home + bar * 2
        if bar % 2 == 0:
            f.baile(s, beat, 0.95, fill=bar == bars - 2)
        chord = [midi(p) + step_up for p in CHORDS[bar % 8].split()]
        root = midi(ROOTS[bar % 8]) + step_up
        s.play(f.eight(root, 0.7 * BEAT, dirty=3.8), beat, 0.55, 0, 0.0)
        s.play(f.eight(root + 12, 0.6 * BEAT, dirty=3.4), beat + 0.75, 0.4, 0, 0.0)
        s.play(f.eight(root, 0.6 * BEAT, dirty=4.2), beat + 1.25, 0.5, 0, 0.0)
        for hit in (0.5, 1.5):
            for index, p in enumerate(chord):
                s.play(f.lead_brass(p + 12, 0.2, 1.8), beat + hit, 0.1, -0.6 + 0.6 * index, 0.16)
        for quarter in range(8):
            s.hit(joint(0.12, 0.6), beat + quarter * 0.25, 0.3 if quarter % 4 else 0.5, 0.3 - 0.6 * (quarter % 2), 0.05)
            s.hit(sleigh(), beat + quarter * 0.25, 0.34 if quarter % 2 == 0 else 0.2, 0.6 - 0.15 * quarter, 0.12)
        for step, long, pitch in tune[bar]:
            when, seconds, p = beat + step / 8, long / 8 * BEAT * 0.96, midi(pitch) + step_up
            s.play(f.lead_brass(p, seconds, 3.2), when, 0.4, 0.1, 0.2)
            s.play(f.lead_brass(p - 12, seconds, 2.0), when, 0.2, -0.25, 0.16)
            s.play(f.cowbell(p, min(0.32, seconds + 0.08)), when, 0.42, -0.1, 0.14)
            s.play(b.bell(p + 12, 0.6, 2.76, 1.8, 5.0), when, 0.3, 0.45, 0.3)
        if bar % 4 == 3:
            s.wide(lambda: f.hey(0.36, 9), beat + 1, 0.5, 0.2)
            s.wide(lambda: f.hey(0.28, 8, 3), beat + 1.5, 0.36, 0.2)


def arrives():
    s = Booth(LENGTH + TAIL / BEAT)
    dark(s)
    # The lap.
    s.hit(f.boom(1.4, 36, 220), 8, 1.1, 0, 0.12)
    s.hit(f.crack(0.2), 8, 0.6, 0, 0.1)
    groove(s, 8, 8, CHORUS)
    s.play(station(), 12.25, 0.5, 0.35, 0.35)
    s.play(horn(0.8 * BEAT, 0.8, 1.06), 15.1, 0.3, -0.5, 0.4)
    for beat in (12, 16, 20):
        s.hit(f.slam(0.5), beat, 0.55, 0, 0.12)
    # It lets go of the ground: the tune finishes by itself and everything goes up.
    groove(s, 24, 1, ENDING[2:3])
    s.hit(f.boom(1.2, 38, 240), 24, 1.0, 0, 0.12)
    for up, pan in ((0, -0.5), (4, 0.5), (7, 0.0), (12, 0.0)):
        s.play(f.lead_brass(midi("C4") + up, 1.45 * BEAT, 2.6), 26, 0.22, pan, 0.2)
    s.play(f.siren(1.55 * BEAT, 420, 1_900, 3, 10), 26, 0.3, 0.3, 0.2)
    s.play(f.sucked(1.5 * BEAT), 26, 0.5, 0, 0.05)
    s.play(horn(1.4 * BEAT, 1.0, 1.12), 26.1, 0.5, -0.2, 0.3)
    for index in range(12):
        s.hit(joint(0.1, 0.7), 26 + index * 0.125, 0.3 + 0.03 * index, 0.4 - 0.07 * index, 0.05)
    # The lights are back.
    s.hit(f.boom(2.2, 33, 260), 28, 1.3, 0, 0.16)
    s.hit(f.glass(1.6, 110, 3_000, 12_000, 0.55), 28, 0.6, 0.2, 0.3)
    s.hit(f.slam(0.7), 28, 0.85, 0, 0.12)
    s.play(f.orchestra("C4", 0.8, 4), 28, 0.62, 0, 0.3)
    for index, pitch in enumerate("C6 E6 G6 C7 G6 C7 E7 G7".split()):
        s.play(b.bell(pitch, 1.2, 2.76, 1.6, 3.2), 28 + index * 0.125, 0.34, -0.7 + 0.2 * index, 0.45)
    for index, pitch in enumerate(("E2", "D2", "C2")):
        s.wide(lambda: ho(pitch, 0.42), 29 + index * 0.75, 0.8, 0.3)
    for index in range(14):
        s.hit(sleigh(), 28.5 + index * 0.25, 0.3 * (1 - index / 15), 0.5 * (-1) ** index, 0.2)
    for step, pitch in enumerate("E5 E5 E5".split()):
        s.play(b.bell(midi(pitch) + 12, 1.4, 2.76, 1.4, 2.6), 31.25 + step * 0.5, 0.3, 0.4 - 0.4 * step, 0.5)
    return finish(s, [(7.75, 8.0), (27.56, 28.0)], (8, 24))


def leaves():
    """Ten beats: it comes back running, takes the rest and is gone."""
    s = Booth(10 + 1.6 / BEAT)
    s.play(horn(0.95 * BEAT, 1.0, 1.05), 0, 0.6, -0.4, 0.3)
    for index in range(4):
        s.hit(joint(0.14, 0.8), index * 0.25, 0.4 + 0.1 * index, 0, 0.1)
    s.hit(f.boom(1.0, 38, 220), 1, 0.8, 0, 0.1)
    groove(s, 1, 4, ENDING, 2)
    whole = horn(1.5 * BEAT, 1.0, 1.0)
    # It goes away: lower, and further.
    far = np.linspace(1, 0.05, len(whole)) ** 1.4
    s.play(whole * far, 8.2, 0.55, 0.6, 0.6)
    for index in range(8):
        s.hit(sleigh(), 9 + index * 0.25, 0.26 * (1 - index / 9), 0.6, 0.35)
    return finish(s, [], (1, 9))


def finish(s, quiet, loud_part):
    whole = s.sound()
    for side in range(2):
        whole[:, side] = b.tone(b.band(whole[:, side], 30, 16_500), f.CURVE)
    loud = whole[int(loud_part[0] * BEAT * RATE): int(loud_part[1] * BEAT * RATE)]
    whole *= 10 ** (f.LOUDNESS / 20) / np.sqrt((loud ** 2).mean())
    whole = np.tanh(whole / f.CEILING) * f.CEILING
    for start, end in quiet:
        first, last = int(round(start * BEAT * RATE)), int(round(end * BEAT * RATE))
        whole[first - 240: first] *= np.linspace(1, 0, 240)[:, None]
        whole[first: last - 24] = 0.0
        whole[last - 24: last] *= np.linspace(0, 1, 24)[:, None]
    fade = int(1.3 * RATE)
    whole[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 1.5
    return whole


# --- Effects of the board, in one channel ---

def present():
    """The paper is torn, the lid jumps and something shines inside."""
    size = int(1.0 * RATE)
    whole = np.zeros(size)

    def lay(note, at, level):
        first = int(at * RATE)
        whole[first: first + len(note)] += note[: size - first] * level

    lay(f.tear(0.3), 0, 0.9)
    lay(b.cuica("C4", "G4", 0.14), 0.16, 0.5)
    lay(f.kick(0.2), 0.3, 0.5)
    for index, pitch in enumerate("G5 C6 E6 G6 C7".split()):
        lay(b.bell(pitch, 0.6, 2.76, 1.6, 6.0), 0.31 + index * 0.05, 0.55)
    lay(sleigh(0.3), 0.32, 0.5)
    return gate(whole / (np.abs(whole).max() + 1e-9) * 0.8, 0.001, 0.1)


def landed():
    """A box falls on the board."""
    t = clock(0.3)
    box = np.sin(f.at_phase(105 + 120 * np.exp(-t / 0.012))) * np.exp(-20 * t) + noise(0.3, 400, 3_500) * np.exp(-70 * t) * 0.7
    ring = sleigh(0.24)
    box[int(0.03 * RATE): int(0.03 * RATE) + len(ring)] += ring[: len(box) - int(0.03 * RATE)] * 0.6
    return gate(box / np.abs(box).max() * 0.7, 0.0008, 0.05)
