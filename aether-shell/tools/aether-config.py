#!/usr/bin/env python3
"""
AetherShell Single-Source Config Manager (Noctalia-style).
Handles TOML <-> JSON atomic sync, dotted-key live edits, versioned preset
snapshots, preset export/import, and 1-click rollback.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import tomllib
from datetime import datetime
from pathlib import Path

CONFIG_DIR = Path.home() / ".config" / "aether-shell"
TOML_PATH = CONFIG_DIR / "config.toml"
JSON_PATH = CONFIG_DIR / "config.json"
SNAPSHOT_DIR = CONFIG_DIR / "presets" / "snapshots"


def _format_toml_value(val) -> str:
    if isinstance(val, bool):
        return "true" if val else "false"
    if isinstance(val, int):
        return str(val)
    if isinstance(val, float):
        return f"{val:.4g}" if "." in f"{val}" else f"{val}.0"
    if isinstance(val, str):
        escaped = val.replace("\\", "\\\\").replace('"', '\\"')
        return f'"{escaped}"'
    if isinstance(val, list):
        items = ", ".join(_format_toml_value(x) for x in val)
        return f"[{items}]"
    raise TypeError(f"Unsupported TOML value: {type(val)}")


def dump_toml(data: dict) -> str:
    lines = [
        "# AetherShell Single-Source Configuration (Hot-Reloaded)",
        "# Managed cleanly by aether-config.py and Settings UI (SUPER+,)",
        "",
    ]

    def write_table(prefix: str, tbl: dict):
        scalars = {}
        subtables = {}
        for k, v in tbl.items():
            if isinstance(v, dict):
                subtables[k] = v
            else:
                scalars[k] = v
        if prefix:
            lines.append(f"[{prefix}]")
        for k, v in scalars.items():
            lines.append(f"{k} = {_format_toml_value(v)}")
        if prefix or scalars:
            lines.append("")
        for k, v in subtables.items():
            sub_prefix = f"{prefix}.{k}" if prefix else k
            write_table(sub_prefix, v)

    write_table("", data)
    return "\n".join(lines).rstrip() + "\n"


def atomic_write(path: Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix=f".{path.name}.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, path)
    except Exception:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise


def load_config() -> dict:
    with open(TOML_PATH, "rb") as f:
        return tomllib.load(f)


def sync_to_json(data: dict | None = None) -> dict:
    if data is None:
        data = load_config()
    atomic_write(JSON_PATH, json.dumps(data, indent=2) + "\n")
    return data


def save_config(data: dict):
    atomic_write(TOML_PATH, dump_toml(data))
    sync_to_json(data)


def set_dotted(data: dict, dotted_key: str, raw_val: str):
    parts = dotted_key.split(".")
    cur = data
    for p in parts[:-1]:
        if p not in cur or not isinstance(cur[p], dict):
            cur[p] = {}
        cur = cur[p]
    try:
        parsed = json.loads(raw_val)
    except Exception:
        parsed = raw_val
    cur[parts[-1]] = parsed


def get_dotted(data: dict, dotted_key: str):
    cur = data
    for p in dotted_key.split("."):
        if isinstance(cur, dict) and p in cur:
            cur = cur[p]
        else:
            return None
    return cur


def create_snapshot(label: str = "manual") -> str:
    SNAPSHOT_DIR.mkdir(parents=True, exist_ok=True)
    safe = "".join(c if c.isalnum() or c in "-_" else "_" for c in label)[:32]
    ts = datetime.now().strftime("%Y%m%d-%H%M%S")
    snap = SNAPSHOT_DIR / f"{ts}_{safe}.toml"
    shutil.copy2(TOML_PATH, snap)
    # Keep last 25 snapshots for NVMe hygiene
    snaps = sorted(SNAPSHOT_DIR.glob("*.toml"))
    for old in snaps[:-25]:
        old.unlink(missing_ok=True)
    return snap.name


def list_snapshots() -> list[dict]:
    SNAPSHOT_DIR.mkdir(parents=True, exist_ok=True)
    out = []
    for p in sorted(SNAPSHOT_DIR.glob("*.toml"), reverse=True):
        st = p.stat()
        out.append({
            "name": p.name,
            "path": str(p),
            "mtime": int(st.st_mtime),
            "size": st.st_size,
        })
    return out


def sync_hypr_rounding(rounding: int):
    if (Path.home() / ".config" / "hypr" / "hyprland.lua").exists():
        subprocess.run(["hyprctl", "eval", f"hl.config({{ decoration = {{ rounding = {int(rounding)} }} }})"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        subprocess.run(["hyprctl", "keyword", "decoration:rounding", str(int(rounding))],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def restore_snapshot(name: str = "") -> str:
    snaps = list_snapshots()
    if not snaps:
        raise FileNotFoundError("No snapshots available")
    target = None
    if not name or name == "latest":
        target = Path(snaps[0]["path"])
    else:
        cand = SNAPSHOT_DIR / name
        if cand.exists():
            target = cand
        else:
            for s in snaps:
                if name in s["name"]:
                    target = Path(s["path"])
                    break
    if not target or not target.exists():
        raise FileNotFoundError(f"Snapshot not found: {name}")
    shutil.copy2(target, TOML_PATH)
    data = sync_to_json()
    # Sync Hyprland rounding
    rounding = data.get("general", {}).get("rounding", 14)
    sync_hypr_rounding(rounding)
    return target.name


def main():
    if len(sys.argv) < 2:
        sync_to_json()
        return

    cmd = sys.argv[1]
    if cmd == "sync":
        sync_to_json()
        print("synced")
    elif cmd == "get":
        data = load_config()
        val = get_dotted(data, sys.argv[2])
        print(json.dumps(val))
    elif cmd == "set":
        data = load_config()
        set_dotted(data, sys.argv[2], sys.argv[3])
        save_config(data)
        if sys.argv[2] == "general.rounding":
            sync_hypr_rounding(get_dotted(data, "general.rounding"))
        print("ok")
    elif cmd == "write-json":
        payload = json.loads(sys.stdin.read())
        save_config(payload)
        rounding = payload.get("general", {}).get("rounding", 14)
        sync_hypr_rounding(rounding)
        print("ok")
    elif cmd == "snapshot":
        label = sys.argv[2] if len(sys.argv) > 2 else "manual"
        print(create_snapshot(label))
    elif cmd == "snapshots":
        print(json.dumps(list_snapshots()))
    elif cmd == "rollback":
        name = sys.argv[2] if len(sys.argv) > 2 else "latest"
        print(restore_snapshot(name))
    elif cmd == "export":
        dest = Path(os.path.expanduser(sys.argv[2]))
        shutil.copy2(TOML_PATH, dest)
        print(str(dest))
    elif cmd == "import":
        src = Path(os.path.expanduser(sys.argv[2]))
        with open(src, "rb") as f:
            data = tomllib.load(f)
        create_snapshot("pre-import")
        save_config(data)
        print("imported")
    else:
        print(f"Unknown command: {cmd}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
