"""The voice of the menus: small bells, wood and a hint of the band, in the key of the songs."""

import band as b


def _clip(seconds, notes, loudness=-20.0):
    """Notes are `(sound, when, level, pan, room)`."""
    tape = b.Tape(seconds, False)
    for sound, at, *rest in notes:
        tape.add(sound, at, *rest)
    done = tape.master(loudness, 0.9)
    done[-2_400:] *= b.np.linspace(1, 0, 2_400)[:, None]
    return done


def _run(pitches, gap, long=0.5, level=0.5, start=0.0, **shape):
    return [(b.bell(p, long, **shape), start + gap * i, level, -0.3 + 0.6 * i / max(1, len(pitches) - 1), 0.3) for i, p in enumerate(pitches)]


def all_keys():
    soft = {"ratio": 2.0, "edge": 0.8, "fade": 11.0}
    glass = {"ratio": 3.5, "edge": 1.4, "fade": 7.0}
    chord = "A4 C5 E5 G5 B5".split()
    return {
        # Under the mouse, dozens of times a minute: almost nothing.
        "cursor": _clip(0.16, [(b.bell("E6", 0.1, 2.0, 0.6, 38.0), 0, 0.5, 0, 0.1), (b.tamborim(0.05), 0, 0.12, 0, 0)], -27),
        "select": _clip(0.4, _run(["A5", "E6"], 0.055, 0.3, **soft), -22),
        "choose": _clip(0.4, [(b.tamborim(), 0, 0.3, 0, 0.1)] + _run(["E5", "B5"], 0.045, 0.3, start=0.01, **soft), -22),
        "confirm": _clip(0.9, [(b.agogo(False), 0, 0.5, -0.2, 0.2), (b.agogo(True), 0.09, 0.55, 0.2, 0.25)] + _run(["A5", "C6", "E6", "B6"], 0.045, 0.6, 0.3, 0.09, **glass), -20),
        "back": _clip(0.4, _run(["E6", "A5"], 0.06, 0.28, **soft), -23),
        "denied": _clip(0.4, [(b.bass("A2", 0.12), 0, 0.8, 0, 0.05), (b.bass("G#2", 0.22), 0.12, 0.8, 0, 0.05), (b.tamborim(), 0, 0.3, 0, 0.1), (b.tamborim(), 0.12, 0.3, 0, 0.1)], -21),
        "open": _clip(0.7, [(b.rise(0.2), 0, 0.35, 0, 0.1)] + _run(["A4", "E5", "G5", "B5"], 0.04, 0.5, 0.42, 0.12, **glass), -22),
        "character": _clip(1.4, [(b.cuica("A4", "E5", 0.2), 0, 0.45, 0.3, 0.2)] + [(b.brass(p, 0.32), 0.2 + 0.0 * i, 0.3, -0.4 + 0.25 * i, 0.25) for i, p in enumerate(chord[:4])] + [(b.brass(b.midi(p) + 2, 0.55), 0.46, 0.3, -0.4 + 0.25 * i, 0.3) for i, p in enumerate(chord[:4])] + [(b.surdo(), 0.2, 0.6), (b.surdo(), 0.46, 0.8)], -19),
        "ready": _clip(0.8, [(b.surdo(90, 0.25, 14), 0, 0.5, 0, 0.1)] + _run(["C5", "E5", "A5"], 0.07, 0.55, 0.45, **glass), -20),
        "all_ready": _clip(1.8, _run(["A4", "C5", "E5", "A5", "C6", "E6"], 0.075, 0.9, 0.4, **glass) + [(b.brass(p, 0.8), 0.45, 0.28, -0.4 + 0.2 * i, 0.3) for i, p in enumerate(chord)] + [(b.surdo(), 0.45, 0.8), (b.pandeiro(), 0.45, 0.4), (b.pandeiro(), 0.6, 0.3), (b.pandeiro(), 0.75, 0.35)], -18.5),
        "room": _clip(1.6, [(b.rise(0.35), 0, 0.3, 0, 0.1)] + [(b.rhodes(p, 1.1), 0.3 + 0.03 * i, 0.4, -0.4 + 0.2 * i, 0.35) for i, p in enumerate(chord)] + _run(["E6", "B6"], 0.09, 0.8, 0.22, 0.45, **glass), -21),
        "start": _clip(2.4, [(b.rise(0.5), 0, 0.5, 0, 0.15), (b.whistle("E6", 0.16), 0.0, 0.3, 0.2, 0.3), (b.whistle("A6", 0.3), 0.2, 0.3, 0.2, 0.3)]
            + [(b.surdo(60, 0.7, 5), 0.5, 1.0), (b.snare(), 0.5, 0.5), (b.surdo(), 0.86, 0.6), (b.surdo(60, 0.8, 4.5), 1.04, 1.0), (b.snare(), 1.04, 0.5)]
            + [(b.brass(b.midi(p), 0.2), 0.5, 0.3, -0.4 + 0.2 * i, 0.3) for i, p in enumerate(chord)] + [(b.brass(b.midi(p), 0.9), 1.04, 0.32, -0.4 + 0.2 * i, 0.35) for i, p in enumerate("A4 C5 E5 A5 C6".split())], -17.5),
    }
