#!/usr/bin/env bash
# ============================================================================
# AetherShell Non-Destructive Installer for CachyOS / Arch + Hyprland
# ============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.config-backups/pre-aether-$TS"

echo "==> Backing up existing desktop configs to $BACKUP_DIR"
mkdir -p "$BACKUP_DIR"
for d in hypr kitty gtk-3.0 gtk-4.0 qt6ct; do
    [ -e "$HOME/.config/$d" ] && cp -a "$HOME/.config/$d" "$BACKUP_DIR/"
done

echo "==> Compiling native C PipeWire audio visualizer (aether-vis)"
gcc -O2 -Wall -Wextra "$REPO_DIR/aether-shell/tools/aether-vis.c" \
    -o "$REPO_DIR/aether-shell/tools/aether-vis" -lm

echo "==> Compiling Qt6 GLSL wallpaper transition shader"
QSB_BIN="$(command -v qsb || echo /usr/lib/qt6/bin/qsb)"
if [ -x "$QSB_BIN" ]; then
    "$QSB_BIN" --glsl "100 es,120,150" --hlsl 50 --msl 12 \
        -o "$REPO_DIR/aether-shell/shaders/wallpaper_transition.frag.qsb" \
        "$REPO_DIR/aether-shell/shaders/wallpaper_transition.frag"
fi

echo "==> Linking ~/.config/aether-shell and ~/.local/bin/aether"
chmod +x "$REPO_DIR/bin/aether" "$REPO_DIR/aether-shell/tools/"*.py
mkdir -p "$HOME/.local/bin" "$HOME/.config/hypr/conf.d"
ln -sfn "$REPO_DIR/aether-shell" "$HOME/.config/aether-shell"
ln -sfn "$REPO_DIR/bin/aether" "$HOME/.local/bin/aether"
ln -sfn "$REPO_DIR/hypr/aether.lua" "$HOME/.config/hypr/conf.d/aether.lua"
ln -sfn "$REPO_DIR/hypr/aether.conf" "$HOME/.config/hypr/conf.d/aether.conf"
ln -sfn "$REPO_DIR/hypr/shaders/blue-light.glsl" "$HOME/.config/hypr/conf.d/blue-light.glsl"

if [ -f "$HOME/.config/hypr/hyprland.lua" ]; then
    if ! grep -q "conf.d/aether.lua" "$HOME/.config/hypr/hyprland.lua"; then
        printf '\n-- AetherShell non-destructive integration\ndofile((os.getenv("HOME") or "") .. "/.config/hypr/conf.d/aether.lua")\n' \
            >> "$HOME/.config/hypr/hyprland.lua"
    fi
elif [ -f "$HOME/.config/hypr/hyprland.conf" ]; then
    if ! grep -q "conf.d/aether.conf" "$HOME/.config/hypr/hyprland.conf"; then
        printf '\n# AetherShell non-destructive integration\nsource = ~/.config/hypr/conf.d/aether.conf\n' \
            >> "$HOME/.config/hypr/hyprland.conf"
    fi
fi

echo "==> Syncing config & generating initial Matugen theme"
python3 "$HOME/.config/aether-shell/tools/aether-config.py" sync
python3 "$HOME/.config/aether-shell/tools/aether-theme.py" apply

echo "==> Reloading Hyprland and starting AetherShell"
hyprctl reload >/dev/null 2>&1 || true
"$HOME/.local/bin/aether" reload
echo "==> Done! Press SUPER+/ for the Keybind Cheat Sheet or SUPER+, for Settings."
