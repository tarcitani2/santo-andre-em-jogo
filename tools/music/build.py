"""Writes the songs and the voice of the menus.

    python tools/music/build.py <folder>            everything as WAV
    python tools/music/build.py <folder> menu ...   only these songs, or `natal` and the other holidays

`tools/music/record.ps1` runs this and turns the songs into Ogg. Needs numpy."""

import sys
import time
import wave
from pathlib import Path

import band
import epocas
import keys
import songs
import trem


def save(path, sound):
    data = (band.np.clip(sound, -1, 1) * 32_767).astype("<i2")
    with wave.open(str(path), "wb") as file:
        file.setnchannels(sound.ndim)
        file.setsampwidth(2)
        file.setframerate(band.RATE)
        file.writeframes(data.tobytes())
    level = 20 * band.np.log10(band.np.sqrt((sound ** 2).mean()) + 1e-12)
    print(f"{path.name}: {len(sound) / band.RATE:.3f} s, {len(sound)} samples, RMS {level:.1f} dB, peak {abs(sound).max():.2f}")


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    (folder / "menu_keys").mkdir(parents=True, exist_ok=True)
    wanted = sys.argv[2:] or list(songs.SONGS) + ["keys", "gifts"]
    for name in wanted:
        started = time.time()
        if name == "keys":
            for role, sound in keys.all_keys().items():
                save(folder / "menu_keys" / f"{role}.wav", sound)
        elif name == "gifts":
            # Effects of the board, which have one channel.
            for effect, sound in (("gift", trem.present()), ("gift_land", trem.landed())):
                save(folder / f"{effect}.wav", sound)
        else:
            save(folder / f"{name}.wav", (songs.SONGS | epocas.SONGS)[name]())
        print(f"  {time.time() - started:.1f} s")
