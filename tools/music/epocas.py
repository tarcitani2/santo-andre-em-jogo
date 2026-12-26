"""One arrangement of the theme for each holiday, and none is another one with a bell on top: each has
the rhythm, the instruments and a tune of its own, and meets the theme of the game somewhere.

Quoted, all in the public domain: "Jingle Bells" (Pierpont, 1857), "Auld Lang Syne" (traditional,
1788) and the tune of "Good Morning to All" (M. J. Hill, 1893). Everything else was written here.

The bars and the tempo of each one are repeated in client/scripts/audio/music.gd. A waltz counts
there as three quarters of its bars."""

import baile as f
import band as b
import trem
from band import clock, gate, hz, midi, noise, np
from songs import AGOGO, ANSWER, BRIDGE, CHORDS, RIFF, SHAKER, TAMBORIM, THEME, Score

CHORDS.update({
    "Am": ("A3 C4 E4 A4", "A1"), "Dm": ("A3 D4 F4 A4", "D2"), "E7": ("G#3 B3 D4 E4", "E1"), "C": ("G3 C4 E4 G4", "C2"), "F": ("A3 C4 F4 A4", "F1"),
    "G": ("G3 B3 D4 G4", "G1"), "G7": ("G3 B3 D4 F4", "G1"), "D7": ("F#3 A3 C4 D4", "D2"), "Em": ("G3 B3 E4 G4", "E1"), "A7": ("G3 C#4 E4 A4", "A1"), "B7": ("A3 B3 D#4 F#4", "B1"),
})


# --- Instruments that only a holiday needs ---

def accordion(pitch, seconds, push=1.0):
    """Two reeds that beat against each other, and the bellows behind."""
    f0, t = hz(pitch), clock(seconds)
    note = np.zeros_like(t)
    for cents, lag in ((-7, 0.0), (8, 1.3)):
        turn = 2 * np.pi * f0 * 2 ** (cents / 1200) * t + lag
        note += sum(np.sin(k * turn) / k ** (1.0 if k % 2 else 1.35) for k in range(1, 14) if k * f0 < 11_000)
    bellows = (1 - np.exp(-t / 0.02)) * (0.9 + 0.1 * np.sin(2 * np.pi * 5.5 * t))
    return gate(np.tanh(note * 0.6 * push) * bellows * 0.42, 0.008, 0.04)


def flute(pitch, seconds):
    f0, t = hz(pitch), clock(seconds)
    turn = 2 * np.pi * np.cumsum(f0 * (1 + 0.005 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t * 5 - 0.6, 0, 1))) / b.RATE
    air = noise(seconds, f0 * 0.9, min(f0 * 4, 12_000)) * (0.10 + 0.5 * np.exp(-t / 0.02))
    return gate((np.sin(turn) + 0.32 * np.sin(2 * turn) + 0.12 * np.sin(3 * turn) + air) * 0.36, 0.018, 0.06)


def clarinet(pitch, seconds):
    f0, t = hz(pitch), clock(seconds)
    turn = 2 * np.pi * np.cumsum(f0 * (1 + 0.004 * np.sin(2 * np.pi * 4.8 * t) * np.clip(t * 4 - 0.6, 0, 1))) / b.RATE
    note = sum(np.sin(k * turn) / k ** 1.25 for k in range(1, 16, 2) if k * f0 < 10_000) + 0.08 * np.sin(2 * turn)
    return gate(note * (1 - np.exp(-t / 0.018)) * 0.34, 0.012, 0.05)


def organ(pitch, seconds):
    f0, t = hz(pitch), clock(seconds)
    pipes = ((0.5, 0.5), (1, 1.0), (2, 0.6), (3, 0.3), (4, 0.28), (6, 0.12), (8, 0.1))
    return gate(sum(np.sin(2 * np.pi * f0 * part * t + part) * level for part, level in pipes) * 0.2, 0.05, 0.16)


def music_box(pitch, seconds=0.9):
    f0, t = hz(pitch), clock(max(seconds, 0.7))
    note = np.sin(2 * np.pi * f0 * t) * np.exp(-4.5 * t) + 0.35 * np.sin(2 * np.pi * 3.01 * f0 * t) * np.exp(-9 * t) + 0.12 * np.sin(2 * np.pi * 6.2 * f0 * t) * np.exp(-26 * t)
    return gate(note * 0.5, 0.0008, 0.08)


def viola(pitch, seconds):
    """The country guitar: every string has a twin an octave above, a hair later."""
    low, high = b.guitar(pitch, seconds, 0.996), b.guitar(b.midi(pitch) + 12 if isinstance(pitch, str) else pitch + 12, seconds, 0.994)
    late = 260
    low[late:] += high[:-late] * 0.6
    return low * 0.8


def pizzicato(pitch, seconds=0.22):
    return b.guitar(pitch, 0.24, 0.93)


def tuba(pitch, seconds):
    return b.brass(pitch, seconds, 0.5) * 1.2


def church_bell(pitch="A3", seconds=5.0):
    f0, t = hz(pitch), clock(seconds)
    parts = ((0.5, 0.6, 0.5), (1, 1.0, 0.8), (1.19, 0.7, 1.1), (1.5, 0.45, 1.5), (2, 0.7, 1.3), (2.51, 0.3, 2.4), (3.01, 0.25, 3.2), (4.17, 0.18, 5.0), (5.43, 0.1, 8.0))
    return gate(sum(np.sin(2 * np.pi * f0 * part * t + part) * level * np.exp(-fade * t) for part, level, fade in parts) * 0.3 + noise(seconds, 800, 4_000) * np.exp(-70 * t) * 0.3, 0.001, 0.3)


def triangle(is_open=False):
    seconds = 0.4 if is_open else 0.07
    t = clock(seconds)
    ring = sum(np.sin(2 * np.pi * part * t + part) * level for part, level in ((3_890, 1), (5_730, 0.7), (7_910, 0.5), (10_300, 0.3)))
    return gate(ring * np.exp(-(8 if is_open else 60) * t) * 0.3, 0.0006, 0.03)


def zabumba(is_low=True):
    if is_low:
        return b.surdo(64, 0.42, 9)
    t = clock(0.08)
    return gate(noise(0.08, 1_200, 6_000) * np.exp(-85 * t) * 1.3 + np.sin(2 * np.pi * 330 * t) * np.exp(-70 * t) * 0.5, 0.0006, 0.02)


def berimbau(pitch, seconds=0.5, buzz=0.0):
    """A steel wire on a gourd. The stone almost touching it makes it buzz."""
    f0, t = hz(pitch), clock(seconds)
    note = sum(np.sin(2 * np.pi * k * f0 * (1 + 0.0004 * k * k) * t) * np.exp(-t * (3.0 + 1.1 * k)) / k ** 0.75 for k in range(1, 18))
    wah = 1 + 0.35 * np.sin(2 * np.pi * 2.4 * t)
    note = note * wah + buzz * b.band(np.sign(np.sin(2 * np.pi * f0 * t)), 900, 5_000) * np.exp(-16 * t)
    return gate(np.tanh(note * 0.7) * 0.5 + noise(seconds, 2_000, 8_000) * np.exp(-140 * t) * 0.35, 0.0008, 0.05)


def anvil(high=1.0):
    return f.metal(0.7, [part * high for part in (1_240, 2_010, 3_370, 4_890, 7_120)], (9, 12, 17, 24, 34), 0.35)


def steam(seconds=0.5):
    t = clock(seconds)
    return gate(noise(seconds, 2_500, 12_000) * np.exp(-6 * t) * 0.9, 0.02, 0.1)


def factory(seconds):
    """The whistle that says when it starts and when it is over."""
    t = clock(seconds)
    bend = 1 - 0.18 * np.exp(-t / 0.09) - 0.12 * np.clip((t - seconds + 0.25) / 0.25, 0, 1)
    note = sum(np.sin(f.at_phase(pipe * bend)) + 0.4 * np.sin(2 * f.at_phase(pipe * bend)) for pipe in (440, 523, 659))
    return gate(note * 0.16 + noise(seconds, 1_500, 7_000) * 0.12, 0.05, 0.2)


def drill(seconds=0.1):
    """The tight drum of a parade."""
    t = clock(seconds)
    return gate(noise(seconds, 1_800, 9_500) * np.exp(-38 * t) * 1.2 + np.sin(2 * np.pi * 240 * t) * np.exp(-50 * t) * 0.4, 0.0008, 0.02)


def roll(seconds):
    t = clock(seconds)
    return gate(noise(seconds, 1_800, 9_000) * (0.55 + 0.45 * np.sin(2 * np.pi * 27 * t)) * (0.35 + 0.65 * t / seconds) * 0.7, 0.01, 0.02)


def cymbal(seconds=1.4):
    t = clock(seconds)
    return gate(noise(seconds, 4_500, 15_000) * np.exp(-3.4 * t) * 0.9, 0.002, 0.2)


def apito(seconds):
    """The whistle of whoever leads the drums."""
    t = clock(seconds)
    turn = f.at_phase(2_350 + 120 * np.sin(2 * np.pi * 34 * t))
    return gate((np.sin(turn) + 0.2 * noise(seconds, 2_000, 6_000)) * 0.4, 0.006, 0.03)


def firework(seconds=2.2):
    """Goes up whistling, opens and crackles."""
    size = int(seconds * b.RATE)
    whole = np.zeros(size)
    t = clock(0.7)
    up = np.sin(f.at_phase(900 + 1_900 * (t / 0.7) ** 0.7)) * (t / 0.7) * 0.18
    whole[:len(up)] += gate(up, 0.02, 0.02)
    first = len(up)
    burst = f.boom(1.1, 48, 190) * 0.6
    whole[first: first + len(burst)] += burst[: size - first]
    for _ in range(46):
        at = first + int(abs(b.rng.normal(0.28, 0.3)) * b.RATE)
        x = clock(0.03)
        snap = noise(0.03, 3_000, 13_000) * np.exp(-190 * x) * b.rng.uniform(0.2, 0.7)
        if at + len(snap) < size:
            whole[at: at + len(snap)] += snap
    return whole


def children(pitch, seconds):
    return f.choir((midi(pitch) if isinstance(pitch, str) else pitch), seconds, "a", 9)


def voices(pitch, seconds):
    return f.choir(pitch, seconds, "o", 9)


class Waltz(Score):
    """Three beats in a bar: twelve sixteenths."""

    WIDE = 12

    def __init__(self, tempo, bars, lazy=1.0, seed=7):
        super().__init__(tempo, bars, lazy, seed)
        self.tape = b.Tape(bars * self.WIDE * self.step)

    def when(self, bar, step):
        return (bar * self.WIDE + step) * self.step + abs(self.hand.normal(0, 0.0025))


def pad(s, bar, chord, bars=1, level=0.1, voice=b.strings, up=12, wide=16):
    for index, pitch in enumerate(CHORDS[chord][0].split()):
        s.play(voice(midi(pitch) + up, bars * wide * s.step), bar, 0, level, -0.4 + 0.25 * index, 0.4)


def oom(s, bar, chord, level, beats=(0, 8), pah=(4, 12), voice=tuba, hand=None, long=1.8):
    """The low one walks and the others answer."""
    root = midi(CHORDS[chord][1]) + 12
    for index, step in enumerate(beats):
        s.play(voice(root + (0 if index % 2 == 0 else -5), long * s.step * 1.4), bar, step, level, 0, 0.06)
    for step in pah:
        for index, pitch in enumerate(CHORDS[chord][0].split()[1:]):
            s.play((hand or b.brass)(midi(pitch) + 12, long * s.step * 0.8), bar, step, level * 0.36, -0.4 + 0.35 * index, 0.15)


# --- The holidays ---

JINGLE = trem.CHORUS
JINGLE_CHORDS = ["C", "C", "C", "C", "F", "C", "D7", "G7"]


def natal():
    """Samba under the tree: a music box starts it, the band arrives and it ends in Jingle Bells."""
    s = Score(108, 24, 1.1, seed=101)
    chords = RIFF + RIFF + JINGLE_CHORDS
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        s.beat(bar, "9.6.8.6.9.6.8.6." if part else "8...7...8...7...", trem.sleigh, 0.34, 0.3, 0.2)
        s.low(bar, chord, chords[(bar + 1) % 24], 0.85, "bossa" if part == 0 else "funk")
        s.comp(bar, chord, ((0, 6), (8, 6)) if part == 0 else ((0, 3), (6, 2), (10, 4)), 0.7)
        if part:
            s.drums(bar)
            s.beat(bar, SHAKER, b.shaker, 0.08, 0.4)
            s.beat(bar, "....8.......8..5", b.snare, 0.17)
            s.chops(bar, chord, "..7...7...7...7.", 0.6)
        if part == 0:
            s.sing(bar, THEME[inside], music_box, 0.42, 0.1, 0.45, 12, 1.6)
            s.sing(bar, THEME[inside], music_box, 0.2, -0.3, 0.45, 0, 1.6)
            pad(s, bar, chord, 1, 0.09)
        if part == 1:
            s.sing(bar, THEME[inside], b.brass, 0.42, 0.1)
            s.sing(bar, THEME[inside], lambda p, d: b.bell(p, d + 0.5, 3.5, 1.2, 5.0), 0.16, 0.4, 0.4, 12)
            pad(s, bar, chord, 1, 0.13, voices, 0)
        if part == 2:
            s.sing(bar, JINGLE[inside], b.brass, 0.42, 0.1)
            s.sing(bar, JINGLE[inside], b.whistle, 0.2, -0.2, 0.35, 12)
            s.sing(bar, JINGLE[inside], lambda p, d: b.bell(p, d + 0.5, 3.5, 1.2, 5.0), 0.2, 0.45, 0.4, 12)
            s.beat(bar, TAMBORIM, b.tamborim, 0.1, 0.55)
        if inside == 0:
            s.play(church_bell("C4", 3.5), bar, 0, 0.16, -0.5, 0.5)
        if inside == 7:
            for index, pitch in enumerate("E6 G6 A6 C7 E7".split()):
                s.play(b.bell(pitch, 0.9, 3.5, 1.0, 5.0), bar, 11 + index, 0.12, -0.4 + 0.2 * index, 0.5)
    return s.tape.master(-18.0, curve=b.SONG_CURVE)


AULD = [
    [(0, 6, "C5"), (6, 2, "C5"), (8, 4, "C5"), (12, 4, "E5")], [(0, 6, "D5"), (6, 2, "C5"), (8, 4, "D5"), (12, 4, "E5")],
    [(0, 6, "C5"), (6, 2, "C5"), (8, 4, "E5"), (12, 4, "G5")], [(0, 12, "A5"), (12, 4, "A5")],
    [(0, 6, "G5"), (6, 2, "E5"), (8, 4, "E5"), (12, 4, "C5")], [(0, 6, "D5"), (6, 2, "C5"), (8, 4, "D5"), (12, 4, "E5")],
    [(0, 6, "C5"), (6, 2, "A4"), (8, 4, "A4"), (12, 4, "G4")], [(0, 12, "C5")],
]
AULD_CHORDS = ["C", "G7", "C", "F", "C", "G7", "F", "C"]


def ano_novo():
    """The dance floor at midnight: four on the floor, disco strings, fireworks and a clock."""
    s = Score(124, 32, 0.4, seed=102)
    chords = RIFF + AULD_CHORDS + BRIDGE + RIFF
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        is_last = bar == 31
        for step in (0, 4, 8, 12):
            s.play(f.kick(), bar, step, 0.0 if is_last else 0.55, 0, 0.04)
            s.play(b.shaker(0.12, 24.0), bar, step + 2, 0.24, 0.3, 0.1)
        s.beat(bar, "7474747474747474", f.hat, 0.09, -0.3)
        s.beat(bar, "....9.......9..." if inside < 7 else "....9.......9.79", f.clap, 0.24, 0.1, 0.2)
        s.low(bar, chord, chords[(bar + 1) % 32], 0.95, "pump")
        s.chops(bar, chord, "7.72.77.7.72.77.", 0.7)
        if part != 1:
            top = CHORDS[chord][0].split()
            for step, index in ((0, 3), (3, 2), (6, 3), (8, 2), (11, 3), (14, 1)):
                s.play(b.strings(midi(top[index]) + 24, 2.2 * s.step), bar, step, 0.17, 0.35, 0.35)
        if part == 0:
            s.sing(bar, THEME[inside], b.brass, 0.42, 0.1)
        if part == 1:
            s.sing(bar, AULD[inside], b.brass, 0.34, 0.15, 0.3, 0)
            s.sing(bar, AULD[inside], voices, 0.34, -0.1, 0.45, 0, 1.0)
            pad(s, bar, chord, 1, 0.12)
            if inside == 0:
                s.sing(bar - 1, [(12, 4, "G4")], b.brass, 0.34, 0.15)
        if part == 2:
            s.sing(bar, ANSWER[inside], b.whistle, 0.3, -0.1, 0.35)
            s.sing(bar, ANSWER[inside], b.vibes, 0.18, 0.3, 0.35, 0, 1.3)
            s.beat(bar, TAMBORIM, b.tamborim, 0.11, 0.5)
        if part == 3 and not is_last:
            s.sing(bar, THEME[inside], b.brass, 0.42, 0.1)
            s.sing(bar, THEME[inside], b.whistle, 0.16, -0.2, 0.35, 12)
            s.stab(bar, 14, chord, 1.6, 0.5)
        if bar in (0, 8, 12, 24, 27):
            s.play(cymbal(), bar, 0, 0.3, 0.1, 0.3)
        if bar in (7, 11, 13, 23, 25, 28):
            s.play(firework(), bar, 10, 0.3, 0.6 if bar % 2 else -0.6, 0.5)
        if is_last:
            # Eight seconds left would be too long, so the clock runs.
            for tick in range(8):
                s.play(b.bell("E6" if tick < 7 else "A6", 0.3, 2.0, 1.4, 11.0), bar, tick * 2, 0.24 + 0.03 * tick, 0, 0.35)
            s.play(b.rise(16 * s.step, 400, 9_000), bar, 0, 0.34, 0, 0.3)
    return s.tape.master(-17.5, curve=b.SONG_CURVE)


FREVO = [
    [(0, 2, "A5"), (2, 2, "C6"), (4, 2, "B5"), (6, 2, "A5"), (8, 2, "G#5"), (10, 2, "A5"), (12, 4, "E5")],
    [(0, 2, "B5"), (2, 2, "D6"), (4, 2, "C6"), (6, 2, "B5"), (8, 2, "A#5"), (10, 2, "B5"), (12, 4, "G#5")],
    [(0, 2, "C6"), (2, 2, "E6"), (4, 2, "D6"), (6, 2, "C6"), (8, 2, "B5"), (10, 2, "A5"), (12, 2, "B5"), (14, 2, "C6")],
    [(0, 2, "D6"), (2, 2, "C6"), (4, 2, "B5"), (6, 2, "A5"), (8, 4, "G#5"), (12, 4, "E5")],
    [(0, 2, "F5"), (2, 2, "A5"), (4, 2, "D6"), (6, 2, "A5"), (8, 2, "F6"), (10, 2, "E6"), (12, 4, "D6")],
    [(0, 2, "E5"), (2, 2, "A5"), (4, 2, "C6"), (6, 2, "A5"), (8, 2, "E6"), (10, 2, "D6"), (12, 4, "C6")],
    [(0, 2, "B5"), (2, 2, "G#5"), (4, 2, "B5"), (6, 2, "D6"), (8, 2, "C6"), (10, 2, "B5"), (12, 2, "A5"), (14, 2, "G#5")],
    [(0, 4, "A5"), (4, 2, "E5"), (6, 2, "A5"), (8, 6, "A5")],
]
FREVO_CHORDS = ["Am", "E7", "Am", "E7", "Dm", "Am", "E7", "Am"]


def carnaval():
    """A frevo down the hill: tuba, tight drums, brass that runs and a crowd that sings the answer."""
    s = Score(140, 32, 0.5, seed=103)
    chords = FREVO_CHORDS + RIFF + FREVO_CHORDS + BRIDGE
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        for step, tone, hard in ((0, 74, 0.5), (4, 55, 1.0), (8, 74, 0.5), (12, 55, 1.0)):
            s.play(b.surdo(tone, 0.4, 9), bar, step, 0.6 * hard, 0, 0.05)
        s.beat(bar, "5.35.35.5.35.357" if inside < 7 else "5.35.35.57575757", drill, 0.2, 0.2)
        s.beat(bar, "8.5.8.5.8.5.8.5.", b.pandeiro, 0.13, -0.45)
        oom(s, bar, chord, 0.42, pah=(2, 6, 10, 14), long=1.5)
        if part in (0, 2):
            s.sing(bar, FREVO[inside], b.brass, 0.40, 0.12, 0.2, 0, 0.8)
            s.sing(bar, FREVO[inside], clarinet, 0.2, -0.3, 0.2, 12 if part == 2 else 0, 0.8)
            if part == 2:
                s.sing(bar, FREVO[inside], b.brass, 0.2, -0.4, 0.2, -12, 0.8)
            if inside in (1, 3, 6):
                s.stab(bar, 14, chord, 1.2, 0.5)
        if part == 1:
            s.sing(bar, THEME[inside], b.brass, 0.42, 0.1, 0.2)
            s.sing(bar, THEME[inside], b.brass, 0.18, -0.35, 0.2, -12)
            s.bells(bar, AGOGO, 0.09)
        if part == 3:
            s.sing(bar, ANSWER[inside], children, 0.34, 0.0, 0.35, -12, 1.0)
            s.sing(bar, ANSWER[inside], b.brass, 0.24, 0.2, 0.2)
            s.beat(bar, TAMBORIM, b.tamborim, 0.13, 0.5)
            s.beat(bar, "....8.......8...", f.clap, 0.14, 0.0, 0.2)
    for bar in (7, 15, 23, 31):
        for step, long in ((8, 0.1), (10, 0.1), (12, 0.34)):
            s.play(apito(long), bar, step, 0.16, 0.4, 0.3)
    for bar in (0, 16):
        s.play(cymbal(), bar, 0, 0.26, 0, 0.3)
    return s.tape.master(-17.5, curve=b.SONG_CURVE)


HOP = [
    [(0, 2, "E5"), (2, 2, "G5"), (4, 2, "C6"), (8, 2, "G5"), (10, 2, "E5"), (12, 2, "G5")],
    [(0, 2, "D5"), (2, 2, "G5"), (4, 2, "B5"), (8, 2, "G5"), (10, 2, "F5"), (12, 2, "D5")],
    [(0, 2, "E5"), (2, 2, "G5"), (4, 2, "C6"), (8, 2, "E6"), (10, 2, "D6"), (12, 2, "C6")],
    [(0, 2, "A5"), (4, 2, "C6"), (8, 2, "A5"), (10, 2, "F5"), (12, 2, "A5")],
    [(0, 2, "G5"), (2, 2, "A5"), (4, 2, "G5"), (6, 2, "E5"), (8, 2, "G5"), (12, 2, "C5")],
    [(0, 2, "A5"), (2, 2, "B5"), (4, 2, "C6"), (6, 2, "B5"), (8, 2, "A5"), (12, 2, "E5")],
    [(0, 2, "F#5"), (2, 2, "A5"), (4, 2, "D6"), (8, 2, "C6"), (10, 2, "A5"), (12, 2, "F#5")],
    [(0, 2, "G5"), (4, 2, "F5"), (8, 2, "D5"), (12, 2, "B4")],
]
HOP_CHORDS = ["C", "G7", "C", "F", "C", "Am", "D7", "G7"]


def pascoa():
    """Somebody small hides eggs on tiptoe: plucked strings, a clarinet that waddles and springs."""
    s = Score(116, 24, 2.6, seed=104)
    chords = HOP_CHORDS + RIFF + HOP_CHORDS
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        oom(s, bar, chord, 0.5, pah=(4, 6, 12, 14), voice=lambda p, d: clarinet(p + 12, d), hand=lambda p, d: pizzicato(p), long=1.6)
        s.beat(bar, "..5...5...5...53", lambda: b.tamborim(0.06), 0.12, 0.45)
        s.beat(bar, "7.3.5.3.7.3.5.3.", lambda: b.shaker(0.05, 70.0), 0.1, -0.4)
        s.play(b.surdo(88, 0.2, 18), bar, 0, 0.4)
        s.play(b.surdo(88, 0.2, 18), bar, 8, 0.32)
        if part != 1:
            s.sing(bar, HOP[inside], music_box, 0.42, 0.15, 0.3, 0, 1.0)
            s.sing(bar, HOP[inside], lambda p, d: pizzicato(p), 0.42, -0.2, 0.2)
            if part == 2:
                s.sing(bar, HOP[inside], flute, 0.26, 0.0, 0.3, 0, 0.7)
                s.sing(bar, HOP[inside], clarinet, 0.18, -0.35, 0.25, -12, 0.7)
                s.beat(bar, "....7.......7...", f.clap, 0.1, 0.1, 0.2)
        else:
            s.sing(bar, THEME[inside], clarinet, 0.32, 0.1, 0.25, -12, 0.6)
            s.sing(bar, THEME[inside], flute, 0.26, -0.15, 0.3, 0, 0.6)
        if inside in (3, 7):
            s.play(f.spring(0.4, 210 if inside == 3 else 280), bar, 14, 0.22, 0.5 if inside == 3 else -0.5, 0.2)
        if inside == 7 and part != 2:
            for index, pitch in enumerate("G5 B5 D6 F6".split()):
                s.play(music_box(pitch), bar, 8 + index * 2, 0.22, -0.3 + 0.2 * index, 0.35)
    return s.tape.master(-19.0, curve=b.SONG_CURVE)


WALTZ = [
    [(0, 4, "E5"), (4, 2, "G5"), (6, 6, "A5")], [(0, 4, "F#5"), (4, 4, "E5"), (8, 4, "A4")], [(0, 4, "E5"), (4, 4, "A5"), (8, 4, "C6")], [(0, 8, "B5"), (8, 4, "A5")],
    [(0, 4, "A5"), (4, 4, "C6"), (8, 4, "E6")], [(0, 4, "D6"), (4, 4, "B5"), (8, 4, "G#5")], [(0, 8, "A5"), (8, 4, "E5")], [(0, 4, "G#5"), (4, 4, "B5"), (8, 4, "E5")],
]
WALTZ_ANSWER = [
    [(0, 4, "F5"), (4, 4, "A5"), (8, 4, "D6")], [(0, 8, "B5"), (8, 4, "G5")], [(0, 4, "E5"), (4, 4, "G5"), (8, 4, "C6")], [(0, 8, "A5"), (8, 4, "F5")],
    [(0, 4, "D5"), (4, 4, "F5"), (8, 4, "A5")], [(0, 8, "G#5"), (8, 4, "B5")], [(0, 4, "C6"), (4, 4, "B5"), (8, 4, "A5")], [(0, 6, "G5")],
]
WALTZ_BRIDGE = ["Dm9", "G13", "Cmaj9", "Fmaj9", "Bm7b5", "E7b9", "Am9", "G7"]
CANDLES = [
    [(0, 4, "A4"), (4, 4, "G4"), (8, 4, "C5")], [(0, 8, "B4"), (8, 3, "G4"), (11, 1, "G4")], [(0, 4, "A4"), (4, 4, "G4"), (8, 4, "D5")], [(0, 8, "C5"), (8, 3, "G4"), (11, 1, "G4")],
    [(0, 4, "G5"), (4, 4, "E5"), (8, 4, "C5")], [(0, 4, "B4"), (4, 4, "A4"), (8, 3, "F5"), (11, 1, "F5")], [(0, 4, "E5"), (4, 4, "C5"), (8, 4, "D5")], [(0, 8, "C5")],
]
CANDLES_CHORDS = ["C", "G7", "G7", "C", "C", "F", "C", "C"]


def aniversario_da_cidade():
    """The city turns one more year: a waltz of the bandstand that ends blowing the candles."""
    s = Waltz(160, 48, seed=105)
    chords = (RIFF + WALTZ_BRIDGE + CANDLES_CHORDS) * 2
    for bar, chord in enumerate(chords):
        section, inside, again = bar // 8 % 3, bar % 8, bar >= 24
        oom(s, bar, chord, 0.46, beats=(0,), pah=(4, 8), long=2.2, hand=b.brass if section == 2 else (lambda p, d: accordion(p, d)))
        s.play(b.surdo(60, 0.4, 9), bar, 0, 0.6)
        s.beat(bar, "....7...7..." if inside < 7 else "....7.5.7575", drill, 0.13, 0.2)
        s.beat(bar, "7...5...5...", b.pandeiro, 0.1, -0.4)
        line = (WALTZ, WALTZ_ANSWER, CANDLES)[section][inside]
        if section == 0:
            s.sing(bar, line, b.brass if again else flute, 0.40, 0.1, 0.25)
            s.sing(bar, line, music_box, 0.22, 0.35, 0.35, 0, 1.3)
        if section == 1:
            s.sing(bar, line, clarinet, 0.34, 0.1, 0.3)
            s.sing(bar, line, b.strings, 0.3, -0.3, 0.35)
        if section == 2:
            s.sing(bar, line, b.brass, 0.42, 0.1, 0.25, 0, 0.95)
            s.sing(bar, line, flute, 0.22, -0.2, 0.3, 12)
            if again:
                s.sing(bar, line, children, 0.36, 0.0, 0.4, 0, 1.0)
            s.beat(bar, "8...8...8...", f.clap, 0.16 if again else 0.09, 0.0, 0.25)
            if inside == 0:
                s.play(cymbal(), bar, 0, 0.26, 0.1, 0.3)
                s.sing(bar - 1, [(8, 3, "G4"), (11, 1, "G4")], b.brass, 0.4, 0.1)
            if inside == 7:
                # The breath, and what is left of the candles.
                s.play(b.rise(0.55, 600, 9_000)[::-1].copy(), bar, 6, 0.4, 0.2, 0.3)
                for index, pitch in enumerate("C6 E6 G6 C7".split()):
                    s.play(b.bell(pitch, 0.8, 3.5, 1.0, 6.0), bar, 8 + index, 0.13, -0.3 + 0.2 * index, 0.5)
    return s.tape.master(-18.0, curve=b.SONG_CURVE)


ELEGY = [
    [(0, 6, "A4"), (6, 2, "B4"), (8, 8, "C5")], [(0, 6, "D5"), (6, 2, "E5"), (8, 8, "F5")], [(0, 6, "E5"), (6, 2, "D5"), (8, 8, "B4")], [(0, 14, "C5")],
    [(0, 6, "C5"), (6, 2, "D5"), (8, 8, "A5")], [(0, 6, "G5"), (6, 2, "F5"), (8, 8, "E5")], [(0, 4, "D5"), (4, 4, "C5"), (8, 4, "B4"), (12, 4, "G#4")], [(0, 14, "A4")],
]


def tiradentes():
    """Vila Rica at dawn: a country guitar, a far drum, a bell, and the theme held up by strings."""
    s = Score(72, 16, 0.3, seed=106)
    chords = ["Am", "Dm", "E7", "Am", "F", "C", "E7", "Am"] + RIFF
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        notes = CHORDS[chord][0].split()
        s.play(viola(midi(CHORDS[chord][1]) + 12, 1.8), bar, 0, 0.4, -0.2, 0.25)
        for step, index in ((2, 0), (4, 1), (6, 2), (8, 3), (10, 2), (12, 1), (14, 2)):
            s.play(viola(notes[index], 0.9), bar, step, 0.3, -0.3 + 0.04 * step, 0.3)
        s.beat(bar, "6.......4...4.44" if inside % 2 else "6.......4.......", drill, 0.1, 0.5, 0.6)
        s.play(b.surdo(52, 0.9, 4.5), bar, 0, 0.34, 0, 0.3)
        if part == 0:
            s.sing(bar, ELEGY[inside], clarinet, 0.34, 0.1, 0.45, 0, 0.98)
            if inside >= 4:
                pad(s, bar, chord, 1, 0.1, b.strings, 0)
        else:
            pad(s, bar, chord, 1, 0.12, b.strings, 0)
            s.sing(bar, THEME[inside], b.strings, 0.5, 0.15, 0.45, 0, 1.15)
            s.sing(bar, THEME[inside], lambda p, d: b.brass(p, d, 0.6), 0.2, -0.2, 0.45, -12, 1.0)
        if inside in (0, 4):
            s.play(church_bell("A3", 5.0), bar, 0, 0.22, 0.45, 0.6)
        if bar in (7, 15):
            s.play(roll(8 * s.step), bar, 8, 0.12, 0.5, 0.6)
    return s.tape.master(-20.5, curve=b.SONG_CURVE)


def dia_do_trabalho():
    """The shift: an anvil keeps the time, a press gives the bass and everybody sings on the way out."""
    s = Score(100, 24, 0.7, seed=107)
    chords = ["Am9", "Am9", "D9", "D9", "Am9", "Am9", "Fmaj9", "E7#9"] + RIFF + BRIDGE
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        for step, mark in enumerate("9...5..7..9..5.."):
            if mark.isdigit():
                s.play(anvil(1.0 if step % 4 == 0 else 1.26), bar, step, 0.3 * int(mark) / 9, 0.45, 0.25)
        for step in (0, 6, 10):
            s.play(f.kick(0.34, 48), bar, step, 0.6, 0, 0.05)
        for step in (4, 12):
            s.play(f.slam(0.4, 0.7), bar, step, 0.34, 0, 0.15)
        s.beat(bar, "8.6.8.6.8.6.8.6.", lambda: b.shaker(0.07, 50.0), 0.12, -0.4)
        s.play(steam(), bar, 14 if inside % 2 else 7, 0.16, -0.6, 0.3)
        s.low(bar, chord, chords[(bar + 1) % 24], 1.05, "funk" if part else "pump")
        s.chops(bar, chord, "8..98..9.8.98.9.", 0.85)
        if part == 0 and inside % 2 == 1:
            s.stab(bar, 8, chord, 1.3, 0.6)
            s.stab(bar, 11, chord, 1.3, 0.65)
            s.stab(bar, 14, chord, 1.8, 0.75)
        if part == 1:
            s.sing(bar, THEME[inside], b.brass, 0.42, 0.1, 0.2, -12)
            s.sing(bar, THEME[inside], lambda p, d: b.brass(p, d, 1.4), 0.24, -0.3, 0.2)
        if part == 2:
            s.sing(bar, ANSWER[inside], lambda p, d: f.choir(p, d, "a", 9), 0.4, 0.0, 0.35, -12, 1.0)
            s.sing(bar, ANSWER[inside], b.brass, 0.24, 0.25, 0.25)
            s.beat(bar, "....8.......8...", f.clap, 0.2, 0, 0.2)
        if inside in (3, 7) and part != 1:
            s.play(f.hey(), bar, 12, 0.3, 0, 0.3)
    s.play(factory(1.9), 23, 4, 0.3, 0.3, 0.5)
    s.play(factory(1.1), 7, 8, 0.2, -0.3, 0.5)
    return s.tape.master(-18.0, curve=b.SONG_CURVE)


CHORALE = [[(0, 8, "E5"), (8, 8, "G5")], [(0, 8, "D5"), (8, 8, "B4")], [(0, 8, "C5"), (8, 8, "E5")], [(0, 16, "B4")], [(0, 8, "A4"), (8, 8, "C5")], [(0, 8, "G4"), (8, 8, "C5")], [(0, 8, "D5"), (8, 8, "F5")], [(0, 16, "D5")],
    [(0, 8, "A5"), (8, 8, "F5")], [(0, 8, "G5"), (8, 8, "D5")], [(0, 8, "G5"), (8, 8, "E5")], [(0, 8, "C5"), (8, 8, "E5")], [(0, 8, "F5"), (8, 8, "D5")], [(0, 8, "B4"), (8, 8, "D5")], [(0, 16, "C5")], [(0, 16, "C5")]]


def corpus_christi():
    """A procession goes over the coloured street: organ, voices, slow drums, and bells ahead."""
    s = Score(76, 16, 0.2, seed=108)
    chords = ["C", "G", "Am", "Em", "F", "C", "Dm", "G", "F", "G", "Em", "Am", "Dm", "G7", "C", "C"]
    for bar, chord in enumerate(chords):
        for pitch in CHORDS[chord][0].split():
            s.play(organ(pitch, 15.6 * s.step), bar, 0, 0.2, -0.1, 0.4)
        s.play(organ(midi(CHORDS[chord][1]) + 12, 15.6 * s.step), bar, 0, 0.3, 0, 0.3)
        s.sing(bar, CHORALE[bar], voices, 0.42, 0.1, 0.5, 0, 1.0)
        if bar >= 8:
            s.sing(bar, CHORALE[bar], voices, 0.24, -0.35, 0.5, -12, 1.0)
            s.sing(bar, CHORALE[bar], b.strings, 0.36, 0.3, 0.45, 0, 1.0)
        notes = CHORDS[chord][0].split()
        for step in range(0, 16, 2):
            s.play(b.guitar(midi(notes[(step // 2 * 3) % 4]) + 12, 0.9, 0.996), bar, step, 0.15, 0.45, 0.4)
        s.play(b.surdo(56, 0.8, 5), bar, 0, 0.42, 0, 0.3)
        s.play(b.surdo(56, 0.6, 6), bar, 8, 0.3, 0, 0.3)
        s.beat(bar, "....4.......4.4.", drill, 0.07, 0.3, 0.5)
        if chord == "Am":
            # The theme of the game, from a window.
            s.sing(bar, THEME[0], flute, 0.2, -0.4, 0.5, 0, 1.0)
        if bar % 4 == 0:
            s.play(church_bell("C4", 5.0), bar, 0, 0.18, 0.5, 0.6)
        if bar in (7, 15):
            for index, pitch in enumerate("C6 G5 E5 G5 C6 E6".split()):
                s.play(church_bell(pitch, 1.8), bar, 4 + index * 2, 0.08, -0.5 + 0.2 * index, 0.6)
    return s.tape.master(-20.0, curve=b.SONG_CURVE)


BAIAO = [
    [(0, 2, "A4"), (2, 2, "C5"), (4, 2, "D5"), (6, 2, "E5"), (8, 3, "G5"), (11, 3, "E5"), (14, 2, "D5")],
    [(0, 2, "F#5"), (2, 2, "E5"), (4, 2, "D5"), (6, 2, "C5"), (8, 4, "D5"), (12, 4, "A4")],
    [(0, 2, "A4"), (2, 2, "C5"), (4, 2, "D5"), (6, 2, "E5"), (8, 3, "A5"), (11, 3, "G5"), (14, 2, "E5")],
    [(0, 3, "F#5"), (3, 3, "D5"), (6, 2, "E5"), (8, 8, "F#5")],
    [(0, 2, "G5"), (2, 2, "G5"), (4, 2, "E5"), (6, 2, "C5"), (8, 3, "D5"), (11, 5, "E5")],
    [(0, 2, "D5"), (2, 2, "D5"), (4, 2, "B4"), (6, 2, "G4"), (8, 3, "A4"), (11, 5, "B4")],
    [(0, 2, "C5"), (2, 2, "D5"), (4, 2, "E5"), (6, 2, "F#5"), (8, 2, "E5"), (10, 2, "D5"), (12, 4, "C5")],
    [(0, 10, "A4"), (12, 2, "C5"), (14, 2, "D5")],
]
BAIAO_CHORDS = ["Am", "D7", "Am", "D7", "C", "G", "D7", "Am"]


def festa_junina():
    """A baião by the fire: accordion, triangle and a drum with two voices."""
    s = Score(108, 24, 0.8, seed=109)
    chords = BAIAO_CHORDS + RIFF + BAIAO_CHORDS
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        for step in range(16):
            s.play(triangle(step % 4 == 2), bar, step, 0.2 if step % 4 == 2 else 0.11, 0.45, 0.12)
        s.beat(bar, "9..7....9..7..5.", zabumba, 0.75)
        s.beat(bar, "..5.8.5...5.8.57", lambda: zabumba(False), 0.22, -0.15)
        root = midi(CHORDS[chord][1])
        for step, long, pitch, hard in ((0, 2.6, root, 1.0), (3, 4, root + 7, 0.85), (8, 2.6, root, 1.0), (11, 4, root + 12, 0.8)):
            s.play(b.bass(pitch, long * s.step), bar, step, 0.56 * hard, 0, 0.03)
        for step in (2, 6, 10, 14):
            for index, pitch in enumerate(CHORDS[chord][0].split()):
                s.play(accordion(midi(pitch), 1.1 * s.step), bar, step, 0.12, -0.45 + 0.1 * index, 0.12)
        s.chops(bar, chord, "..7..7....7..7..", 0.5)
        if part != 1:
            s.sing(bar, BAIAO[inside], lambda p, d: accordion(p, d, 1.3), 0.38, 0.12, 0.2, 12 if part == 2 and inside >= 4 else 0, 0.92)
            s.sing(bar, BAIAO[inside], lambda p, d: accordion(p, d), 0.18, -0.2, 0.2, 12, 0.92)
            if part == 2:
                s.sing(bar, BAIAO[inside], flute, 0.22, -0.35, 0.3, 12, 0.9)
        else:
            s.sing(bar, THEME[inside], lambda p, d: accordion(p, d, 1.3), 0.38, 0.1, 0.2)
            s.sing(bar, THEME[inside], flute, 0.18, -0.3, 0.3, 12)
        if inside in (3, 7):
            s.play(f.hey(0.4, 11, 3), bar, 8 if inside == 3 else 12, 0.26, 0.1, 0.3)
        if part == 2:
            s.beat(bar, "....8.......8...", f.clap, 0.15, 0.1, 0.25)
    return s.tape.master(-18.0, curve=b.SONG_CURVE)


FANFARE = [
    [(0, 3, "G4"), (3, 1, "G4"), (4, 4, "C5"), (8, 4, "E5"), (12, 4, "G5")], [(0, 6, "F5"), (6, 2, "E5"), (8, 4, "D5"), (12, 3, "G4"), (15, 1, "G4")],
    [(0, 4, "E5"), (4, 4, "G5"), (8, 6, "C6"), (14, 2, "B5")], [(0, 8, "A5"), (8, 4, "F5"), (12, 4, "A5")],
    [(0, 6, "G5"), (6, 2, "E5"), (8, 4, "C5"), (12, 4, "E5")], [(0, 6, "F#5"), (6, 2, "E5"), (8, 4, "D5"), (12, 4, "A5")],
    [(0, 4, "G5"), (4, 2, "F5"), (6, 2, "E5"), (8, 4, "D5"), (12, 4, "B4")], [(0, 12, "C5")],
]
FANFARE_CHORDS = ["C", "G7", "C", "F", "C", "D7", "G7", "C"]


def independencia():
    """The parade of the seventh: drums in step, a fanfare, and the theme on the piccolo."""
    s = Score(116, 24, 0.1, seed=110)
    chords = FANFARE_CHORDS + RIFF + FANFARE_CHORDS
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        for step in (0, 8):
            s.play(b.surdo(50, 0.5, 7), bar, step, 0.72, 0, 0.12)
        s.beat(bar, "7.557.557.557.55" if inside % 4 < 3 else "7.557.5577777777", drill, 0.15, 0.1, 0.15)
        if inside % 2 == 0:
            s.play(cymbal(0.7), bar, 0, 0.16, 0.3, 0.2)
        s.play(cymbal(0.5), bar, 8, 0.09, 0.3, 0.2)
        oom(s, bar, chord, 0.44, long=2.2)
        if part != 1:
            s.sing(bar, FANFARE[inside], lambda p, d: b.brass(p, d, 1.3), 0.42, 0.1, 0.25)
            s.sing(bar, FANFARE[inside], b.brass, 0.24, -0.3, 0.25, -12)
            if part == 2:
                s.sing(bar, FANFARE[inside], flute, 0.3, 0.35, 0.3, 24, 0.85)
                s.sing(bar, FANFARE[inside], voices, 0.24, 0.0, 0.45, 0, 1.0)
        else:
            s.sing(bar, THEME[inside], flute, 0.4, 0.2, 0.3, 12, 0.85)
            s.sing(bar, THEME[inside], clarinet, 0.22, -0.2, 0.25, 0, 0.85)
            s.stab(bar, 12, chord, 1.6, 0.4)
        if inside == 7:
            s.play(roll(6 * s.step), bar, 10, 0.16, 0.1, 0.2)
    return s.tape.master(-18.0, curve=b.SONG_CURVE)


ROUND = [
    [(0, 4, "G5"), (4, 2, "E5"), (6, 2, "G5"), (8, 4, "C6"), (12, 4, "G5")], [(0, 4, "A5"), (4, 2, "F5"), (6, 2, "A5"), (8, 8, "C6")],
    [(0, 4, "G5"), (4, 2, "E5"), (6, 2, "G5"), (8, 4, "E6"), (12, 4, "C6")], [(0, 6, "D6"), (6, 2, "B5"), (8, 8, "G5")],
    [(0, 4, "C6"), (4, 2, "B5"), (6, 2, "A5"), (8, 4, "E5"), (12, 4, "A5")], [(0, 4, "C6"), (4, 2, "A5"), (6, 2, "F5"), (8, 8, "A5")],
    [(0, 4, "B5"), (4, 2, "A5"), (6, 2, "B5"), (8, 4, "D6"), (12, 4, "B5")], [(0, 14, "C6")],
]
ROUND_CHORDS = ["C", "F", "C", "G7", "Am", "F", "G7", "C"]


def padroeira():
    """Children in a circle, and then the same tune inside a church: both days are the same one."""
    s = Score(96, 24, 0.6, seed=111)
    chords = ROUND_CHORDS + RIFF + ROUND_CHORDS
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        notes = CHORDS[chord][0].split()
        if part < 2:
            for step in range(0, 16, 2):
                s.play(b.guitar(midi(notes[(step // 2 * 3) % 4]) + 12, 0.5, 0.99), bar, step, 0.2, 0.4, 0.2)
            s.low(bar, chord, chords[(bar + 1) % 24], 0.7, "bossa")
            s.beat(bar, "....7.......7...", f.clap, 0.15, 0.0, 0.25)
            s.beat(bar, "7..5..7...7..5..", lambda: f.atabaque(210, 0.2, 0.4), 0.16, -0.3)
            s.beat(bar, "5353535353535353", lambda: b.shaker(0.06, 60.0), 0.08, 0.35)
        if part == 0:
            s.sing(bar, ROUND[inside], music_box, 0.46, 0.1, 0.35, 0, 1.2)
            if inside >= 4:
                s.sing(bar, ROUND[inside], children, 0.3, -0.1, 0.4, 0, 0.95)
        if part == 1:
            s.sing(bar, THEME[inside], flute, 0.34, 0.1, 0.35)
            s.sing(bar, THEME[inside], music_box, 0.22, -0.3, 0.35, 12, 1.2)
        if part == 2:
            for pitch in notes:
                s.play(organ(pitch, 15.6 * s.step), bar, 0, 0.16, 0, 0.4)
            s.play(organ(midi(CHORDS[chord][1]) + 12, 15.6 * s.step), bar, 0, 0.24, 0, 0.3)
            s.sing(bar, ROUND[inside], voices, 0.36, 0.1, 0.5, -12, 1.0)
            s.sing(bar, ROUND[inside], children, 0.26, -0.2, 0.5, 0, 1.0)
            for step in range(0, 16, 4):
                s.play(music_box(midi(notes[(step // 4) % 4]) + 24), bar, step, 0.12, 0.45, 0.45)
            if inside % 4 == 0:
                s.play(church_bell("C4", 4.0), bar, 0, 0.2, -0.45, 0.6)
    return s.tape.master(-19.5, curve=b.SONG_CURVE)


def finados():
    """A slow waltz for who is not here: almost nothing, and nobody hits a drum."""
    s = Waltz(76, 24, seed=112)
    chords = RIFF + WALTZ_BRIDGE[:7] + ["A7b9"] + ["Dm9", "G13", "Cmaj9", "Fmaj9", "Bm7b5", "E7b9", "Am9", "E7b9"]
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        notes = CHORDS[chord][0].split()
        s.play(b.rhodes(midi(CHORDS[chord][1]) + 12, 12 * s.step, 0.4), bar, 0, 0.42, -0.1, 0.35)
        for step, index in ((2, 0), (4, 1), (6, 2), (8, 3), (10, 2)):
            s.play(b.rhodes(notes[index], 5 * s.step, 0.4), bar, step, 0.2, -0.35 + 0.06 * step, 0.4)
        pad(s, bar, chord, 1, 0.09 if part == 0 else 0.13, b.strings, 0, 12)
        line = (WALTZ, WALTZ_ANSWER, WALTZ_ANSWER)[part][inside]
        if part == 0:
            s.sing(bar, line, b.vibes, 0.36, 0.15, 0.5, 0, 1.7)
        if part == 1:
            s.sing(bar, line, b.strings, 0.62, 0.1, 0.5, -12, 1.15)
        if part == 2:
            s.sing(bar, line, flute, 0.28, 0.1, 0.5, 0, 1.0)
            s.sing(bar, line, b.vibes, 0.16, -0.3, 0.5, 0, 1.6)
        if inside == 0:
            s.play(church_bell("A3", 5.0), bar, 0, 0.1, 0.5, 0.7)
    return s.tape.master(-21.5, curve=b.SONG_CURVE)


CHORO = [
    [(0, 1, "E5"), (1, 1, "A5"), (2, 1, "C6"), (3, 1, "B5"), (4, 2, "A5"), (6, 1, "G#5"), (7, 1, "A5"), (8, 1, "B5"), (9, 1, "C6"), (10, 1, "D6"), (11, 1, "C6"), (12, 2, "B5"), (14, 2, "A5")],
    [(0, 1, "G#5"), (1, 1, "B5"), (2, 1, "D6"), (3, 1, "C6"), (4, 2, "B5"), (6, 1, "A5"), (7, 1, "G#5"), (8, 2, "E5"), (10, 2, "F5"), (12, 4, "E5")],
    [(0, 1, "A5"), (1, 1, "C6"), (2, 1, "E6"), (3, 1, "D6"), (4, 2, "C6"), (6, 1, "B5"), (7, 1, "A5"), (8, 1, "G5"), (9, 1, "A5"), (10, 1, "B5"), (11, 1, "C6"), (12, 4, "A5")],
    [(0, 2, "C#6"), (2, 1, "E6"), (3, 1, "D6"), (4, 2, "C#6"), (6, 2, "Bb5"), (8, 2, "A5"), (10, 2, "G5"), (12, 4, "E5")],
    [(0, 1, "F5"), (1, 1, "A5"), (2, 1, "D6"), (3, 1, "E6"), (4, 2, "F6"), (6, 2, "E6"), (8, 1, "D6"), (9, 1, "C6"), (10, 1, "B5"), (11, 1, "A5"), (12, 4, "D6")],
    [(0, 1, "E6"), (1, 1, "D6"), (2, 1, "C6"), (3, 1, "B5"), (4, 2, "A5"), (6, 2, "C6"), (8, 2, "E5"), (10, 2, "A5"), (12, 4, "C6")],
    [(0, 2, "D#6"), (2, 2, "C6"), (4, 2, "B5"), (6, 2, "A5"), (8, 2, "F#5"), (10, 2, "A5"), (12, 4, "B5")],
    [(0, 1, "E5"), (1, 1, "F#5"), (2, 1, "G#5"), (3, 1, "A5"), (4, 1, "B5"), (5, 1, "C6"), (6, 1, "D6"), (7, 1, "E6"), (8, 4, "D6"), (12, 4, "G#5")],
]
CHORO_CHORDS = ["Am", "E7", "Am", "A7", "Dm", "Am", "B7", "E7"]


def republica():
    """Rio, 1889: a choro on the pavement of the palace, with flute, small guitar and tambourine."""
    s = Score(92, 24, 0.9, seed=113)
    chords = CHORO_CHORDS + RIFF + CHORO_CHORDS
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        root = midi(CHORDS[chord][1]) + 12
        target = midi(CHORDS[chords[(bar + 1) % 24]][1]) + 12
        # The seven strings run down to whatever comes next.
        way = 1 if target > root else -1
        for step, pitch in ((0, root), (4, root + 7), (8, root), (12, target - 3 * way), (13, target - 2 * way), (14, target - way)):
            s.play(b.guitar(pitch, 0.6 if step < 12 else 0.2, 0.994), bar, step, 0.52, -0.25, 0.12)
        for step, mark in enumerate("7.47.47.7.47.47."):
            if mark.isdigit():
                for index, pitch in enumerate(CHORDS[chord][0].split()[1:]):
                    s.play(b.guitar(midi(pitch) + 12, 0.14 if mark == "7" else 0.06, 0.975), bar, step, 0.17 * int(mark) / 7, 0.5, 0.12)
        s.beat(bar, "8.4.7.468.4.7.46", b.pandeiro, 0.12, -0.4)
        s.play(b.surdo(70, 0.3, 12), bar, 0, 0.4)
        s.play(b.surdo(58, 0.35, 10), bar, 8, 0.6)
        s.play(b.bass(root - 12, 3 * s.step), bar, 0, 0.3)
        s.play(b.bass(root - 5, 3 * s.step), bar, 8, 0.26)
        if part != 1:
            s.sing(bar, CHORO[inside], flute, 0.40, 0.1, 0.25, 0, 0.88)
            if part == 2:
                s.sing(bar, CHORO[inside], clarinet, 0.24, -0.2, 0.25, -12, 0.85)
                s.stab(bar, 14, chord, 1.4, 0.24)
        else:
            s.sing(bar, THEME[inside], clarinet, 0.34, 0.05, 0.3)
            s.sing(bar, THEME[inside], lambda p, d: b.guitar(p, min(d, 0.6), 0.99), 0.3, 0.3, 0.25, 12)
            s.sing(bar, [(6, 2, CHORDS[chord][0].split()[3]), (14, 2, CHORDS[chord][0].split()[2])], flute, 0.18, -0.3, 0.3, 24)
    return s.tape.master(-18.5, curve=b.SONG_CURVE)


CALL = [
    [(0, 3, "A4"), (3, 3, "C5"), (6, 4, "D5"), (10, 6, "E5")], [(2, 2, "D5"), (4, 4, "E5"), (8, 4, "D5"), (12, 4, "B4")],
    [(0, 3, "A4"), (3, 3, "C5"), (6, 4, "E5"), (10, 6, "G5")], [(2, 2, "G5"), (4, 4, "E5"), (8, 8, "D5")],
    [(0, 3, "C5"), (3, 3, "D5"), (6, 4, "F5"), (10, 6, "A5")], [(0, 4, "G5"), (4, 4, "E5"), (8, 8, "D5")],
    [(0, 3, "C5"), (3, 3, "D5"), (6, 4, "C5"), (10, 6, "A4")], [(0, 4, "A4"), (4, 4, "G4"), (8, 8, "A4")],
]
CALL_CHORDS = ["Am", "G", "Am", "G", "F", "G", "Am", "Am"]


def consciencia_negra():
    """Hand drums, an ijexá on the bells and a berimbau: one calls and everybody answers."""
    s = Score(96, 24, 0.9, seed=114)
    chords = CALL_CHORDS + CALL_CHORDS + RIFF
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        s.bells(bar, "l.l.h.hl.l.h.h..", 0.16, 0.4)
        s.beat(bar, "9..6..9...6.9...", lambda: f.atabaque(98, 0.4, 0.4), 0.5, -0.1, 0.12)
        s.beat(bar, "..5..7..5.7..57.", lambda: f.atabaque(180, 0.26, 0.9), 0.3, -0.45, 0.12)
        s.beat(bar, "7.55.7.57.55.7.7" if inside < 7 else "7.557577.7577777", lambda: f.atabaque(290, 0.18, 1.0), 0.17, 0.45, 0.12)
        s.beat(bar, "5353535353535353", lambda: b.shaker(0.1, 34.0), 0.1, 0.2)
        for step, pitch, buzz in ((0, "A3", 0.0), (2, "A3", 0.5), (3, "A3", 0.5), (6, "B3", 0.0), (8, "A3", 0.0), (10, "A3", 0.5), (11, "A3", 0.5), (14, "B3", 0.0)):
            s.play(berimbau(pitch, 0.5, buzz), bar, step, 0.34 if part == 0 else 0.22, 0.15, 0.2)
        if part:
            s.low(bar, chord, chords[(bar + 1) % 24], 0.85, "walk")
            s.chops(bar, chord, "..7..7....7..7..", 0.5)
        if part < 2:
            if inside % 2 == 0:
                s.sing(bar, CALL[inside], flute if part == 0 else b.brass, 0.36, 0.15, 0.3)
            else:
                s.sing(bar, CALL[inside], lambda p, d: f.choir(p, d, "a", 10), 0.42, 0.0, 0.35, 0, 1.0)
                s.sing(bar, CALL[inside], lambda p, d: f.choir(p, d, "o", 8), 0.3, -0.2, 0.35, -12, 1.0)
            if inside % 2 == 1:
                s.beat(bar, "....8.......8...", f.clap, 0.18, 0, 0.2)
        else:
            s.sing(bar, THEME[inside], b.brass, 0.4, 0.1, 0.25)
            s.sing(bar, THEME[inside], lambda p, d: f.choir(p, d, "a", 9), 0.26, -0.1, 0.35, -12, 1.0)
            s.beat(bar, "....8.......8...", f.clap, 0.16, 0, 0.2)
            s.comp(bar, chord, ((0, 5), (8, 5)), 0.55)
    return s.tape.master(-18.0, curve=b.SONG_CURVE)


SONGS = {song.__name__: song for song in (
    natal, ano_novo, carnaval, pascoa, aniversario_da_cidade, tiradentes, dia_do_trabalho, corpus_christi, festa_junina, independencia, padroeira, finados, republica, consciencia_negra)}
