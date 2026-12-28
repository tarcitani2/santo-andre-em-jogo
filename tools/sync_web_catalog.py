#!/usr/bin/env python3
"""Synchronizes web/data/*.json and web/css/font.css from the Godot files (single source of truth).

Usage:
    python tools/sync_web_catalog.py          # write web/data/*.json
    python tools/sync_web_catalog.py --check  # fail if out of date or incomplete
"""

from __future__ import annotations

import base64
import hashlib
import json
import re
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB_DATA = ROOT / "web" / "data"
FONT = ROOT / "client" / "fonts" / "trilho.ttf"
WEB_FONT = ROOT / "web" / "css" / "font.css"

REACTIONS = ["calm", "wary", "rage", "shock", "smug", "loss"]
GIFT_CODES = [
    "gift_cash",
    "gift_works",
    "gift_rents",
    "gift_card",
    "gift_coal",
    "gift_street",
]

TARGETS = {
    "fiscal_na_obra": "rival_built_street",
    "propaganda": "own_street",
    "hype_no_bairro": "own_street",
    "carona_vip": "free_street",
    "obra_parada": "rival_street",
    "fofoca_no_bairro": "rival_street",
    "greve_na_porta": "rival_street",
    "pancadao_na_calcada": "rival_street",
    "habeas_corpus": "jailed_player",
    "mao_boba": "rival_with_cards",
    "denuncia_anonima": "free_rival_player",
    "puxada_de_tapete": "free_rival_player",
    "pendurou_no_bar": "rival_player",
}


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def unescape_gd_string(raw: str) -> str:
    out: list[str] = []
    i = 0
    while i < len(raw):
        ch = raw[i]
        if ch == "\\" and i + 1 < len(raw):
            nxt = raw[i + 1]
            mapping = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\"}
            out.append(mapping.get(nxt, nxt))
            i += 2
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def extract_block(text: str, start_pattern: str, open_ch: str, close_ch: str) -> str:
    match = re.search(start_pattern, text)
    if not match:
        raise ValueError(f"Could not find block matching: {start_pattern}")
    idx = text.find(open_ch, match.end() - 1)
    if idx == -1:
        raise ValueError(f"Could not find opening '{open_ch}' after: {start_pattern}")
    depth = 0
    in_str = False
    i = idx
    while i < len(text):
        ch = text[i]
        if in_str:
            if ch == "\\" and i + 1 < len(text):
                i += 2
                continue
            if ch == '"':
                in_str = False
        else:
            if ch == "#":
                newline = text.find("\n", i)
                i = len(text) if newline == -1 else newline + 1
                continue
            if ch == '"':
                in_str = True
            elif ch == open_ch:
                depth += 1
            elif ch == close_ch:
                depth -= 1
                if depth == 0:
                    return text[idx + 1 : i]
        i += 1
    raise ValueError(f"Unclosed '{open_ch}' for: {start_pattern}")


def parse_string_dict(block: str) -> dict[str, str]:
    result: dict[str, str] = {}
    pattern = re.compile(r'"((?:\\.|[^"\\])*)"\s*:\s*"((?:\\.|[^"\\])*)"')
    for line in block.splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        m = pattern.match(stripped)
        if not m:
            raise ValueError(f"Unexpected dict entry: {stripped}")
        key = unescape_gd_string(m.group(1))
        val = unescape_gd_string(m.group(2))
        if key in result:
            raise ValueError(f"Duplicate dict key: {key}")
        result[key] = val
    return result


def parse_messages() -> dict[str, str]:
    text = read_text(ROOT / "client" / "scripts" / "text" / "messages.gd")
    block = extract_block(text, r"const BY_CODE\b[^=]*=\s*\{", "{", "}")
    messages = parse_string_dict(block)
    if not messages:
        raise ValueError("No messages extracted from messages.gd")
    return messages


def parse_palette() -> dict[str, str]:
    text = read_text(ROOT / "client" / "scripts" / "look" / "palette.gd")
    palette: dict[str, str] = {}
    for m in re.finditer(r'const\s+([A-Z_]+)\s*:=\s*Color\("([0-9a-fA-F]{6})"\)', text):
        palette[m.group(1)] = f"#{m.group(2).lower()}"
    if not palette:
        raise ValueError("No colors extracted from palette.gd")
    return palette


def split_top_level_objects(array_body: str) -> list[str]:
    objects: list[str] = []
    i = 0
    while i < len(array_body):
        ch = array_body[i]
        if ch == "#":
            newline = array_body.find("\n", i)
            i = len(array_body) if newline == -1 else newline + 1
            continue
        if ch == "{":
            depth = 0
            in_str = False
            start = i
            while i < len(array_body):
                c = array_body[i]
                if in_str:
                    if c == "\\" and i + 1 < len(array_body):
                        i += 2
                        continue
                    if c == '"':
                        in_str = False
                else:
                    if c == "#":
                        newline = array_body.find("\n", i)
                        i = len(array_body) if newline == -1 else newline + 1
                        continue
                    if c == '"':
                        in_str = True
                    elif c == "{":
                        depth += 1
                    elif c == "}":
                        depth -= 1
                        if depth == 0:
                            objects.append(array_body[start + 1 : i])
                            break
                i += 1
        i += 1
    return objects


def parse_gd_str_field(obj_text: str, field: str) -> str:
    m = re.search(rf'"{re.escape(field)}"\s*:\s*"((?:\\.|[^"\\])*)"', obj_text)
    if not m:
        raise ValueError(f"Missing string field '{field}' in object: {obj_text[:80]}")
    return unescape_gd_string(m.group(1))


def parse_cast() -> dict[str, object]:
    text = read_text(ROOT / "client" / "scripts" / "look" / "cast.gd")
    secret_match = re.search(r"const SECRET_FROM\s*:=\s*(\d+)", text)
    if not secret_match:
        raise ValueError("Missing SECRET_FROM in cast.gd")
    secret_from = int(secret_match.group(1))

    block = extract_block(text, r"const PEOPLE\b[^=]*=\s*\[", "[", "]")
    entries = split_top_level_objects(block)
    people: list[dict[str, object]] = []
    seen_slugs: set[str] = set()
    for idx, entry in enumerate(entries):
        slug = parse_gd_str_field(entry, "slug")
        if slug in seen_slugs:
            raise ValueError(f"Duplicate character slug: {slug}")
        seen_slugs.add(slug)
        color_match = re.search(r'"color"\s*:\s*Color\("([0-9a-fA-F]{6})"\)', entry)
        if not color_match:
            raise ValueError(f"Missing color for character '{slug}'")
        people.append(
            {
                "id": idx,
                "slug": slug,
                "name": parse_gd_str_field(entry, "name"),
                "short": parse_gd_str_field(entry, "short"),
                "color": f"#{color_match.group(1).lower()}",
                "tag": parse_gd_str_field(entry, "tag"),
                "note": parse_gd_str_field(entry, "note"),
                "says": parse_gd_str_field(entry, "says"),
                "secret": idx >= secret_from,
            }
        )
    if not people:
        raise ValueError("No characters extracted from cast.gd")
    return {
        "secret_from": secret_from,
        "reactions": REACTIONS,
        "people": people,
    }


def resolve_color(expr: str, palette: dict[str, str]) -> str:
    expr = expr.strip()
    m = re.fullmatch(r'Color\("([0-9a-fA-F]{6})"\)', expr)
    if m:
        return f"#{m.group(1).lower()}"
    m = re.fullmatch(r"Palette\.([A-Z_]+)", expr)
    if m and m.group(1) in palette:
        return palette[m.group(1)]
    raise ValueError(f"Cannot resolve color expression: {expr}")


def resolve_string_or_const(expr: str, consts: dict[str, str]) -> str:
    expr = expr.strip()
    m = re.fullmatch(r'"((?:\\.|[^"\\])*)"', expr)
    if m:
        return unescape_gd_string(m.group(1))
    if expr in consts:
        return consts[expr]
    raise ValueError(f"Cannot resolve string/const expression: {expr}")


def parse_string_array(block: str) -> list[str]:
    return [unescape_gd_string(m.group(1)) for m in re.finditer(r'"((?:\\.|[^"\\])*)"', block)]


def parse_family_map(text: str, const_name: str) -> dict[str, str]:
    block = extract_block(text, rf"const {const_name}\b[^=]*=\s*\{{", "{", "}")
    result: dict[str, str] = {}
    pat = re.compile(r'Family\.([A-Z]+)\s*:\s*("(?:\\.|[^"\\])*"|[^,\n}]+)')
    for m in pat.finditer(block):
        result[m.group(1).lower()] = m.group(2).strip()
    return result


def parse_cards() -> dict[str, object]:
    text = read_text(ROOT / "client" / "scripts" / "match" / "cards.gd")
    palette = parse_palette()

    fam_names_raw = parse_family_map(text, "FAMILY_NAMES")
    fam_colors_raw = parse_family_map(text, "FAMILY_COLORS")
    fam_uses_raw = parse_family_map(text, "FAMILY_USES")
    families: dict[str, dict[str, str]] = {}
    for fam, raw_name in fam_names_raw.items():
        families[fam] = {
            "name": resolve_string_or_const(raw_name, {}),
            "color": resolve_color(fam_colors_raw[fam], palette),
            "use": resolve_string_or_const(fam_uses_raw[fam], {}),
        }

    consts: dict[str, str] = {}
    for cname in ("_TURN", "_RIVAL", "_RIVAL_PLAYER"):
        m = re.search(rf'const {cname}\s*:=\s*"((?:\\.|[^"\\])*)"', text)
        if not m:
            raise ValueError(f"Missing {cname} in cards.gd")
        consts[cname] = unescape_gd_string(m.group(1))

    uses_block = extract_block(text, r"const _USES\b[^=]*=\s*\{", "{", "}")
    uses: dict[str, dict[str, str]] = {}
    use_pat = re.compile(
        r'"((?:\\.|[^"\\])*)"\s*:\s*\[\s*("(?:\\.|[^"\\])*"|[A-Za-z_][A-Za-z0-9_]*)\s*,\s*("(?:\\.|[^"\\])*"|[A-Za-z_][A-Za-z0-9_]*)\s*\]'
    )
    for m in use_pat.finditer(uses_block):
        code = unescape_gd_string(m.group(1))
        uses[code] = {
            "when": resolve_string_or_const(m.group(2), consts),
            "target_text": resolve_string_or_const(m.group(3), consts),
        }

    costs = set(parse_string_array(extract_block(text, r"const _COSTS\b[^=]*=\s*\[", "[", "]")))
    bets = set(parse_string_array(extract_block(text, r"const BETS\b[^=]*=\s*\[", "[", "]")))

    def_match = re.search(
        r"func is_defense_reaction\([^)]*\)\s*->\s*bool:\s*\n\s*return code in \[([^\]]+)\]",
        text,
    )
    if not def_match:
        raise ValueError("Could not find is_defense_reaction list in cards.gd")
    defense_reactions = set(parse_string_array(def_match.group(1)))

    need_street_match = re.search(
        r"func needs_street\([^)]*\)\s*->\s*bool:\s*\n\s*return code in \[([^\]]+)\]",
        text,
    )
    need_player_match = re.search(
        r"func needs_player\([^)]*\)\s*->\s*bool:\s*\n\s*return code in \[([^\]]+)\]",
        text,
    )
    if not need_street_match or not need_player_match:
        raise ValueError("Could not find needs_street/needs_player lists in cards.gd")
    needs_street = set(parse_string_array(need_street_match.group(1)))
    needs_player = set(parse_string_array(need_player_match.group(1)))

    faces_block = extract_block(text, r"static var _faces\b[^=]*=\s*\{", "{", "}")
    face_pat = re.compile(
        r'"((?:\\.|[^"\\])*)"\s*:\s*Face\.new\(\s*Family\.([A-Z]+)\s*,\s*'
        r'"((?:\\.|[^"\\])*)"\s*,\s*"((?:\\.|[^"\\])*)"\s*,\s*"((?:\\.|[^"\\])*)"\s*\)'
    )
    cards: dict[str, dict[str, object]] = {}
    for line in faces_block.splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        m = face_pat.match(stripped)
        if not m:
            raise ValueError(f"Unexpected face entry in cards.gd: {stripped}")
        code = unescape_gd_string(m.group(1))
        family = m.group(2).lower()
        target = TARGETS.get(code, "none")
        if (code in needs_street or code in needs_player) and target == "none":
            raise ValueError(f"Card '{code}' needs a target but is missing from TARGETS")
        if target != "none" and code not in needs_street and code not in needs_player:
            raise ValueError(f"Card '{code}' has target '{target}' but is not in needs_street/needs_player")
        entry: dict[str, object] = {
            "family": family,
            "title": unescape_gd_string(m.group(3)),
            "rule": unescape_gd_string(m.group(4)),
            "icon": unescape_gd_string(m.group(5)),
            "target": target,
            "cost": code in costs,
            "bet": code in bets,
            "defense_reaction": code in defense_reactions,
        }
        if code in uses:
            entry["when"] = uses[code]["when"]
            entry["target_text"] = uses[code]["target_text"]
        cards[code] = entry

    # Validate against all server card/event definitions.
    chance = json.loads(read_text(ROOT / "data" / "cards" / "chance.json"))
    city_events = json.loads(read_text(ROOT / "data" / "cards" / "city_events.json"))
    seasons = json.loads(read_text(ROOT / "data" / "cards" / "seasons.json"))
    required_codes: set[str] = set(GIFT_CODES)
    for item in chance:
        required_codes.add(item["code"])
    for item in city_events:
        required_codes.add(item["code"])
    for season in seasons:
        for item in season["cards"]:
            required_codes.add(item["code"])
        required_codes.add(season["event"]["code"])

    missing = sorted(required_codes - set(cards.keys()))
    if missing:
        raise ValueError(f"Missing card definitions in web catalog: {missing}")

    return {"families": families, "cards": cards}


def parse_seasons() -> dict[str, str]:
    text = read_text(ROOT / "client" / "scripts" / "text" / "season_text.gd")
    block = extract_block(text, r"const GREETINGS\b[^=]*=\s*\{", "{", "}")
    greetings = parse_string_dict(block)
    seasons_data = json.loads(read_text(ROOT / "data" / "cards" / "seasons.json"))
    missing = sorted({s["code"] for s in seasons_data} - set(greetings.keys()))
    if missing:
        raise ValueError(f"Missing season greetings in season_text.gd: {missing}")
    return greetings


def font_css(ttf: bytes) -> str:
    """The game's own letters as a WOFF inside the stylesheet: the server needs no new file type."""
    count = struct.unpack(">H", ttf[4:6])[0]
    entries: list[bytes] = []
    blob = bytearray()
    start = 44 + 20 * count
    for index in range(count):
        tag, checksum, offset, length = struct.unpack(">4sIII", ttf[12 + 16 * index : 28 + 16 * index])
        raw = ttf[offset : offset + length]
        packed = zlib.compress(raw, 9)
        data = packed if len(packed) < length else raw
        entries.append(struct.pack(">4sIIII", tag, start + len(blob), len(data), length, checksum))
        blob += data + b"\0" * (-len(data) % 4)
    header = struct.pack(
        ">4s4sIHHIHHIIIII", b"wOFF", ttf[:4], start + len(blob), count, 0, len(ttf), 1, 0, 0, 0, 0, 0, 0
    )
    code = base64.b64encode(header + b"".join(entries) + bytes(blob)).decode("ascii")
    return (
        f"{font_stamp(ttf)}\n"
        '@font-face {\n  font-family: "Trilho";\n  font-display: block;\n'
        f'  src: url("data:font/woff;base64,{code}") format("woff");\n}}\n'
    )


def font_stamp(ttf: bytes) -> str:
    digest = hashlib.sha256(ttf).hexdigest()
    return f"/* Generated by tools/sync_web_catalog.py from client/fonts/trilho.ttf {digest} */"


def dump_json(obj: object) -> str:
    return json.dumps(obj, ensure_ascii=False, indent=2) + "\n"


def main() -> int:
    check_only = "--check" in sys.argv[1:]
    unknown_args = [a for a in sys.argv[1:] if a != "--check"]
    if unknown_args:
        print(f"Unknown arguments: {unknown_args}", file=sys.stderr)
        return 2

    outputs = {
        "messages.json": dump_json(parse_messages()),
        "cast.json": dump_json(parse_cast()),
        "cards.json": dump_json(parse_cards()),
        "seasons.json": dump_json(parse_seasons()),
    }

    ttf = FONT.read_bytes()
    if check_only:
        stale: list[str] = []
        # Only the stamp: another zlib may pack the same letters in other bytes.
        if not WEB_FONT.is_file() or not WEB_FONT.read_text(encoding="utf-8").startswith(font_stamp(ttf)):
            stale.append("css/font.css (desatualizado)")
        for name, expected in outputs.items():
            path = WEB_DATA / name
            if not path.is_file():
                stale.append(f"{name} (ausente)")
            elif path.read_text(encoding="utf-8") != expected:
                stale.append(f"{name} (desatualizado)")
        if stale:
            print(
                "Catalogo web fora de sincronia: "
                + ", ".join(stale)
                + ". Rode: .\\dev.cmd web-sync",
                file=sys.stderr,
            )
            return 1
        print(f"Catalogo web ok: {len(outputs)} arquivos e a fonte em sincronia.")
        return 0

    WEB_DATA.mkdir(parents=True, exist_ok=True)
    for name, content in outputs.items():
        (WEB_DATA / name).write_text(content, encoding="utf-8", newline="\n")
    WEB_FONT.write_text(font_css(ttf), encoding="utf-8", newline="\n")
    print(f"Catalogo web gerado: {', '.join(outputs.keys())} em {WEB_DATA}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
