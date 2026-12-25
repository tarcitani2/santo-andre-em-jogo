"""Takes the sound out of a movie recorded by Godot, up to the first page that ends after so
many samples. An Ogg file is a row of pages, each one of a single stream. The player always plays
the last page whole, so the end is where a page ends and the song goes back to one turn before.

    python tools/music/ogg.py <movie.ogv> <song.ogg> <samples>"""

import struct
import sys
from pathlib import Path

LAST = 4


def _crc_table():
    table = []
    for byte in range(256):
        value = byte << 24
        for _ in range(8):
            value = ((value << 1) ^ (0x04C11DB7 if value & 0x80000000 else 0)) & 0xFFFFFFFF
        table.append(value)
    return table


CRC = _crc_table()


def _signed(page):
    page[22:26] = bytes(4)
    value = 0
    for byte in page:
        value = ((value << 8) & 0xFFFFFFFF) ^ CRC[(value >> 24) ^ byte]
    page[22:26] = struct.pack("<I", value)
    return bytes(page)


def _pages(data):
    at = 0
    while at < len(data):
        assert data[at:at + 4] == b"OggS", "not an Ogg page"
        count = data[at + 26]
        end = at + 27 + count + sum(data[at + 27:at + 27 + count])
        yield bytearray(data[at:end])
        at = end


def sound_of(movie, samples):
    kept, serial = [], None
    for page in _pages(movie):
        body = page[27 + page[26]:]
        if serial is None and body[:7] == b"\x01vorbis":
            serial = page[14:18]
        if page[14:18] != serial:
            continue
        kept.append(page)
        where = struct.unpack("<q", page[6:14])[0]
        if where >= samples:
            page[5] |= LAST
            return b"".join(_signed(it) for it in kept)
    raise SystemExit("the recording is shorter than the song")


if __name__ == "__main__":
    song = sound_of(Path(sys.argv[1]).read_bytes(), int(sys.argv[3]))
    Path(sys.argv[2]).write_bytes(song)
    print(f"{sys.argv[2]}: {len(song) / 1024:.0f} KB")
