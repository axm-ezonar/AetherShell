-- ============================================================================
-- AetherShell Hyprland 0.57+ Native Lua Configuration
-- Optimized for ThinkPad T14s (Intel UHD 620 @ 60Hz locked + Touchscreen)
-- Loaded non-destructively via ~/.config/hypr/hyprland.lua
-- ============================================================================

local mod = _G.mainMod or "SUPER"

-- 1. UHD 620 Tuned Visuals, Blur & Rounded Geometry
hl.config({
  general = {
    border_size = 2,
    gaps_in = 4,
    gaps_out = 6,
    float_gaps = 6,
    resize_on_border = true,
    extend_border_grab_area = 24,
  },

  decoration = {
    rounding = 14,
    rounding_power = 2.2,
    active_opacity = 1.0,
    inactive_opacity = 0.98,
    blur = {
      enabled = true,
      size = 5,
      passes = 2,
      new_optimizations = true,
      xray = false,
      noise = 0.012,
      contrast = 0.96,
      brightness = 0.94,
      vibrancy = 0.14,
    },
    shadow = {
      enabled = true,
      range = 16,
      render_power = 3,
      color = "rgba(00000044)",
    },
  },

  animations = {
    enabled = true,
  },

  cursor = {
    zoom_factor = 1.0,
    zoom_rigid = false,
  },

  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    focus_on_activate = false,
  },
})

-- 2. Snappy 60Hz Overshoot-Controlled Curves & Window Animations
hl.curve("aetherSpring", { type = "spring", mass = 1.0, stiffness = 340.0, damping = 28.0 })
hl.curve("aetherOut",    { type = "bezier", points = { {0.16, 1.0}, {0.3, 1.0} } })
hl.curve("aetherFluid",  { type = "bezier", points = { {0.22, 1.0}, {0.36, 1.0} } })
hl.curve("aetherQuick",  { type = "bezier", points = { {0.12, 0.0}, {0.18, 1.0} } })

hl.animation({ leaf = "global",        enabled = true, speed = 6.0, bezier = "aetherOut" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.2, spring = "aetherSpring" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 3.8, spring = "aetherSpring", style = "popin 88%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 2.6, bezier = "aetherQuick",  style = "popin 90%" })
hl.animation({ leaf = "border",        enabled = true, speed = 4.5, bezier = "aetherOut" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.2, bezier = "aetherFluid" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.2, bezier = "aetherOut",    style = "fade" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 3.2, bezier = "aetherOut",    style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 2.2, bezier = "aetherQuick",  style = "fade" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 3.6, bezier = "aetherFluid",  style = "slide" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 5.0, bezier = "aetherQuick" })

-- 3. Liquid Glass Layer Rules (Strict alpha-ignore so blur never smudges transparent margins)
hl.layer_rule({
  name = "aether-glass-blur",
  match = { namespace = "^aether-(bar|island|dock|dashboard|control|launcher|clipboard|osd|notifications|wallpaper-picker|settings|procmon|keybinds)$" },
  blur = true,
  ignore_alpha = 0.15,
})

hl.layer_rule({
  name = "aether-no-anim-instant",
  match = { namespace = "^aether-(wallpaper|region|touch-edge)$" },
  no_anim = true,
})

-- 4. Load Dynamic Matugen Border Colors (if generated)
pcall(dofile, (os.getenv("HOME") or "") .. "/.config/hypr/conf.d/aether-colors.lua")

-- 5. Cleanly unbind legacy shell collisions before binding AetherShell
local legacy_unbinds = {
  mod .. " + SPACE",
  mod .. " + D",
  mod .. " + C",
  mod .. " + V",
  mod .. " + W",
  mod .. " + L",
  mod .. " + R",
  mod .. " + H",
  mod .. " + A",
  mod .. " + S",
  mod .. " + M",
  mod .. " + B",
  mod .. " + N",
  "XF86MonBrightnessDown",
  "XF86MonBrightnessUp",
  "XF86AudioMicMute",
  "XF86AudioMute",
  "XF86AudioLowerVolume",
  "XF86AudioRaiseVolume",
  "Print",
  "SHIFT + Print",
  "SUPER + Print",
  "SUPER + SHIFT + Print",
}
for _, combo in ipairs(legacy_unbinds) do
  pcall(hl.unbind, combo)
end
for i = 1, 10 do
  local key = tostring(i % 10)
  pcall(hl.unbind, mod .. " + " .. key)
  pcall(hl.unbind, mod .. " + SHIFT + " .. key)
end

-- 6. AetherShell Flagship Keybinds (Zero-Restart IPC)
hl.bind(mod .. " + SPACE",    hl.dsp.exec_cmd("aether ipc launcher toggle"),       { description = "Toggle Spotlight Launcher" })
hl.bind(mod .. " + D",        hl.dsp.exec_cmd("aether ipc dashboard toggle"),      { description = "Toggle Slide-Down Dashboard" })
hl.bind(mod .. " + C",        hl.dsp.exec_cmd("aether ipc control-center toggle"), { description = "Toggle Control Center" })
hl.bind(mod .. " + V",        hl.dsp.exec_cmd("aether ipc clipboard toggle"),      { description = "Toggle Rich Clipboard History" })
hl.bind(mod .. " + W",        hl.dsp.exec_cmd("aether ipc wallpaper open"),        { description = "Open Visual Wallpaper Picker" })
hl.bind(mod .. " + SLASH",    hl.dsp.exec_cmd("aether ipc keybinds toggle"),       { description = "Toggle Keybind Cheat Sheet" })
hl.bind(mod .. " + COMMA",    hl.dsp.exec_cmd("aether ipc settings toggle"),       { description = "Open AetherShell Settings" })
hl.bind(mod .. " + N",        hl.dsp.exec_cmd("aether ipc notifications toggle"),  { description = "Toggle Notification History Drawer" })
hl.bind(mod .. " + P",        hl.dsp.exec_cmd("aether ipc procmon toggle"),        { description = "Toggle Live Process Monitor" })
hl.bind(mod .. " + ALT + G",  hl.dsp.exec_cmd("aether ipc gamemode toggle"),       { description = "Toggle Game Mode (Zero Blur/Anim)" })
hl.bind(mod .. " + ALT + M",  hl.dsp.exec_cmd("aether ipc monolith toggle"),       { description = "Toggle Monolith Focus Mode" })
hl.bind(mod .. " + L",        hl.dsp.exec_cmd("aether ipc lock"),                  { locked = true, description = "Lock Session (AetherShell Lock)" })
hl.bind(mod .. " + R",        hl.dsp.exec_cmd("aether reload"),                    { description = "Hot-Reload AetherShell" })

-- Screenshots & Screen Recording
hl.bind("Print",                   hl.dsp.exec_cmd("aether ipc screenshot region"),        { locked = true, description = "Region Screenshot (Grim)" })
hl.bind("SHIFT + Print",           hl.dsp.exec_cmd("aether ipc screenshot region --edit"), { locked = true, description = "Region Screenshot + Annotate (Satty)" })
hl.bind(mod .. " + Print",         hl.dsp.exec_cmd("aether ipc screenshot full"),          { locked = true, description = "Full-Screen Screenshot" })
hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd("aether ipc screenshot full --edit"),   { locked = true, description = "Full-Screen Screenshot + Annotate" })
hl.bind(mod .. " + SHIFT + R",     hl.dsp.exec_cmd("aether ipc record toggle"),            { description = "Toggle Screen Recording (wf-recorder)" })

-- Display Zoom (ML4W-style smooth cursor:zoom_factor)
hl.bind(mod .. " + SHIFT + mouse_down", hl.dsp.exec_cmd("aether zoom in"),    { description = "Display Zoom In" })
hl.bind(mod .. " + SHIFT + mouse_up",   hl.dsp.exec_cmd("aether zoom out"),   { description = "Display Zoom Out" })
hl.bind(mod .. " + SHIFT + Z",          hl.dsp.exec_cmd("aether zoom reset"), { description = "Reset Display Zoom (1.0x)" })

-- Hardware Media / Audio / Brightness Keys with AetherShell OSD
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("aether volume raise"),     { repeating = true, locked = true, description = "Volume Up (+5%)" })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("aether volume lower"),     { repeating = true, locked = true, description = "Volume Down (-5%)" })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("aether volume mute"),      { locked = true, description = "Toggle Audio Mute" })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("aether volume mic-mute"),  { locked = true, description = "Toggle Microphone Mute" })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("aether brightness raise"), { repeating = true, locked = true, description = "Brightness Up (+5%)" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("aether brightness lower"), { repeating = true, locked = true, description = "Brightness Down (-5%)" })

-- Native Hyprland Workspace Switching (1..10)
for i = 1, 10 do
  local ws = tostring(i)
  local key = tostring(i % 10)
  hl.bind(mod .. " + " .. key,           hl.dsp.focus({ workspace = ws }),       { description = "Switch to Workspace " .. ws })
  hl.bind(mod .. " + SHIFT + " .. key,   hl.dsp.window.move({ workspace = ws }), { description = "Move Window to Workspace " .. ws })
end

-- Autostart AetherShell on future Hyprland logins (cleanly supersedes legacy shell)
hl.on("hyprland.start", function()
  hl.exec_cmd("bash -lc 'command -v serpantinumd >/dev/null 2>&1 && serpantinumd stop >/dev/null 2>&1 || true; sleep 0.3; aether start'")
end)
