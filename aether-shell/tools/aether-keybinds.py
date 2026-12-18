#!/usr/bin/env python3
"""
AetherShell Keybind Cheat Sheet Parser.
Queries live `hyprctl binds -j` and categorizes every active Hyprland & AetherShell shortcut.
"""

import json
import subprocess
import sys

MOD_MAP = [
    (64, "SUPER"),
    (4, "CTRL"),
    (8, "ALT"),
    (1, "SHIFT"),
]

FRIENDLY_ACTIONS = {
    "aether ipc launcher toggle": ("AetherShell", "Toggle Spotlight Launcher"),
    "aether ipc dashboard toggle": ("AetherShell", "Toggle Slide-Down Dashboard"),
    "aether ipc control-center toggle": ("AetherShell", "Toggle Control Center"),
    "aether ipc clipboard toggle": ("AetherShell", "Toggle Rich Clipboard History"),
    "aether ipc wallpaper open": ("AetherShell", "Open Visual Wallpaper Picker"),
    "aether ipc keybinds toggle": ("AetherShell", "Toggle Keybind Cheat Sheet"),
    "aether ipc settings toggle": ("AetherShell", "Open AetherShell Settings"),
    "aether ipc gamemode toggle": ("Modes", "Toggle Game Mode (Zero Blur/Anim)"),
    "aether ipc monolith toggle": ("Modes", "Toggle Monolith Focus Mode"),
    "aether ipc lock": ("System", "Lock Session (AetherShell Lock)"),
    "aether ipc screenshot region": ("Capture", "Region Screenshot (Grim + Satty)"),
    "aether ipc screenshot full": ("Capture", "Full-Screen Screenshot"),
    "aether ipc record toggle": ("Capture", "Toggle Screen Recording"),
    "aether zoom in": ("Display", "Display Zoom In"),
    "aether zoom out": ("Display", "Display Zoom Out"),
    "aether zoom reset": ("Display", "Reset Display Zoom (1.0x)"),
    "aether reload": ("AetherShell", "Hot-Reload AetherShell"),
}


def decode_mods(mask: int) -> list[str]:
    out = []
    for bit, name in MOD_MAP:
        if mask & bit:
            out.append(name)
    return out


def classify(dispatcher: str, arg: str, desc: str, key: str = "") -> tuple[str, str]:
    dl = desc.lower()
    if desc:
        if any(k in dl for k in ("game mode", "monolith")):
            return "Modes", desc
        if any(k in dl for k in ("screenshot", "record")):
            return "Capture", desc
        if "zoom" in dl:
            return "Display", desc
        if any(k in dl for k in ("volume", "brightness", "audio", "mic", "media")):
            return "Media & Hardware", desc
        if "workspace" in dl:
            return "Workspaces", desc
        if "lock" in dl:
            return "System", desc
        return "AetherShell", desc
    for needle, pair in FRIENDLY_ACTIONS.items():
        if needle in arg:
            return pair
    if "focus" in dispatcher:
        return "Windows", f"Focus Window ({key})"
    if "resize" in dispatcher:
        return "Windows", f"Resize Window ({key})"
    if "move" in dispatcher:
        return "Windows", f"Move Window ({key})"
    if "close" in dispatcher:
        return "Windows", "Close Active Window"
    if "fullscreen" in dispatcher:
        return "Windows", "Toggle Fullscreen / Maximize"
    if "float" in dispatcher:
        return "Windows", "Toggle Floating Window"
    if "drag" in dispatcher:
        return "Windows", "Drag Window (Mouse)"
    if "XF86Audio" in key:
        return "Media & Hardware", key.replace("XF86Audio", "Media ")
    if "XF86MonBrightness" in key:
        return "Media & Hardware", key.replace("XF86Mon", "")
    return "System", f"{dispatcher}".replace("HL.Dispatcher(", "").rstrip(")")


def main():
    try:
        raw = subprocess.check_output(["hyprctl", "binds", "-j"], text=True, timeout=3)
        binds = json.loads(raw)
    except Exception:
        binds = []

    seen = set()
    items = []
    for b in binds:
        mods = decode_mods(int(b.get("modmask", 0)))
        key = b.get("key") or ""
        if not key:
            continue
        combo = " + ".join(mods + [key])
        dispatcher = b.get("dispatcher", "")
        arg = b.get("arg", "")
        desc = b.get("description", "")
        sig = (combo, dispatcher, arg)
        if sig in seen:
            continue
        seen.add(sig)
        cat, label = classify(dispatcher, arg, desc, key)
        items.append({
            "combo": combo,
            "mods": mods,
            "key": key,
            "category": cat,
            "description": label,
            "command": f"{dispatcher} {arg}".strip(),
        })

    order = {"AetherShell": 0, "Modes": 1, "Capture": 2, "Display": 3, "Media & Hardware": 4, "Windows": 5, "Workspaces": 6, "System": 7}
    items.sort(key=lambda x: (order.get(x["category"], 9), x["combo"]))
    print(json.dumps(items))


if __name__ == "__main__":
    main()
