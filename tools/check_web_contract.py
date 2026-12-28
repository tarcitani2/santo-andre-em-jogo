#!/usr/bin/env python3
"""Static contract checks for the web/ PWA against Rust protocol and commands."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from pack_web import slim

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "web"
# What a phone downloads of scripts and styles before the first screen, without compression.
MAX_CODE_BYTES = 240 * 1000


def camel_to_snake(name: str) -> str:
    return re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower()


def extract_enum_variants(path: Path, enum_name: str) -> set[str]:
    text = path.read_text(encoding="utf-8")
    m = re.search(rf"pub enum {enum_name}\s*\{{", text)
    if not m:
        raise ValueError(f"Could not find enum {enum_name} in {path}")
    idx = m.end()
    depth = 1
    while idx < len(text) and depth > 0:
        if text[idx] == "{":
            depth += 1
        elif text[idx] == "}":
            depth -= 1
        idx += 1
    body = text[m.end() : idx - 1]
    variants: set[str] = set()
    for line in body.splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("//") or stripped.startswith("#"):
            continue
        vm = re.match(r"^([A-Z][A-Za-z0-9_]*)\s*(?:\{|,|$)", stripped)
        if vm:
            variants.add(camel_to_snake(vm.group(1)))
    return variants


def main() -> int:
    errors: list[str] = []

    required = [
        "index.html",
        "manifest.webmanifest",
        "sw.js",
        "css/font.css",
        "css/tokens.css",
        "css/layout.css",
        "css/board.css",
        "css/components.css",
        "js/main.js",
        "js/dom.js",
        "js/money.js",
        "js/orders.js",
        "js/net.js",
        "js/store.js",
        "js/events_text.js",
    ]
    for rel in required:
        if not (WEB / rel).is_file():
            errors.append(f"Arquivo PWA ausente: web/{rel}")

    manifest_path = WEB / "manifest.webmanifest"
    if manifest_path.is_file():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        for icon in manifest.get("icons", []):
            src = icon.get("src", "").lstrip("/")
            if not src or not (WEB / src).is_file():
                errors.append(f"Icone do manifest ausente: web/{src}")

    # Protocol version must match crates/protocol/src/lib.rs.
    proto_rs = (ROOT / "crates" / "protocol" / "src" / "lib.rs").read_text(encoding="utf-8")
    rust_proto = re.search(r"pub const PROTOCOL_VERSION:\s*u32\s*=\s*(\d+);", proto_rs)
    net_js = (WEB / "js" / "net.js").read_text(encoding="utf-8")
    js_proto = re.search(r"export const PROTOCOL_VERSION\s*=\s*(\d+);", net_js)
    if not rust_proto or not js_proto:
        errors.append("Nao foi possivel ler PROTOCOL_VERSION em Rust ou net.js")
    elif rust_proto.group(1) != js_proto.group(1):
        errors.append(
            f"PROTOCOL_VERSION divergente: Rust={rust_proto.group(1)}, web/js/net.js={js_proto.group(1)}"
        )

    # Every action/kind sent by orders.js must exist in Rust enums.
    game_variants = extract_enum_variants(
        ROOT / "crates" / "gameplay" / "src" / "command.rs", "GameCommand"
    )
    room_variants = extract_enum_variants(
        ROOT / "crates" / "protocol" / "src" / "message.rs", "RoomCommand"
    )
    orders_js = (WEB / "js" / "orders.js").read_text(encoding="utf-8")
    used_actions = set(re.findall(r'action:\s*"([a-z_]+)"', orders_js))
    used_kinds = set(re.findall(r'kind:\s*"([a-z_]+)"', orders_js))
    missing_actions = sorted(used_actions - game_variants)
    missing_kinds = sorted(used_kinds - room_variants)
    if missing_actions:
        errors.append(f"Acoes desconhecidas em web/js/orders.js: {missing_actions}")
    if missing_kinds:
        errors.append(f"Comandos de sala desconhecidos em web/js/orders.js: {missing_kinds}")

    code = [path for folder in ("js", "css") for path in sorted((WEB / folder).rglob("*")) if path.suffix in (".js", ".css")]
    code_bytes = 0
    for path in code:
        rel = path.relative_to(WEB).as_posix()
        try:
            code_bytes += len(slim(rel, path.read_bytes()))
        except ValueError as error:
            errors.append(str(error))
    if code_bytes > MAX_CODE_BYTES:
        errors.append(f"JS e CSS empacotados passam de {MAX_CODE_BYTES // 1000} KB: {code_bytes} bytes")

    # Every relative ES module import must resolve to an existing file.
    import_pat = re.compile(r'(?:import|export)\s+(?:[^"\']*?\s+from\s+)?["\'](\.[^"\']+)["\']')
    js_files = sorted((WEB / "js").rglob("*.js"))
    for js_file in js_files:
        content = js_file.read_text(encoding="utf-8")
        for rel_import in import_pat.findall(content):
            resolved = (js_file.parent / rel_import).resolve()
            if not resolved.is_file():
                errors.append(
                    f"Import quebrado em {js_file.relative_to(ROOT)}: '{rel_import}'"
                )

    if errors:
        for err in errors:
            print(f"ERRO: {err}", file=sys.stderr)
        return 1

    print(
        f"Contrato web ok: {len(js_files)} modulos JS, {len(used_actions)} acoes, "
        f"{len(used_kinds)} comandos de sala, protocolo {js_proto.group(1)}, "
        f"{code_bytes / 1000:.1f} KB de JS e CSS."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
