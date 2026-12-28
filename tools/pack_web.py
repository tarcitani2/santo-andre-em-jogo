#!/usr/bin/env python3
"""Packs the web/ PWA directory into a single flat SAWEB001 archive, with slimmer JS and CSS.

Usage:
    python tools/pack_web.py <web_dir> <output_pak>
    python tools/pack_web.py <web_dir> <output_folder> --folder   (loose files, for ponto/)
"""

from __future__ import annotations

import struct
import sys
from pathlib import Path

MAGIC = b"SAWEB001"
ALLOWED_EXTS = {
    ".html",
    ".js",
    ".css",
    ".json",
    ".webmanifest",
    ".svg",
    ".png",
    ".webp",
    ".ico",
}
REQUIRED_FILES = {
    "index.html",
    "manifest.webmanifest",
    "sw.js",
    "js/main.js",
    "data/messages.json",
}
MAX_FILE_BYTES = 4 * 1024 * 1024
MAX_PACK_BYTES = 16 * 1024 * 1024


def slim(rel: str, data: bytes) -> bytes:
    """Leaves out of scripts and styles what only helps people: indentation and comment lines.

    Line breaks stay, so nothing changes meaning. Anything that this simple reading could get
    wrong stops the packing.
    """
    if not rel.endswith((".js", ".css")):
        return data
    kept: list[str] = []
    in_comment = False
    for number, line in enumerate(data.decode("utf-8").splitlines(), 1):
        text = line.strip()
        if in_comment or text.startswith("/*"):
            in_comment = "*/" not in text
            if not in_comment and not text.endswith("*/"):
                raise ValueError(f"{rel}:{number}: code after a comment on the same line")
            continue
        if not text or (rel.endswith(".js") and text.startswith("//")):
            continue
        if text.count("`") % 2:
            raise ValueError(f"{rel}:{number}: template literal over more than one line")
        kept.append(text)
    return ("\n".join(kept) + "\n").encode("utf-8")


def main() -> int:
    as_folder = sys.argv[3:] == ["--folder"]
    if len(sys.argv) != 3 and not as_folder:
        print("Usage: python tools/pack_web.py <web_dir> <output> [--folder]", file=sys.stderr)
        return 2

    web_dir = Path(sys.argv[1]).resolve()
    output = Path(sys.argv[2]).resolve()
    if not web_dir.is_dir():
        print(f"Diretorio web nao encontrado: {web_dir}", file=sys.stderr)
        return 1

    entries: list[tuple[str, bytes]] = []
    for path in web_dir.rglob("*"):
        if not path.is_file():
            continue
        if path.suffix.lower() not in ALLOWED_EXTS:
            continue
        rel = path.relative_to(web_dir).as_posix()
        for segment in rel.split("/"):
            if not segment or segment in (".", ".."):
                raise ValueError(f"Invalid relative segment in {rel}")
            if not all(ch.isalnum() or ch in "._-" for ch in segment):
                raise ValueError(f"Disallowed character in path: {rel}")
        data = slim(rel, path.read_bytes())
        if len(data) > MAX_FILE_BYTES:
            raise ValueError(f"File too large for web pack: {rel} ({len(data)} bytes)")
        entries.append((rel, data))

    present = {rel for rel, _ in entries}
    missing = sorted(REQUIRED_FILES - present)
    if missing:
        print(f"Arquivos obrigatorios ausentes no pacote web: {missing}", file=sys.stderr)
        return 1

    if as_folder:
        for rel, data in entries:
            target = output / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
        print(f"Pagina web ok: {len(entries)} arquivos em {output}")
        return 0

    # Stable binary assets first to maximize 256 KiB delta-update deduplication.
    entries.sort(key=lambda item: (0 if item[0].startswith(("art/", "icons/")) else 1, item[0]))

    buf = bytearray()
    buf.extend(MAGIC)
    buf.extend(struct.pack(">I", len(entries)))
    for rel, data in entries:
        rel_bytes = rel.encode("utf-8")
        if len(rel_bytes) > 65535:
            raise ValueError(f"Path too long: {rel}")
        buf.extend(struct.pack(">H", len(rel_bytes)))
        buf.extend(rel_bytes)
        buf.extend(struct.pack(">I", len(data)))
        buf.extend(data)

    if len(buf) > MAX_PACK_BYTES:
        print(f"Pacote web excede 16 MiB: {len(buf)} bytes", file=sys.stderr)
        return 1

    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(buf)
    mb = len(buf) / (1024 * 1024)
    print(f"Pacote web ok: {len(entries)} arquivos ({mb:.2f} MB) em {output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
