# AetherShell

A flagship, from-scratch **Wayland / Hyprland desktop shell** built with **Quickshell (Qt6 / QML)**, Material 3 Expressive + Liquid Glass aesthetics, and zero-bloat 60 FPS hardware efficiency (engineered for Intel UHD Graphics 620 + touchscreen laptops).

Combines the signature ergonomics and engineering philosophies of **Serpantinum, Caelestia, Noctalia, DankMaterialShell (DMS), ML4W, and Monolith** into a single cohesive, hot-reloaded architecture.

---

## Highlights

- **Visual Language & Strict Shader Culling:** Translucent Liquid Glass surfaces with hairline luminous inner borders, corner radii synced live to Hyprland `decoration:rounding`, custom Qt6 GLSL wallpaper transition shaders (`radial`, `wave`, `dissolve`, `fade`) that cull to **0% shader draw** when idle/fullscreen/Game Mode, and automatic video wallpaper pause on battery or fullscreen.
- **Top Bar, Morphing Dynamic Island & Auto-Hide Dock:**
  - Interactive Hyprland workspace pills with live window icons & drag-and-drop move.
  - Centered **Dynamic Island** morphing into a full media player with scrubbable seek bar, live 24-band native C PipeWire spectrum visualizer (`aether-vis`, 16 KB, zero CPU when hidden), notification pulses, and pulsing red `wf-recorder` recording controls.
  - Auto-hide floating dock backed by Wayland `foreign-toplevel` with cosine hover magnification, running dots, and drag-to-reorder pinning.
- **Slide-Down Dashboard (`SUPER+D` / top-edge swipe):** Media + visualizer, live CPU/RAM/Temp sparklines, UPower battery wattage & health, Open-Meteo 5-day forecast, interactive calendar, and quick visual/power profile switchers.
- **Control Center (`SUPER+C` / right-edge swipe):** Inline Wi-Fi (`nmcli`) & Bluetooth (`bluetoothctl`) scanners, full **PipeWire Audio Engine** (per-app mixer, PipeWire filter-chain EQ presets, L/R balance, Mono toggle, device switcher), **Blue Light / Gamma Scheduler** (`hyprsunset` / `wlsunset` / Hyprland `screen_shader`), Brightness, DND, Power Profiles, Caffeine (`IdleInhibitor`), and LocalSend quick-launch.
- **Spotlight Launcher (`SUPER+SPACE`):** Fuzzy frequency-ranked apps, inline math calculator (`=2*3.14`), `>` shell command runner, `:emoji` picker, web search prefixes (`g `, `gh `, `aw `, `yt `, `ddg `), and inline wallpaper tab.
- **Rich Clipboard Manager (`SUPER+V`):** Event-driven `wl-paste --watch` SQLite daemon with inline image thumbnails (capped NVMe cache), search, pin/delete, and clear-all.
- **Interactive Process Monitor (`SUPER+P`):** Live CPU/RAM process inspector with search and 1-click terminate (with built-in protection for critical session apps).
- **Native Screenshot & Recording Overlay (`Print` / `SUPER+SHIFT+R`):** Fullscreen Quickshell region/window selector with `grim` + `satty` annotation and `wf-recorder`.
- **Native Notifications, OSD & Custom `WlSessionLock` Lockscreen (`SUPER+L`):** Swipe-to-dismiss toasts, persistent Notification Drawer (`SUPER+N`), animated OSD pills, and blurred PAM + `fprintd` lockscreen with a live Visual Layout Editor.
- **Game Mode (`SUPER+ALT+G`), Monolith Focus Mode (`SUPER+ALT+M`) & Display Zoom (`SUPER+SHIFT+Scroll`):** Atomic `hyprctl eval` / `hyprctl --batch` state switching with exact prior state restoration.
- **Single-Source Configuration & Live Settings Studio (`SUPER+,`):** Hot-reloaded `config.toml`, drag-to-reorder Bar Module Editor, per-module Hex/RGB/HSL accent picker, Visual Lockscreen Editor, Plugin toggles, and versioned preset snapshots with 1-click rollback.

---

## Keybinds

| Shortcut | Action |
|---|---|
| `SUPER + SPACE` | Toggle Spotlight Launcher (Apps, Calc, `>` Shell, `:emoji`, Web, Wallpapers) |
| `SUPER + D` / Top-edge swipe | Toggle Slide-Down Dashboard |
| `SUPER + C` / Right-edge swipe | Toggle Control Center |
| `SUPER + V` | Toggle Rich Clipboard History |
| `SUPER + W` | Open Visual Wallpaper & Color Studio (Grid / Gallery) |
| `SUPER + /` | Open Searchable Keybind Cheat Sheet |
| `SUPER + ,` | Open Live GUI Settings Studio |
| `SUPER + P` | Toggle Live Process Monitor |
| `SUPER + N` | Toggle Notification History Drawer |
| `SUPER + ALT + G` | Toggle Game Mode (Zero Blur/Anim/Gaps + Performance Profile) |
| `SUPER + ALT + M` | Toggle Monolith Focus Mode (Distraction-Free High-Contrast) |
| `SUPER + L` | Lock Session (Custom `WlSessionLock` + PAM + `fprintd`) |
| `SUPER + SHIFT + Scroll` / `Z` | Display Zoom In / Out / Reset |
| `Print` / `SHIFT + Print` | Region Screenshot / Region Screenshot + Satty Annotate |
| `SUPER + Print` | Full-Screen Screenshot |
| `SUPER + SHIFT + R` | Toggle Screen Recording (`wf-recorder` + Dynamic Island pill) |
| `SUPER + R` | Hot-Reload AetherShell |

---

## CLI (`~/.local/bin/aether`)

```bash
aether ipc launcher toggle
aether ipc dashboard toggle
aether ipc control-center toggle
aether ipc clipboard toggle
aether ipc wallpaper open
aether ipc keybinds toggle
aether ipc settings toggle
aether ipc procmon toggle
aether ipc gamemode toggle
aether ipc monolith toggle
aether ipc lock
aether ipc theme <wallpaper|catppuccin|nord|rose-pine|monolith|light|dark>
aether ipc screenshot <region|window|full> [--edit]
aether ipc record toggle
aether zoom <in|out|reset>
aether reload | rollback [snapshot] | status
```

---

## Installation (CachyOS / Arch + Hyprland)

### Core Dependencies
```bash
sudo pacman -S --needed quickshell qt6-declarative qt6-multimedia qt6-shadertools qt6-svg \
  matugen wl-clipboard grim satty wf-recorder wlsunset brightnessctl playerctl \
  pipewire wireplumber jq python gcc ttf-nerd-fonts-symbols
```

### Non-Destructive Install
```bash
git clone https://github.com/<your-user>/AetherShell.git
cd AetherShell
chmod +x install.sh
./install.sh
```

Supports both **Hyprland 0.57+ native Lua (`hyprland.lua`)** and traditional **`hyprland.conf`** without overwriting existing user configs.
