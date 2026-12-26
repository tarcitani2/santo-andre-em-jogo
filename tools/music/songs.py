"""The songs of the game: samba-rock with brass, for people who are about to fool their friends.
All of them share the theme and the key of A minor, so one may give way to another. The exception
is the song of the secret cast, which lives in `baile`."""

import baile
import trem
import band as b

# Voicings of the electric piano, close to each other so that the hand barely moves, and roots.
CHORDS = {
    "Am9": ("G3 C4 E4 B4", "A1"), "D9": ("F#3 C4 E4 A4", "D2"), "Fmaj9": ("A3 C4 E4 G4", "F1"), "E7#9": ("G#3 D4 G4 B4", "E1"),
    "Dm9": ("F3 C4 E4 A4", "D2"), "G13": ("F3 B3 E4 A4", "G1"), "Cmaj9": ("E3 B3 D4 G4", "C2"), "Bm7b5": ("A3 D4 F4 B4", "B1"),
    "E7b9": ("G#3 D4 F4 B4", "E1"), "A7b9": ("G3 C#4 E4 Bb4", "A1"),
    "Bbmaj7": ("A3 D4 F4 Bb4", "Bb1"), "Em7b5": ("G3 Bb3 D4 E4", "E1"), "A7#9": ("G3 C#4 E4 C5", "A1"),
    "Em9": ("G3 B3 D4 F#4", "E1"), "A9": ("G3 B3 C#4 E4", "A1"), "B7#9": ("A3 D#4 F#4 D5", "B1"),
    "Em7": ("G3 B3 D4 E4", "E1"), "C69": ("E3 A3 D4 G4", "C2"), "G9": ("F3 A3 B3 D4", "G1"), "Fmaj7": ("A3 C4 E4 F4", "F1"),
}
RIFF = ["Am9", "D9", "Am9", "D9", "Fmaj9", "E7#9", "Am9", "E7#9"]
BRIDGE = ["Dm9", "G13", "Cmaj9", "Fmaj9", "Bm7b5", "E7b9", "Am9", "A7b9"]
# One bar per line: step of the sixteenth, length in steps, note.
THEME = [
    [(2, 2, "E5"), (4, 1, "G5"), (5, 3, "A5"), (8, 2, "G5"), (10, 5, "E5")],
    [(2, 2, "E5"), (4, 3, "F#5"), (7, 3, "E5"), (10, 2, "C5"), (12, 4, "A4")],
    [(2, 2, "E5"), (4, 1, "G5"), (5, 3, "A5"), (8, 2, "B5"), (10, 5, "C6")],
    [(2, 2, "B5"), (4, 3, "A5"), (7, 7, "F#5")],
    [(0, 3, "A5"), (3, 3, "C6"), (6, 4, "E6"), (10, 2, "C6"), (12, 4, "A5")],
    [(0, 3, "G#5"), (3, 3, "B5"), (6, 4, "D6"), (10, 2, "B5"), (12, 4, "G#5")],
    [(0, 6, "A5"), (8, 2, "E5"), (10, 2, "G5"), (12, 4, "A5")],
    [(6, 2, "G5"), (8, 2, "E5"), (10, 2, "D5"), (12, 3, "B4")],
]
ANSWER = [
    [(2, 2, "F5"), (4, 2, "A5"), (6, 4, "C6"), (10, 2, "A5"), (12, 4, "F5")],
    [(2, 2, "E5"), (4, 2, "A5"), (6, 4, "B5"), (10, 2, "A5"), (12, 4, "E5")],
    [(2, 2, "E5"), (4, 2, "G5"), (6, 4, "B5"), (10, 2, "G5"), (12, 4, "D5")],
    [(0, 6, "E5"), (6, 2, "G5"), (8, 6, "A5")],
    [(2, 2, "D5"), (4, 2, "F5"), (6, 4, "A5"), (10, 2, "B5"), (12, 4, "F5")],
    [(0, 3, "E5"), (3, 3, "F5"), (6, 3, "G#5"), (9, 3, "B5"), (12, 4, "D6")],
    [(0, 10, "C6"), (12, 2, "B5"), (14, 2, "A5")],
    [(0, 8, "Bb5"), (8, 6, "G5")],
]
# Percussion: a digit is how hard, a dot is silence.
TAMBORIM = "7.6.76.7.6.76.7."
SHAKER = "8354835483548354"
PANDEIRO = "7.3.5.37.3.5.35."
AGOGO = "h..h..l.h.l...l."


class Score:
    """Bars of sixteenths over a tape. The off-beats arrive a little late, as people play it."""

    LATE = (0.0, 0.10, 0.03, 0.05)

    def __init__(self, tempo, bars, lazy=1.0, seed=7):
        self.step = 60.0 / tempo / 4
        self.bars = bars
        self.lazy = lazy
        self.tape = b.Tape(bars * 16 * self.step)
        self.hand = b.np.random.default_rng(seed)

    def when(self, bar, step):
        late = self.LATE[int(step) % 4] * self.lazy
        return (bar * 16 + step + late) * self.step + abs(self.hand.normal(0, 0.0022))

    def play(self, note, bar, step, level, pan=0.0, room=0.12):
        self.tape.add(note, self.when(bar, step), level * self.hand.uniform(0.92, 1.06), pan, room)

    def beat(self, bar, pattern, hit, level, pan=0.0, room=0.08):
        for step, mark in enumerate(pattern):
            if mark.isdigit():
                self.play(hit(), bar, step, level * int(mark) / 9, pan, room)

    def bells(self, bar, pattern, level, pan=0.4):
        for step, mark in enumerate(pattern):
            if mark in "hl":
                self.play(b.agogo(mark == "h"), bar, step, level, pan, 0.2)

    def drums(self, bar, level=1.0):
        """The surdos answer each other: the high one asks and the low one, on two, settles it."""
        for step, f, hard in ((0, 78, 0.55), (4, 55, 1.0), (8, 78, 0.55), (11, 78, 0.3), (12, 55, 1.0)):
            self.play(b.surdo(f), bar, step, 0.62 * hard * level, 0, 0.05)

    def comp(self, bar, chord, steps, level, touch=0.8, pan=-0.25):
        for step, long in steps:
            for index, pitch in enumerate(CHORDS[chord][0].split()):
                self.play(b.rhodes(pitch, long * self.step + 0.12, touch), bar, step, level * 0.34, pan + 0.2 * index, 0.22)

    def chops(self, bar, chord, pattern, level, pan=0.5):
        """Muted guitar: the scratch that makes people move."""
        for step, mark in enumerate(pattern):
            if mark.isdigit():
                for index, pitch in enumerate(CHORDS[chord][0].split()[1:]):
                    ring, long = (0.985, 0.16) if int(mark) > 6 else (0.9, 0.05)
                    late = 0.004 * index
                    note = b.guitar(b.midi(pitch) + 12, long, ring)
                    self.tape.add(note, self.when(bar, step) + late, level * int(mark) / 9 * 0.55, pan, 0.1)

    def low(self, bar, chord, following, level, style="funk"):
        root = b.midi(CHORDS[chord][1])
        target = b.midi(CHORDS[following][1])
        fifth = root + (6 if "b5" in chord else 7)
        lead = target + (1 if target < root else -1)
        lines = {
            "funk": ((0, 2.6, root, 1.0), (3, 1.4, root, 0.7), (6, 1.8, root + 12, 0.8), (8, 2, fifth, 0.8), (10, 1.6, root + 10 if "maj" not in chord else fifth, 0.7), (12, 1.6, root, 0.85), (14, 1.8, lead, 0.75)),
            "bossa": ((0, 5.5, root, 1.0), (6, 1.8, fifth, 0.7), (8, 5.5, fifth, 0.85), (14, 1.8, root if chord == following else lead, 0.65)),
            "walk": ((0, 3, root, 1.0), (6, 2, fifth, 0.6), (10, 2, root + 12, 0.6), (14, 1.8, lead, 0.6)),
            "pump": tuple((step, 1.5, root + (12 if step % 4 == 2 else 0), 1.0 if step % 4 == 0 else 0.7) for step in range(0, 16, 2)),
        }
        for step, long, pitch, hard in lines[style]:
            self.play(b.bass(pitch, long * self.step), bar, step, level * hard * 0.62, 0, 0.03)

    def sing(self, bar, line, voice, level, pan=0.0, room=0.25, up=0, length=0.92):
        for step, long, pitch in line:
            self.play(voice(b.midi(pitch) + up, long * self.step * length), bar, step, level, pan, room)

    def stab(self, bar, step, chord, long, level):
        """The brass section, spread over the stage."""
        for index, pitch in enumerate(CHORDS[chord][0].split()):
            self.play(b.brass(b.midi(pitch) + (12 if index < 2 else 0), long * self.step), bar, step, level * 0.27, -0.55 + 0.35 * index, 0.25)


def menu():
    """The theme, with everybody. Eight bars each: groove, theme, answer, theme with brass."""
    s = Score(104, 32)
    chords = RIFF + RIFF + BRIDGE + RIFF
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        s.drums(bar)
        s.beat(bar, SHAKER, b.shaker, 0.11, 0.35)
        s.beat(bar, PANDEIRO, b.pandeiro, 0.14, -0.4)
        s.beat(bar, "....8.......8..." if inside < 7 else "....8.....5.8.68", b.snare, 0.2)
        s.low(bar, chord, chords[(bar + 1) % 32], 0.95)
        s.chops(bar, chord, "8.29..82..92.82." if part != 2 else "..7...7...7...7.", 0.8)
        s.comp(bar, chord, ((0, 5), (6, 2), (11, 4)) if part != 2 else ((0, 12),), 0.75)
        if part in (0, 3) or inside in (3, 7):
            s.beat(bar, TAMBORIM, b.tamborim, 0.13, 0.55)
        if part > 0:
            s.bells(bar, AGOGO, 0.10 if part != 2 else 0.05)
        if part == 0 and inside % 4 in (1, 3):
            s.stab(bar, 10, chord, 1.4, 0.75)
            s.stab(bar, 13, chord, 2.2, 0.85)
        if part == 1:
            s.sing(bar, THEME[inside], b.brass, 0.44, 0.1)
        if part == 2:
            s.sing(bar, ANSWER[inside], b.whistle, 0.34, -0.1, 0.35)
            s.sing(bar, ANSWER[inside], b.vibes, 0.16, 0.3, 0.35)
        if part == 3:
            s.sing(bar, THEME[inside], b.brass, 0.42, 0.15)
            s.sing(bar, THEME[inside], b.brass, 0.17, -0.35, 0.25, -12)
            s.sing(bar, THEME[inside], b.whistle, 0.12, -0.1, 0.35, 12)
            if inside in (1, 3):
                s.stab(bar, 14, chord, 1.6, 0.8)
        if part in (1, 2) and inside in (3, 7):
            s.stab(bar, 12, chord, 1.3, 0.5)
            s.stab(bar, 14, chord, 1.8, 0.6)
    for bar, start, end in ((3, "A4", "E5"), (7, "D5", "A4"), (15, "A4", "D5"), (31, "E5", "A4")):
        s.play(b.cuica(start, end, 0.22), bar, 8, 0.17, 0.6, 0.3)
        s.play(b.cuica(end, start, 0.3), bar, 11, 0.17, 0.6, 0.3)
    return s.tape.master(-17.5, curve=b.SONG_CURVE)


def lobby():
    """Waiting for the others: the same theme, slow, on a balcony."""
    s = Score(84, 16, 0.6)
    chords = BRIDGE + ["Fmaj9", "E7b9", "Am9", "D9", "Bm7b5", "E7b9", "Am9", "E7#9"]
    for bar, chord in enumerate(chords):
        s.low(bar, chord, chords[(bar + 1) % 16], 0.8, "bossa")
        s.beat(bar, "5232523252325232", b.shaker, 0.10, 0.3)
        # The rim of the bossa takes two bars to say what it has to say.
        s.beat(bar, "7..7..7...7..7.." if bar % 2 == 0 else "..7..7..7..7....", lambda: b.tamborim(0.08), 0.09, -0.35)
        s.comp(bar, chord, ((0, 2.5), (3, 3), (7, 3), (10, 2), (13, 3)) if bar % 2 == 0 else ((2, 3), (6, 2.5), (9, 3), (12, 3.5)), 0.72, 0.5)
        for step, index in ((0, 0), (4, 2), (6, 3), (10, 2), (12, 1)):
            s.play(b.guitar(CHORDS[chord][0].split()[index], 0.7, 0.997), bar, step, 0.2, 0.45, 0.25)
        if bar < 8:
            s.sing(bar, ANSWER[bar], b.vibes, 0.30, 0.1, 0.4, 0, 1.6)
        elif bar in (10, 11, 14):
            s.sing(bar, THEME[bar % 4], b.whistle, 0.16, -0.2, 0.45)
        if bar % 4 == 0:
            for pitch in CHORDS[chord][0].split():
                s.play(b.strings(b.midi(pitch) + 12, 32 * s.step), bar, 0, 0.10, 0, 0.4)
    return s.tape.master(-20.5, curve=b.SONG_CURVE)


MATCH_CHORDS = ["Am9", "Am9", "D9", "D9", "Am9", "Am9", "Fmaj9", "E7#9"] * 2 + BRIDGE + ["Am9", "Am9", "D9", "D9", "Fmaj9", "E7#9", "Am9", "E7#9"]


def match():
    """Hours of this, so it is only a floor: groove, few notes, a word now and then."""
    s = Score(96, 32)
    for bar, chord in enumerate(MATCH_CHORDS):
        part, inside = bar // 8, bar % 8
        s.low(bar, chord, MATCH_CHORDS[(bar + 1) % 32], 0.8, "walk")
        s.beat(bar, "7253625372536253", b.shaker, 0.09, 0.35)
        for step, f, hard in ((4, 55, 0.8), (12, 55, 0.9), (8, 78, 0.35)):
            s.play(b.surdo(f), bar, step, 0.42 * hard, 0, 0.05)
        s.comp(bar, chord, (((0, 6), (10, 3)), ((3, 5),), ((0, 3), (6, 6)), ((2, 4), (11, 3)))[(bar + part) % 4], 0.62, 0.55)
        if part in (1, 3):
            s.chops(bar, chord, "..2...7...2...7.", 0.5)
            s.bells(bar, "h.....l...h.....", 0.045)
        if part >= 2:
            s.beat(bar, "..5...4...5..4..", b.pandeiro, 0.09, -0.4)
        if part == 1 and inside in (1, 5):
            s.sing(bar, THEME[1], b.vibes, 0.17, 0.25, 0.4, 0, 1.5)
        if part == 2 and inside in (0, 2, 6):
            s.sing(bar, ANSWER[inside], b.vibes, 0.17, 0.25, 0.4, 0, 1.5)
        if part == 3 and inside == 6:
            s.sing(bar, THEME[6], b.whistle, 0.09, -0.2, 0.45)
    return s.tape.master(-22.5, curve=b.SONG_CURVE)


def dispute():
    """Goes over `match`, bar by bar: somebody pays more and there are ten seconds left."""
    s = Score(96, 32)
    for bar, chord in enumerate(MATCH_CHORDS):
        s.low(bar, chord, MATCH_CHORDS[(bar + 1) % 32], 0.7, "pump")
        s.beat(bar, "8686868686868686", b.tamborim, 0.12, 0.45)
        s.beat(bar, "9...5...9...5.7.", lambda: b.surdo(68, 0.3, 12), 0.5)
        s.beat(bar, "....8..3....8.35", b.snare, 0.24)
        top = CHORDS[chord][0].split()
        for step in range(16):
            s.play(b.guitar(b.midi(top[(step * 3) % 4]) + 12, 0.11, 0.97), bar, step, 0.24, -0.45, 0.15)
        for pitch in top[1:]:
            s.play(b.strings(b.midi(pitch) + 12, 15.5 * s.step, 1 / (2 * s.step)), bar, 0, 0.16, 0.1, 0.3)
        if bar % 2 == 1:
            s.stab(bar, 8, chord, 1.2, 0.5)
            s.stab(bar, 11, chord, 1.2, 0.6)
            s.stab(bar, 14, chord, 1.8, 0.75)
    return s.tape.master(-20.5, curve=b.SONG_CURVE)


def casting():
    """Character selection: swaggering funk-jazz dressing-room groove in A minor."""
    s = Score(100, 16, 1.25, seed=21)
    chords = ["Am9", "D9", "Am9", "D9", "Fmaj9", "E7#9", "Am9", "E7#9", "Dm9", "G13", "Cmaj9", "Fmaj9", "Bm7b5", "E7b9", "Am9", "E7#9"]
    melody = [
        [(0, 2, "A5"), (3, 2, "G5"), (6, 3, "E5"), (10, 2, "G5"), (12, 3, "A5")],
        [(2, 2, "C6"), (5, 2, "A5"), (8, 3, "F#5"), (12, 4, "E5")],
        [(0, 3, "G5"), (4, 2, "A5"), (7, 2, "C6"), (10, 2, "B5"), (12, 4, "A5")],
        [(2, 2, "G5"), (5, 3, "E5"), (10, 5, "D5")],
    ]
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        s.low(bar, chord, chords[(bar + 1) % 16], 0.92, "funk")
        s.beat(bar, "6243624362436243", b.shaker, 0.10, 0.35)
        s.beat(bar, "7..4.3.7..4.3.5.", b.pandeiro, 0.14, -0.38)
        s.beat(bar, "....7.......7..3" if inside % 4 < 3 else "....7...5.3.7.5.", b.snare, 0.16)
        s.play(b.surdo(72), bar, 0, 0.42, 0, 0.05)
        s.play(b.surdo(55), bar, 8, 0.48, 0, 0.05)
        s.chops(bar, chord, "7.38..72..83.62.", 0.78, 0.48)
        s.comp(bar, chord, ((0, 3), (5, 2), (10, 4)) if bar % 2 == 0 else ((2, 3), (7, 2), (12, 3)), 0.72, 0.72)
        if part == 0:
            s.sing(bar, melody[inside % 4], b.vibes, 0.28, 0.2, 0.35, 0, 1.35)
        else:
            s.sing(bar, melody[inside % 4], b.whistle, 0.25, -0.15, 0.4, 0, 1.1)
            s.sing(bar, ANSWER[inside], b.vibes, 0.15, 0.3, 0.35, 0, 1.2)
        if inside in (3, 7):
            s.stab(bar, 11, chord, 1.4, 0.52)
            s.stab(bar, 14, chord, 1.8, 0.62)
            s.play(b.cuica("A4", "E5", 0.2), bar, 6, 0.15, 0.55, 0.28)
            s.play(b.cuica("E5", "G4", 0.26), bar, 9, 0.15, 0.55, 0.28)
    return s.tape.master(-19.0, curve=b.SONG_CURVE)


def crisis():
    """Jail, debt or city crisis: moody rainy-noir samba-cancao in D minor."""
    s = Score(88, 16, 0.75, seed=37)
    chords = ["Dm9", "Bbmaj7", "Em7b5", "A7b9", "Dm9", "G13", "Em7b5", "A7#9", "Bbmaj7", "A7b9", "Dm9", "G9", "Em7b5", "A7b9", "Dm9", "A7b9"]
    lament = [
        [(0, 6, "F5"), (8, 4, "E5"), (12, 4, "D5")],
        [(0, 8, "D5"), (10, 6, "C5")],
        [(0, 6, "Bb4"), (6, 4, "D5"), (10, 6, "E5")],
        [(0, 12, "C#5"), (12, 4, "A4")],
    ]
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        s.low(bar, chord, chords[(bar + 1) % 16], 0.76, "bossa")
        s.beat(bar, "5242524252425242", lambda: b.shaker(0.11, 28.0), 0.11, 0.42)
        # Slow heartbeat surdo on 1 and the anticipation of 4.
        s.play(b.surdo(52, 0.65, 5.5), bar, 0, 0.56, 0, 0.08)
        s.play(b.surdo(50, 0.5, 7.5), bar, 10, 0.36, 0, 0.08)
        s.comp(bar, chord, ((0, 7), (9, 6)) if bar % 2 == 0 else ((2, 6), (11, 5)), 0.68, 0.42, -0.3)
        for pitch in CHORDS[chord][0].split()[:3]:
            s.play(b.strings(b.midi(pitch), 16 * s.step, 1.0 / (4 * s.step) if part == 1 else 0.0), bar, 0, 0.14, 0.08, 0.42)
        if inside % 4 == 0:
            s.play(b.bell(b.midi(CHORDS[chord][0].split()[-1]) + 12, 1.8, 3.0, 1.2, 3.2), bar, 0, 0.12, -0.45, 0.45)
        if part == 0:
            s.sing(bar, lament[inside % 4], b.vibes, 0.24, 0.2, 0.45, 0, 1.55)
        else:
            s.sing(bar, lament[inside % 4], lambda p, d: b.brass(p, d, 0.55), 0.28, -0.1, 0.4, -12, 1.15)
            s.beat(bar, "..4...4...4..3..", lambda: b.tamborim(0.08), 0.07, -0.4)
    return s.tape.master(-21.0, curve=b.SONG_CURVE)


def endgame():
    """Final stretch: high-adrenaline samba-funk in E minor."""
    s = Score(114, 32, 0.9, seed=53)
    riff = ["Em9", "A9", "Em9", "A9", "Cmaj9", "B7#9", "Em9", "B7#9"]
    chords = riff + riff + ["Am9", "D9", "G9", "Cmaj9", "Em7b5", "B7#9", "Em9", "B7#9"] + riff
    lead = [
        [(0, 2, "B5"), (2, 1, "D6"), (3, 3, "E6"), (8, 2, "D6"), (10, 2, "B5"), (12, 4, "A5")],
        [(0, 2, "B5"), (3, 2, "C#6"), (6, 2, "E6"), (8, 2, "D6"), (10, 2, "B5"), (12, 4, "G5")],
        [(0, 2, "E5"), (2, 2, "G5"), (4, 2, "B5"), (6, 2, "D6"), (8, 3, "E6"), (12, 4, "F#6")],
        [(0, 3, "D#6"), (4, 3, "B5"), (8, 2, "A5"), (10, 2, "G5"), (12, 4, "F#5")],
    ]
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        s.drums(bar, 1.12)
        s.beat(bar, "8565856585658565", b.shaker, 0.12, 0.35)
        s.beat(bar, "8.4.6.48.4.6.47.", b.pandeiro, 0.16, -0.4)
        s.beat(bar, "868.868.868.8686" if part != 2 else TAMBORIM, b.tamborim, 0.14, 0.52)
        s.bells(bar, AGOGO, 0.11 if part != 2 else 0.07, 0.44)
        s.beat(bar, "....9..4....9.47" if inside < 7 else "..6.9.4.6.8.9.78", b.snare, 0.24)
        s.low(bar, chord, chords[(bar + 1) % 32], 1.0, "pump" if part in (1, 3) else "funk")
        s.chops(bar, chord, "9.49..94..94.94.", 0.86, 0.48)
        s.comp(bar, chord, ((0, 3), (4, 2), (10, 3), (14, 2)), 0.72, 0.85, -0.25)
        if part == 0 and inside % 2 == 1:
            s.stab(bar, 8, chord, 1.3, 0.72)
            s.stab(bar, 11, chord, 1.3, 0.8)
            s.stab(bar, 14, chord, 1.8, 0.88)
        if part == 1:
            s.sing(bar, lead[inside % 4], lambda p, d: b.brass(p, d, 1.35), 0.42, 0.12, 0.24, 0, 0.88)
        if part == 2:
            s.sing(bar, lead[inside % 4], b.whistle, 0.32, -0.1, 0.35, 0, 0.9)
            s.sing(bar, lead[inside % 4], b.vibes, 0.18, 0.28, 0.35, -12, 1.1)
        if part == 3:
            s.sing(bar, lead[inside % 4], lambda p, d: b.brass(p, d, 1.35), 0.44, 0.15, 0.24, 0, 0.88)
            s.sing(bar, lead[inside % 4], lambda p, d: b.brass(p, d, 1.2), 0.20, -0.35, 0.24, -12, 0.88)
            if inside in (1, 3, 5, 7):
                s.stab(bar, 14, chord, 1.8, 0.85)
        if bar in (7, 15, 23, 31):
            s.play(b.cuica("B4", "E5", 0.18), bar, 8, 0.18, 0.58, 0.28)
            s.play(b.cuica("E5", "A4", 0.24), bar, 11, 0.18, 0.58, 0.28)
        if bar in (15, 31):
            s.play(b.rise(8 * s.step, 500, 9_000), bar, 8, 0.28, 0.0, 0.3)
    return s.tape.master(-18.5, curve=b.SONG_CURVE)


def victory():
    """Result screen: radiant championship samba in C major."""
    s = Score(118, 16, 0.9, seed=71)
    chords = ["Cmaj9", "Am9", "Dm9", "G13", "Fmaj7", "Em7", "Dm9", "G9", "Cmaj9", "C69", "Fmaj7", "G13", "Em7", "Am9", "Dm9", "G13"]
    fanfare = [
        [(0, 2, "G5"), (2, 2, "A5"), (4, 3, "C6"), (8, 3, "E6"), (12, 4, "D6")],
        [(0, 4, "C6"), (4, 2, "A5"), (6, 4, "G5"), (10, 2, "E5"), (12, 4, "G5")],
        [(0, 3, "A5"), (3, 3, "C6"), (6, 4, "D6"), (10, 2, "E6"), (12, 4, "G6")],
        [(0, 6, "E6"), (6, 2, "D6"), (8, 4, "C6"), (12, 4, "B5")],
    ]
    for bar, chord in enumerate(chords):
        part, inside = bar // 8, bar % 8
        s.drums(bar, 1.15)
        s.beat(bar, "9475947594759475", b.shaker, 0.12, 0.36)
        s.beat(bar, "9.5.7.59.5.7.57.", b.pandeiro, 0.18, -0.4)
        s.beat(bar, TAMBORIM, b.tamborim, 0.15, 0.55)
        s.bells(bar, "h..h..l.h.l..h.l", 0.13, 0.45)
        s.beat(bar, "....9..3....9.46" if inside < 7 else "..6.9.4.6.8.9.78", b.snare, 0.24)
        s.low(bar, chord, chords[(bar + 1) % 16], 1.0, "funk")
        s.chops(bar, chord, "9.49..94..94.94.", 0.85, 0.5)
        s.comp(bar, chord, ((0, 4), (6, 2), (10, 4)), 0.78, 0.9, -0.25)
        s.sing(bar, fanfare[inside % 4], lambda p, d: b.brass(p, d, 1.4), 0.46, 0.12, 0.24, 0, 0.92)
        if part == 1:
            s.sing(bar, fanfare[inside % 4], lambda p, d: b.brass(p, d, 1.25), 0.22, -0.35, 0.24, -12, 0.92)
            s.sing(bar, fanfare[inside % 4], b.whistle, 0.18, -0.1, 0.32, 0, 0.95)
        # Sparkling bell accents on the downbeats for instant celebratory contrast.
        if inside % 2 == 0:
            top_note = CHORDS[chord][0].split()[-1]
            s.play(b.bell(b.midi(top_note) + 12, 0.9, 2.5, 1.5, 5.0), bar, 0, 0.16, 0.38, 0.35)
        if inside in (3, 7):
            s.stab(bar, 12, chord, 1.4, 0.78)
            s.stab(bar, 14, chord, 2.0, 0.88)
            s.play(b.cuica("C5", "G5", 0.2), bar, 8, 0.18, 0.6, 0.28)
            s.play(b.cuica("G5", "C5", 0.26), bar, 11, 0.18, 0.6, 0.28)
    return s.tape.master(-17.0, curve=b.SONG_CURVE)


SONGS = {
    "menu": menu,
    "lobby": lobby,
    "match": match,
    "dispute": dispute,
    "casting": casting,
    "crisis": crisis,
    "endgame": endgame,
    "victory": victory,
    "sz": baile.sz,
    "trem": trem.arrives,
    "trem_volta": trem.leaves,
}
