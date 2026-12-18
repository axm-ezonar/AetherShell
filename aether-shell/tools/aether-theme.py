#!/usr/bin/env python3
"""
AetherShell Dynamic Color Engine (Matugen 4.2 Material 3 Expressive + Curated Presets).
Atomically themes: AetherShell, Hyprland borders, Kitty, Ghostty, GTK3/GTK4, and Qt6ct.
"""

import json
import os
import re
import signal
import subprocess
import sys
import tempfile
from pathlib import Path

CONFIG_DIR = Path.home() / ".config" / "aether-shell"
THEME_JSON = CONFIG_DIR / "theme.json"
HYPR_COLORS_LUA = Path.home() / ".config" / "hypr" / "conf.d" / "aether-colors.lua"
VIDEO_EXTS = {".mp4", ".webm", ".mkv", ".mov", ".m4v"}

PRESETS = {
    "catppuccin": {
        "dark": {
            "background": "#1e1e2e", "surface": "#1e1e2e", "surface_dim": "#181825",
            "surface_container_lowest": "#11111b", "surface_container_low": "#181825",
            "surface_container": "#1e1e2e", "surface_container_high": "#313244",
            "surface_container_highest": "#45475a",
            "primary": "#cba6f7", "on_primary": "#11111b",
            "primary_container": "#453363", "on_primary_container": "#f2e7fe",
            "secondary": "#89b4fa", "on_secondary": "#11111b",
            "secondary_container": "#283959", "on_secondary_container": "#dbe9ff",
            "tertiary": "#f5c2e7", "on_tertiary": "#11111b",
            "tertiary_container": "#54324c", "on_tertiary_container": "#ffe6f7",
            "error": "#f38ba8", "on_error": "#11111b",
            "error_container": "#5b2434", "on_error_container": "#ffd9e2",
            "on_surface": "#cdd6f4", "on_surface_variant": "#a6adc8",
            "outline": "#6c7086", "outline_variant": "#45475a",
            "inverse_surface": "#cdd6f4", "inverse_on_surface": "#1e1e2e",
            "inverse_primary": "#8839ef", "shadow": "#000000", "scrim": "#000000",
        },
        "light": {
            "background": "#eff1f5", "surface": "#eff1f5", "surface_dim": "#dce0e8",
            "surface_container_lowest": "#ffffff", "surface_container_low": "#e6e9ef",
            "surface_container": "#dce0e8", "surface_container_high": "#ccd0da",
            "surface_container_highest": "#bcc0cc",
            "primary": "#8839ef", "on_primary": "#ffffff",
            "primary_container": "#e9d5ff", "on_primary_container": "#3b0764",
            "secondary": "#1e66f5", "on_secondary": "#ffffff",
            "secondary_container": "#dbeafe", "on_secondary_container": "#1e3a8a",
            "tertiary": "#ea76cb", "on_tertiary": "#ffffff",
            "tertiary_container": "#fce7f3", "on_tertiary_container": "#701a57",
            "error": "#d20f39", "on_error": "#ffffff",
            "error_container": "#ffe4e6", "on_error_container": "#881337",
            "on_surface": "#4c4f69", "on_surface_variant": "#6c6f85",
            "outline": "#8c8fa1", "outline_variant": "#bcc0cc",
            "inverse_surface": "#303446", "inverse_on_surface": "#eff1f5",
            "inverse_primary": "#cba6f7", "shadow": "#000000", "scrim": "#000000",
        },
    },
    "nord": {
        "dark": {
            "background": "#2e3440", "surface": "#2e3440", "surface_dim": "#242933",
            "surface_container_lowest": "#1f242d", "surface_container_low": "#292e39",
            "surface_container": "#3b4252", "surface_container_high": "#434c5e",
            "surface_container_highest": "#4c566a",
            "primary": "#88c0d0", "on_primary": "#1f242d",
            "primary_container": "#2f4e59", "on_primary_container": "#d8f3fa",
            "secondary": "#81a1c1", "on_secondary": "#1f242d",
            "secondary_container": "#2e3f52", "on_secondary_container": "#dce9f7",
            "tertiary": "#b48ead", "on_tertiary": "#1f242d",
            "tertiary_container": "#4b3848", "on_tertiary_container": "#f5e6f2",
            "error": "#bf616a", "on_error": "#1f242d",
            "error_container": "#54272c", "on_error_container": "#ffdce0",
            "on_surface": "#eceff4", "on_surface_variant": "#d8dee9",
            "outline": "#616e88", "outline_variant": "#4c566a",
            "inverse_surface": "#eceff4", "inverse_on_surface": "#2e3440",
            "inverse_primary": "#5e81ac", "shadow": "#000000", "scrim": "#000000",
        },
        "light": {
            "background": "#eceff4", "surface": "#eceff4", "surface_dim": "#d8dee9",
            "surface_container_lowest": "#ffffff", "surface_container_low": "#e5e9f0",
            "surface_container": "#d8dee9", "surface_container_high": "#cbd3e1",
            "surface_container_highest": "#bfc9db",
            "primary": "#5e81ac", "on_primary": "#ffffff",
            "primary_container": "#d6e4f5", "on_primary_container": "#1d3557",
            "secondary": "#4c758a", "on_secondary": "#ffffff",
            "secondary_container": "#d1eaf5", "on_secondary_container": "#153645",
            "tertiary": "#8c6285", "on_tertiary": "#ffffff",
            "tertiary_container": "#f0dce9", "on_tertiary_container": "#42203b",
            "error": "#bf616a", "on_error": "#ffffff",
            "error_container": "#f9dfe2", "on_error_container": "#5c1b22",
            "on_surface": "#2e3440", "on_surface_variant": "#4c566a",
            "outline": "#7b88a1", "outline_variant": "#cbd3e1",
            "inverse_surface": "#2e3440", "inverse_on_surface": "#eceff4",
            "inverse_primary": "#88c0d0", "shadow": "#000000", "scrim": "#000000",
        },
    },
    "rose-pine": {
        "dark": {
            "background": "#191724", "surface": "#191724", "surface_dim": "#14121d",
            "surface_container_lowest": "#100e17", "surface_container_low": "#1f1d2e",
            "surface_container": "#26233a", "surface_container_high": "#312d4a",
            "surface_container_highest": "#403d52",
            "primary": "#ebbcba", "on_primary": "#191724",
            "primary_container": "#593b3a", "on_primary_container": "#ffeceb",
            "secondary": "#c4a7e7", "on_secondary": "#191724",
            "secondary_container": "#423359", "on_secondary_container": "#f0e5ff",
            "tertiary": "#9ccfd8", "on_tertiary": "#191724",
            "tertiary_container": "#2c4c52", "on_tertiary_container": "#dcf8fc",
            "error": "#eb6f92", "on_error": "#191724",
            "error_container": "#5e2133", "on_error_container": "#ffd9e4",
            "on_surface": "#e0def4", "on_surface_variant": "#908caa",
            "outline": "#6e6a86", "outline_variant": "#403d52",
            "inverse_surface": "#e0def4", "inverse_on_surface": "#191724",
            "inverse_primary": "#b4637a", "shadow": "#000000", "scrim": "#000000",
        },
        "light": {
            "background": "#faf4ed", "surface": "#faf4ed", "surface_dim": "#f2e9e1",
            "surface_container_lowest": "#ffffff", "surface_container_low": "#f4ede8",
            "surface_container": "#dfdad9", "surface_container_high": "#cecacd",
            "surface_container_highest": "#bdb8be",
            "primary": "#d7827e", "on_primary": "#ffffff",
            "primary_container": "#fae0de", "on_primary_container": "#5c211e",
            "secondary": "#907aa9", "on_secondary": "#ffffff",
            "secondary_container": "#ece4f5", "on_secondary_container": "#362547",
            "tertiary": "#56949f", "on_tertiary": "#ffffff",
            "tertiary_container": "#d9edf0", "on_tertiary_container": "#184047",
            "error": "#b4637a", "on_error": "#ffffff",
            "error_container": "#f7dde4", "on_error_container": "#521a2b",
            "on_surface": "#575279", "on_surface_variant": "#797593",
            "outline": "#9893a5", "outline_variant": "#cecacd",
            "inverse_surface": "#26233a", "inverse_on_surface": "#faf4ed",
            "inverse_primary": "#ebbcba", "shadow": "#000000", "scrim": "#000000",
        },
    },
    "monolith": {
        "dark": {
            "background": "#0a0a0c", "surface": "#0a0a0c", "surface_dim": "#050507",
            "surface_container_lowest": "#000000", "surface_container_low": "#111114",
            "surface_container": "#18181c", "surface_container_high": "#222228",
            "surface_container_highest": "#2e2e36",
            "primary": "#f4f4f6", "on_primary": "#0a0a0c",
            "primary_container": "#2d2d34", "on_primary_container": "#ffffff",
            "secondary": "#a1a1aa", "on_secondary": "#0a0a0c",
            "secondary_container": "#27272a", "on_secondary_container": "#e4e4e7",
            "tertiary": "#71717a", "on_tertiary": "#ffffff",
            "tertiary_container": "#27272a", "on_tertiary_container": "#d4d4d8",
            "error": "#ff453a", "on_error": "#0a0a0c",
            "error_container": "#4a1210", "on_error_container": "#ffd6d3",
            "on_surface": "#fafafa", "on_surface_variant": "#a1a1aa",
            "outline": "#52525b", "outline_variant": "#27272a",
            "inverse_surface": "#fafafa", "inverse_on_surface": "#0a0a0c",
            "inverse_primary": "#18181b", "shadow": "#000000", "scrim": "#000000",
        },
        "light": {
            "background": "#fafafa", "surface": "#fafafa", "surface_dim": "#f0f0f2",
            "surface_container_lowest": "#ffffff", "surface_container_low": "#f4f4f5",
            "surface_container": "#e4e4e7", "surface_container_high": "#d4d4d8",
            "surface_container_highest": "#c4c4ca",
            "primary": "#111114", "on_primary": "#ffffff",
            "primary_container": "#e4e4e7", "on_primary_container": "#09090b",
            "secondary": "#3f3f46", "on_secondary": "#ffffff",
            "secondary_container": "#e4e4e7", "on_secondary_container": "#18181b",
            "tertiary": "#52525b", "on_tertiary": "#ffffff",
            "tertiary_container": "#f4f4f5", "on_tertiary_container": "#27272a",
            "error": "#dc2626", "on_error": "#ffffff",
            "error_container": "#fee2e2", "on_error_container": "#7f1d1d",
            "on_surface": "#09090b", "on_surface_variant": "#52525b",
            "outline": "#71717a", "outline_variant": "#d4d4d8",
            "inverse_surface": "#09090b", "inverse_on_surface": "#fafafa",
            "inverse_primary": "#f4f4f5", "shadow": "#000000", "scrim": "#000000",
        },
    },
}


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


def hex_no_hash(h: str) -> str:
    return h.lstrip("#").lower()


def extract_matugen(image_path: str, mode: str, scheme: str) -> dict:
    expanded = Path(os.path.expanduser(image_path))
    if not expanded.exists():
        raise FileNotFoundError(f"Wallpaper not found: {expanded}")

    tmp_frame = None
    target = expanded
    try:
        if expanded.suffix.lower() in VIDEO_EXTS:
            fd, tmp_frame = tempfile.mkstemp(prefix="aether_frame_", suffix=".jpg")
            os.close(fd)
            subprocess.run(
                ["ffmpeg", "-y", "-ss", "00:00:01", "-i", str(expanded),
                 "-vframes", "1", "-q:v", "3", tmp_frame],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True,
            )
            target = Path(tmp_frame)

        proc = subprocess.run(
            ["matugen", "image", str(target), "--source-color-index", "0",
             "-t", scheme, "-m", mode, "-j", "hex"],
            capture_output=True, text=True, check=True,
        )
        raw = json.loads(proc.stdout)
        raw_colors = raw.get("colors", {})
        tokens = {}
        for k, v in raw_colors.items():
            if isinstance(v, dict):
                entry = v.get(mode) or v.get("default") or {}
                if isinstance(entry, dict) and "color" in entry:
                    tokens[k] = entry["color"]
                elif isinstance(entry, str):
                    tokens[k] = entry
        # Fill any missing fallback keys cleanly
        fallback = PRESETS["catppuccin"][mode]
        for k, v in fallback.items():
            tokens.setdefault(k, v)
        return tokens
    finally:
        if tmp_frame and os.path.exists(tmp_frame):
            os.unlink(tmp_frame)


def update_managed_block(path: Path, marker_start: str, marker_end: str, block_body: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    existing = path.read_text(encoding="utf-8") if path.exists() else ""
    pattern = re.compile(
        re.escape(marker_start) + r".*?" + re.escape(marker_end),
        re.DOTALL,
    )
    replacement = f"{marker_start}\n{block_body}\n{marker_end}"
    if pattern.search(existing):
        new_text = pattern.sub(replacement, existing)
    else:
        sep = "\n" if existing and not existing.endswith("\n") else ""
        new_text = existing + sep + "\n" + replacement + "\n"
    atomic_write(path, new_text)


def apply_hyprland_colors(c: dict):
    p = hex_no_hash(c["primary"])
    t = hex_no_hash(c["tertiary"])
    o = hex_no_hash(c["outline_variant"])
    active = f"rgba({p}ee) rgba({t}cc) 45deg"
    inactive = f"rgba({o}66)"

    lua = (
        "-- Auto-generated by AetherShell Dynamic Color Engine\n"
        "hl.config({\n"
        "  general = {\n"
        "    col = {\n"
        f'      active_border = {{ colors = {{ "rgba({p}ee)", "rgba({t}cc)" }}, angle = 45 }},\n'
        f'      inactive_border = "rgba({o}66)",\n'
        "    },\n"
        "  },\n"
        "})\n"
    )
    atomic_write(HYPR_COLORS_LUA, lua)
    if (Path.home() / ".config" / "hypr" / "hyprland.lua").exists():
        subprocess.run(["hyprctl", "eval", lua], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        subprocess.run(
            ["hyprctl", "--batch",
             f"keyword general:col.active_border {active} ; keyword general:col.inactive_border {inactive}"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )


def apply_kitty_theme(c: dict):
    kitty_dir = Path.home() / ".config" / "kitty"
    theme_file = kitty_dir / "themes" / "aether.conf"
    theme_content = f"""# AetherShell Dynamic Kitty Theme
foreground              {c['on_surface']}
background              {c['surface']}
selection_foreground    {c['on_primary']}
selection_background    {c['primary']}
cursor                  {c['primary']}
cursor_text_color       {c['on_primary']}
url_color               {c['tertiary']}
active_border_color     {c['primary']}
inactive_border_color   {c['outline_variant']}
active_tab_foreground   {c['on_primary']}
active_tab_background   {c['primary']}
inactive_tab_foreground {c['on_surface_variant']}
inactive_tab_background {c['surface_container']}
color0  {c['surface_container_lowest']}
color8  {c['outline']}
color1  {c['error']}
color9  {c['error']}
color2  {c['primary']}
color10 {c['primary']}
color3  {c['tertiary']}
color11 {c['tertiary']}
color4  {c['secondary']}
color12 {c['secondary']}
color5  {c['tertiary']}
color13 {c['primary']}
color6  {c['secondary']}
color14 {c['tertiary']}
color7  {c['on_surface_variant']}
color15 {c['on_surface']}
"""
    atomic_write(theme_file, theme_content)
    kitty_conf = kitty_dir / "kitty.conf"
    if kitty_conf.exists():
        update_managed_block(kitty_conf, "# >>> aether theme >>>", "# <<< aether theme <<<",
                             "include themes/aether.conf")
    # Safely reload ONLY exact kitty processes (never touches Antigravity)
    for pid_dir in Path("/proc").iterdir():
        if not pid_dir.name.isdigit():
            continue
        try:
            comm = (pid_dir / "comm").read_text().strip()
            if comm == "kitty":
                os.kill(int(pid_dir.name), signal.SIGUSR1)
        except Exception:
            pass


def apply_ghostty_theme(c: dict):
    ghostty_dir = Path.home() / ".config" / "ghostty"
    theme_file = ghostty_dir / "themes" / "aether"
    content = f"""# AetherShell Dynamic Ghostty Theme
background = {c['surface']}
foreground = {c['on_surface']}
cursor-color = {c['primary']}
selection-background = {c['primary_container']}
selection-foreground = {c['on_primary_container']}
"""
    atomic_write(theme_file, content)


def apply_gtk_theme(c: dict, mode: str):
    css = f"""/* AetherShell Material 3 Dynamic GTK Palette */
@define-color accent_color {c['primary']};
@define-color accent_fg_color {c['on_primary']};
@define-color accent_bg_color {c['primary']};
@define-color window_bg_color {c['surface']};
@define-color window_fg_color {c['on_surface']};
@define-color headerbar_bg_color {c['surface_container']};
@define-color headerbar_fg_color {c['on_surface']};
@define-color popover_bg_color {c['surface_container_high']};
@define-color popover_fg_color {c['on_surface']};
@define-color view_bg_color {c['surface_container_low']};
@define-color view_fg_color {c['on_surface']};
@define-color card_bg_color {c['surface_container']};
@define-color card_fg_color {c['on_surface']};
@define-color sidebar_bg_color {c['surface_container_low']};
@define-color sidebar_fg_color {c['on_surface']};
@define-color destructive_color {c['error']};
@define-color destructive_bg_color {c['error']};
@define-color destructive_fg_color {c['on_error']};
"""
    for ver in ("gtk-3.0", "gtk-4.0"):
        d = Path.home() / ".config" / ver
        atomic_write(d / "aether.css", css)
        update_managed_block(
            d / "gtk.css",
            "/* >>> aether theme >>> */",
            "/* <<< aether theme <<< */",
            '@import url("aether.css");',
        )
    scheme_val = "prefer-dark" if mode == "dark" else "prefer-light"
    subprocess.run(
        ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", scheme_val],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )


def apply_qt6ct_theme(c: dict):
    colors_file = Path.home() / ".config" / "qt6ct" / "colors" / "aether.conf"
    # Qt6ct palette order: WindowText, Button, Light, Midlight, Dark, Mid, Text, BrightText,
    # ButtonText, Base, Window, Shadow, Highlight, HighlightedText, Link, LinkVisited,
    # AlternateBase, NoRole, ToolTipBase, ToolTipText, PlaceholderText
    active = ", ".join([
        c["on_surface"], c["surface_container"], c["surface_container_highest"],
        c["surface_container_high"], c["surface_dim"], c["outline_variant"],
        c["on_surface"], c["on_primary"], c["on_surface"], c["surface_container_low"],
        c["surface"], c["shadow"], c["primary"], c["on_primary"],
        c["tertiary"], c["secondary"], c["surface_container"], c["surface"],
        c["surface_container_high"], c["on_surface"], c["on_surface_variant"],
    ])
    disabled = ", ".join([
        c["on_surface_variant"], c["surface_container_low"], c["surface_container_high"],
        c["surface_container"], c["surface_dim"], c["outline_variant"],
        c["on_surface_variant"], c["on_surface_variant"], c["on_surface_variant"],
        c["surface_container_low"], c["surface"], c["shadow"],
        c["outline_variant"], c["on_surface_variant"], c["outline"], c["outline"],
        c["surface_container"], c["surface"], c["surface_container"],
        c["on_surface_variant"], c["outline"],
    ])
    content = f"[ColorScheme]\nactive_colors={active}\ndisabled_colors={disabled}\ninactive_colors={active}\n"
    atomic_write(colors_file, content)
    qt6ct_conf = Path.home() / ".config" / "qt6ct" / "qt6ct.conf"
    if qt6ct_conf.exists():
        text = qt6ct_conf.read_text(encoding="utf-8")
        new_line = f"color_scheme_path={colors_file}"
        if "color_scheme_path=" in text:
            text = re.sub(r"color_scheme_path=.*", new_line, text)
        else:
            text += f"\n{new_line}\n"
        atomic_write(qt6ct_conf, text)


def load_current_config() -> dict:
    cfg_json = CONFIG_DIR / "config.json"
    if cfg_json.exists():
        return json.loads(cfg_json.read_text(encoding="utf-8"))
    return {}


def main():
    cfg = load_current_config()
    theme_cfg = cfg.get("theme", {})
    wp_cfg = cfg.get("wallpaper", {})

    arg = sys.argv[1] if len(sys.argv) > 1 else "apply"
    mode = theme_cfg.get("mode", "dark")
    source = theme_cfg.get("source", "wallpaper")
    scheme = theme_cfg.get("matugen_scheme", "scheme-expressive")
    wallpaper = wp_cfg.get("current", "")

    if arg in ("dark", "light"):
        mode = arg
        subprocess.run([sys.executable, str(CONFIG_DIR / "tools" / "aether-config.py"),
                        "set", "theme.mode", json.dumps(mode)], check=False)
    elif arg in PRESETS:
        source = arg
        subprocess.run([sys.executable, str(CONFIG_DIR / "tools" / "aether-config.py"),
                        "set", "theme.source", json.dumps(source)], check=False)
    elif arg == "wallpaper":
        source = "wallpaper"
        if len(sys.argv) > 2:
            wallpaper = sys.argv[2]
            subprocess.run([sys.executable, str(CONFIG_DIR / "tools" / "aether-config.py"),
                            "set", "wallpaper.current", json.dumps(wallpaper)], check=False)
        subprocess.run([sys.executable, str(CONFIG_DIR / "tools" / "aether-config.py"),
                        "set", "theme.source", json.dumps("wallpaper")], check=False)
    elif arg == "scheme" and len(sys.argv) > 2:
        scheme = sys.argv[2]
        subprocess.run([sys.executable, str(CONFIG_DIR / "tools" / "aether-config.py"),
                        "set", "theme.matugen_scheme", json.dumps(scheme)], check=False)

    if source in PRESETS:
        colors = dict(PRESETS[source][mode])
    else:
        try:
            colors = extract_matugen(wallpaper, mode, scheme)
        except Exception as e:
            print(f"[aether-theme] Matugen fallback ({e})", file=sys.stderr)
            colors = dict(PRESETS["catppuccin"][mode])

    payload = {
        "mode": mode,
        "source": source,
        "scheme": scheme,
        "wallpaper": wallpaper,
        "colors": colors,
    }
    atomic_write(THEME_JSON, json.dumps(payload, indent=2) + "\n")
    apply_hyprland_colors(colors)
    apply_kitty_theme(colors)
    apply_ghostty_theme(colors)
    apply_gtk_theme(colors, mode)
    apply_qt6ct_theme(colors)
    print(json.dumps({"ok": True, "mode": mode, "source": source, "primary": colors["primary"]}))


if __name__ == "__main__":
    main()
