#!/usr/bin/env python3
"""
AetherShell On-Demand System Helpers.
- Process Monitor with PERMANENT Antigravity & critical-session protection
- Wi-Fi (nmcli) & Bluetooth (bluetoothctl) actions
- Blue Light / Gamma controller (hyprsunset / wlsunset / Hyprland screen_shader)
- Wallpaper scanner & NVMe-capped video thumbnail generator
- Open-Meteo Weather with cached auto-location & retry
- Game Mode & Monolith Focus Mode atomic Hyprland state switchers
- Wellbeing daily screen-time tracker
"""

import datetime
import hashlib
import json
import os
import shutil
import signal
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

CONFIG_DIR = Path.home() / ".config" / "aether-shell"
CACHE_DIR = Path.home() / ".cache" / "aether-shell"
RUN_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "aether-shell"
THUMB_DIR = CACHE_DIR / "thumbs"
MAX_THUMB_BYTES = 80 * 1024 * 1024

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".avif", ".bmp"}
VIDEO_EXTS = {".mp4", ".webm", ".mkv", ".mov", ".m4v"}

# PERMANENT SAFETY WHITELIST — NEVER shown in killable list or terminated
PROTECTED_PATTERNS = (
    "antigravity",
    "/opt/antigravity",
    ".gemini/antigravity",
    "language_server",
    "sidecar_sdk",
    "hyprland",
    "quickshell",
    "systemd",
    "dbus-broker",
    "dbus-daemon",
    "pipewire",
    "wireplumber",
    "xdg-desktop-portal",
    "polkit",
    "sddm",
    "gdm",
    "greetd",
)


def is_protected_proc(comm: str, cmdline: str, exe: str) -> bool:
    blob = f"{comm} {cmdline} {exe}".lower()
    return any(pat in blob for pat in PROTECTED_PATTERNS)


def list_processes(sort_by: str = "cpu", query: str = ""):
    out = subprocess.check_output(
        ["ps", "-eo", "pid,pcpu,pmem,rss,comm,args", "--no-headers"],
        text=True, timeout=3,
    )
    items = []
    q = query.strip().lower()
    for line in out.splitlines():
        parts = line.strip().split(None, 5)
        if len(parts) < 5:
            continue
        pid = int(parts[0])
        cpu = float(parts[1])
        mem = float(parts[2])
        rss_mb = round(int(parts[3]) / 1024.0, 1)
        comm = parts[4]
        args = parts[5] if len(parts) > 5 else comm
        exe = ""
        try:
            exe = os.readlink(f"/proc/{pid}/exe")
        except Exception:
            pass
        if pid <= 2 or is_protected_proc(comm, args, exe):
            continue
        if q and q not in comm.lower() and q not in args.lower():
            continue
        items.append({
            "pid": pid,
            "name": comm,
            "cmd": args[:140],
            "cpu": cpu,
            "mem": mem,
            "rssMb": rss_mb,
        })
    key_fn = (lambda x: x["rssMb"]) if sort_by == "mem" else (lambda x: x["cpu"])
    items.sort(key=key_fn, reverse=True)
    print(json.dumps(items[:45]))


def safe_kill_process(pid: int):
    if pid <= 2:
        print(json.dumps({"ok": False, "error": "Protected PID"}))
        return
    try:
        comm = Path(f"/proc/{pid}/comm").read_text().strip()
        cmdline = Path(f"/proc/{pid}/cmdline").read_bytes().replace(b"\x00", b" ").decode("utf-8", errors="ignore")
        exe = ""
        try:
            exe = os.readlink(f"/proc/{pid}/exe")
        except Exception:
            pass
        if is_protected_proc(comm, cmdline, exe):
            print(json.dumps({"ok": False, "error": "Process is permanently protected"}))
            return
        os.kill(pid, signal.SIGTERM)
        print(json.dumps({"ok": True, "pid": pid, "name": comm}))
    except Exception as e:
        print(json.dumps({"ok": False, "error": str(e)}))


def wifi_list():
    try:
        radio = subprocess.check_output(["nmcli", "radio", "wifi"], text=True, timeout=2).strip()
        enabled = radio == "enabled"
        nets = []
        if enabled:
            out = subprocess.check_output(
                ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list"],
                text=True, timeout=6,
            )
            seen = set()
            for line in out.splitlines():
                parts = line.split(":")
                if len(parts) < 4:
                    continue
                in_use, ssid, sig, sec = parts[0], parts[1], parts[2], ":".join(parts[3:])
                if not ssid or ssid in seen:
                    continue
                seen.add(ssid)
                nets.append({
                    "ssid": ssid,
                    "active": in_use == "*",
                    "signal": int(sig) if sig.isdigit() else 0,
                    "security": sec or "Open",
                })
            nets.sort(key=lambda x: (not x["active"], -x["signal"]))
        print(json.dumps({"enabled": enabled, "networks": nets[:20]}))
    except Exception as e:
        print(json.dumps({"enabled": False, "networks": [], "error": str(e)}))


def wifi_connect(ssid: str, password: str = ""):
    cmd = ["nmcli", "dev", "wifi", "connect", ssid]
    if password:
        cmd += ["password", password]
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=15)
    print(json.dumps({"ok": res.returncode == 0, "msg": (res.stdout or res.stderr).strip()}))


def bt_list():
    try:
        show = subprocess.check_output(["bluetoothctl", "show"], text=True, timeout=3)
        powered = "Powered: yes" in show
        devs = []
        if powered:
            raw = subprocess.check_output(["bluetoothctl", "devices"], text=True, timeout=3)
            for line in raw.splitlines():
                if not line.startswith("Device "):
                    continue
                parts = line.split(" ", 2)
                if len(parts) < 3:
                    continue
                mac, name = parts[1], parts[2]
                info = subprocess.check_output(["bluetoothctl", "info", mac], text=True, timeout=2)
                devs.append({
                    "mac": mac,
                    "name": name,
                    "connected": "Connected: yes" in info,
                    "paired": "Paired: yes" in info,
                })
            devs.sort(key=lambda d: (not d["connected"], not d["paired"], d["name"].lower()))
        print(json.dumps({"powered": powered, "devices": devs[:20]}))
    except Exception as e:
        print(json.dumps({"powered": False, "devices": [], "error": str(e)}))


def apply_gamma(mode_or_temp: str):
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    wls_pid = RUN_DIR / "wlsunset.pid"
    hs_pid = RUN_DIR / "hyprsunset.pid"

    # Cleanly stop any prior gamma process owned by AetherShell
    for pf, expected in ((wls_pid, "wlsunset"), (hs_pid, "hyprsunset")):
        if pf.exists():
            try:
                pid = int(pf.read_text().strip())
                if Path(f"/proc/{pid}/comm").read_text().strip() == expected:
                    os.kill(pid, signal.SIGTERM)
            except Exception:
                pass
            pf.unlink(missing_ok=True)

    # Clear screen_shader if previously set
    _hypr_apply('hl.config({ decoration = { screen_shader = "" } })', 'keyword decoration:screen_shader ""')

    if mode_or_temp in ("off", "6500", "reset"):
        print(json.dumps({"enabled": False, "temperature": 6500}))
        return

    try:
        temp = max(2500, min(6500, int(mode_or_temp)))
    except ValueError:
        temp = 4200

    if temp >= 6450:
        print(json.dumps({"enabled": False, "temperature": 6500}))
        return

    if shutil.which("hyprsunset"):
        p = subprocess.Popen(["hyprsunset", "-t", str(temp)],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             start_new_session=True)
        hs_pid.write_text(str(p.pid))
        backend = "hyprsunset"
    elif shutil.which("wlsunset"):
        # wlsunset requires low < high; force constant temp cleanly
        low = max(2000, temp - 1)
        p = subprocess.Popen(["wlsunset", "-t", str(low), "-T", str(temp), "-S", "00:00", "-s", "00:01"],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             start_new_session=True)
        wls_pid.write_text(str(p.pid))
        backend = "wlsunset"
    else:
        # Native Hyprland GLSL screen shader fallback
        shader = Path.home() / ".config" / "hypr" / "conf.d" / "blue-light.glsl"
        if shader.exists():
            _hypr_apply(f'hl.config({{ decoration = {{ screen_shader = "{shader}" }} }})',
                        f'keyword decoration:screen_shader {shader}')
        backend = "hypr-shader"

    print(json.dumps({"enabled": True, "temperature": temp, "backend": backend}))


def prune_thumbs():
    if not THUMB_DIR.exists():
        return
    files = sorted(THUMB_DIR.glob("*"), key=lambda p: p.stat().st_mtime)
    total = sum(p.stat().st_size for p in files if p.is_file())
    while total > MAX_THUMB_BYTES and files:
        v = files.pop(0)
        sz = v.stat().st_size
        try:
            v.unlink()
            total -= sz
        except OSError:
            break


def list_wallpapers(directory: str):
    base = Path(os.path.expanduser(directory))
    THUMB_DIR.mkdir(parents=True, exist_ok=True)
    items = []
    if base.exists():
        for p in sorted(base.iterdir()):
            if not p.is_file():
                continue
            ext = p.suffix.lower()
            if ext in IMAGE_EXTS:
                items.append({
                    "name": p.stem,
                    "filename": p.name,
                    "path": str(p),
                    "thumb": str(p),
                    "isVideo": False,
                })
            elif ext in VIDEO_EXTS:
                h = hashlib.md5(str(p).encode()).hexdigest()[:12]
                thumb = THUMB_DIR / f"vid_{h}.jpg"
                if not thumb.exists() and shutil.which("ffmpeg"):
                    subprocess.run(
                        ["ffmpeg", "-y", "-ss", "00:00:01", "-i", str(p),
                         "-vframes", "1", "-vf", "scale=480:-1", "-q:v", "5", str(thumb)],
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                    )
                items.append({
                    "name": p.stem,
                    "filename": p.name,
                    "path": str(p),
                    "thumb": str(thumb) if thumb.exists() else "",
                    "isVideo": True,
                })
    prune_thumbs()
    print(json.dumps(items))


WMO_CODES = {
    0: ("Clear Sky", "󰖙"), 1: ("Mainly Clear", "󰖕"), 2: ("Partly Cloudy", "󰖕"),
    3: ("Overcast", "󰖐"), 45: ("Fog", "󰖑"), 48: ("Rime Fog", "󰖑"),
    51: ("Light Drizzle", "󰖗"), 53: ("Drizzle", "󰖗"), 55: ("Heavy Drizzle", "󰖗"),
    61: ("Light Rain", "󰖖"), 63: ("Rain", "󰖖"), 65: ("Heavy Rain", "󰙾"),
    71: ("Light Snow", "󰖘"), 73: ("Snow", "󰖘"), 75: ("Heavy Snow", "󰼶"),
    80: ("Showers", "󰖗"), 81: ("Rain Showers", "󰖖"), 82: ("Heavy Showers", "󰙾"),
    95: ("Thunderstorm", "󰖓"), 96: ("Thunderstorm + Hail", "󰖓"), 99: ("Severe Storm", "󰖓"),
}


def fetch_weather(lat: float = 0.0, lon: float = 0.0, city: str = "Auto"):
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    loc_cache = CACHE_DIR / "location.json"
    weather_cache = CACHE_DIR / "weather.json"

    if (lat == 0.0 and lon == 0.0) or city == "Auto":
        if loc_cache.exists() and (time.time() - loc_cache.stat().st_mtime) < 86400:
            loc = json.loads(loc_cache.read_text())
            lat, lon, city = loc["lat"], loc["lon"], loc["city"]
        else:
            for url in ("http://ip-api.com/json/?fields=city,lat,lon", "https://ipinfo.io/json"):
                try:
                    with urllib.request.urlopen(url, timeout=4) as r:
                        d = json.loads(r.read().decode())
                    if "lat" in d and "lon" in d:
                        lat, lon = float(d["lat"]), float(d["lon"])
                        city = d.get("city", "Local")
                    elif "loc" in d:
                        a, b = d["loc"].split(",")
                        lat, lon = float(a), float(b)
                        city = d.get("city", "Local")
                    loc_cache.write_text(json.dumps({"lat": lat, "lon": lon, "city": city}))
                    break
                except Exception:
                    continue
            if lat == 0.0 and lon == 0.0:
                lat, lon, city = 52.52, 13.41, "Local"

    url = (
        f"https://api.open-meteo.com/v1/forecast?latitude={lat:.4f}&longitude={lon:.4f}"
        "&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=5"
    )
    for attempt in range(2):
        try:
            with urllib.request.urlopen(url, timeout=5) as r:
                data = json.loads(r.read().decode())
            cur = data.get("current", {})
            code = int(cur.get("weather_code", 0))
            desc, icon = WMO_CODES.get(code, ("Clear", "󰖙"))
            daily = data.get("daily", {})
            days = []
            for i, dt_str in enumerate(daily.get("time", [])[:5]):
                dc = int(daily.get("weather_code", [0] * 5)[i])
                _, dicon = WMO_CODES.get(dc, ("Clear", "󰖙"))
                dt = datetime.date.fromisoformat(dt_str)
                days.append({
                    "day": dt.strftime("%a"),
                    "icon": dicon,
                    "max": round(daily.get("temperature_2m_max", [0] * 5)[i]),
                    "min": round(daily.get("temperature_2m_min", [0] * 5)[i]),
                })
            result = {
                "ok": True,
                "city": city,
                "temp": round(cur.get("temperature_2m", 0)),
                "feelsLike": round(cur.get("apparent_temperature", 0)),
                "humidity": int(cur.get("relative_humidity_2m", 0)),
                "wind": round(cur.get("wind_speed_10m", 0)),
                "description": desc,
                "icon": icon,
                "forecast": days,
                "updatedAt": int(time.time()),
            }
            weather_cache.write_text(json.dumps(result))
            print(json.dumps(result))
            return
        except Exception:
            time.sleep(0.5)

    if weather_cache.exists():
        print(weather_cache.read_text())
    else:
        print(json.dumps({"ok": False, "city": city, "temp": 0, "description": "Offline", "icon": "󰖐", "forecast": []}))


def _hypr_is_lua() -> bool:
    return (Path.home() / ".config" / "hypr" / "hyprland.lua").exists()


def _hypr_apply(lua_code: str, conf_batch: str):
    if _hypr_is_lua():
        subprocess.run(["hyprctl", "eval", lua_code], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        subprocess.run(["hyprctl", "--batch", conf_batch], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def _hypr_get(opt: str):
    try:
        out = subprocess.check_output(["hyprctl", "getoption", opt, "-j"], text=True, timeout=2)
        d = json.loads(out)
        if "bool" in d:
            return d["bool"]
        if "int" in d:
            return d["int"]
        if "float" in d:
            return d["float"]
        return d.get("custom") or d.get("str")
    except Exception:
        return None


def toggle_gamemode(action: str = "toggle"):
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    state_file = RUN_DIR / "gamemode-state.json"
    currently_on = state_file.exists()
    want_on = (not currently_on) if action == "toggle" else (action == "on")

    if want_on and not currently_on:
        try:
            prev_pp = subprocess.check_output(["powerprofilesctl", "get"], text=True, timeout=2).strip()
        except Exception:
            prev_pp = "balanced"
        saved = {
            "blur": bool(_hypr_get("decoration:blur:enabled")),
            "shadow": bool(_hypr_get("decoration:shadow:enabled")),
            "rounding": int(_hypr_get("decoration:rounding") or 14),
            "animations": bool(_hypr_get("animations:enabled")),
            "gaps_in": 4,
            "gaps_out": 6,
            "power_profile": prev_pp,
        }
        state_file.write_text(json.dumps(saved))
        lua_on = (
            "hl.config({"
            " animations = { enabled = false },"
            " decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },"
            " general = { gaps_in = 0, gaps_out = 0, border_size = 1 }"
            " })"
        )
        batch = " ; ".join([
            "keyword animations:enabled 0",
            "keyword decoration:shadow:enabled 0",
            "keyword decoration:blur:enabled 0",
            "keyword general:gaps_in 0",
            "keyword general:gaps_out 0",
            "keyword general:border_size 1",
            "keyword decoration:rounding 0",
        ])
        _hypr_apply(lua_on, batch)
        subprocess.run(["powerprofilesctl", "set", "performance"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run([sys.executable, str(CONFIG_DIR / "tools" / "aether-config.py"),
                        "set", "modes.game_mode", "true"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print(json.dumps({"game_mode": True}))
    elif not want_on and currently_on:
        saved = json.loads(state_file.read_text())
        state_file.unlink(missing_ok=True)
        b_anim = "true" if saved.get("animations", True) else "false"
        b_shad = "true" if saved.get("shadow", True) else "false"
        b_blur = "true" if saved.get("blur", True) else "false"
        r = int(saved.get("rounding", 14))
        gi = int(saved.get("gaps_in", 4))
        go = int(saved.get("gaps_out", 6))
        lua_off = (
            "hl.config({"
            f" animations = {{ enabled = {b_anim} }},"
            f" decoration = {{ rounding = {r}, shadow = {{ enabled = {b_shad} }}, blur = {{ enabled = {b_blur} }} }},"
            f" general = {{ gaps_in = {gi}, gaps_out = {go}, border_size = 2 }}"
            " })"
        )
        batch = " ; ".join([
            f"keyword animations:enabled {1 if saved.get('animations', True) else 0}",
            f"keyword decoration:shadow:enabled {1 if saved.get('shadow', True) else 0}",
            f"keyword decoration:blur:enabled {1 if saved.get('blur', True) else 0}",
            f"keyword general:gaps_in {gi}",
            f"keyword general:gaps_out {go}",
            "keyword general:border_size 2",
            f"keyword decoration:rounding {r}",
        ])
        _hypr_apply(lua_off, batch)
        subprocess.run(["powerprofilesctl", "set", saved.get("power_profile", "balanced")],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run([sys.executable, str(CONFIG_DIR / "tools" / "aether-config.py"),
                        "set", "modes.game_mode", "false"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print(json.dumps({"game_mode": False}))
    else:
        print(json.dumps({"game_mode": currently_on}))


def toggle_monolith(action: str = "toggle"):
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    state_file = RUN_DIR / "monolith-state.json"
    currently_on = state_file.exists()
    want_on = (not currently_on) if action == "toggle" else (action == "on")

    cfg_script = str(CONFIG_DIR / "tools" / "aether-config.py")
    theme_script = str(CONFIG_DIR / "tools" / "aether-theme.py")

    if want_on and not currently_on:
        cfg = json.loads((CONFIG_DIR / "config.json").read_text()) if (CONFIG_DIR / "config.json").exists() else {}
        saved = {
            "profile": cfg.get("general", {}).get("profile", "liquid-glass"),
            "theme_source": cfg.get("theme", {}).get("source", "wallpaper"),
            "bar_autohide": cfg.get("bar", {}).get("autohide", False),
            "rounding": cfg.get("general", {}).get("rounding", 14),
        }
        state_file.write_text(json.dumps(saved))
        lua_on = "hl.config({ decoration = { rounding = 0, blur = { enabled = false } }, general = { gaps_in = 0, gaps_out = 0, border_size = 1 } })"
        batch = " ; ".join([
            "keyword decoration:blur:enabled 0",
            "keyword general:gaps_in 0",
            "keyword general:gaps_out 0",
            "keyword general:border_size 1",
            "keyword decoration:rounding 0",
        ])
        _hypr_apply(lua_on, batch)
        subprocess.run([sys.executable, cfg_script, "set", "general.profile", '"monolith"'], stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, cfg_script, "set", "bar.autohide", "true"], stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, cfg_script, "set", "modes.monolith_mode", "true"], stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, theme_script, "monolith"], stdout=subprocess.DEVNULL)
        print(json.dumps({"monolith_mode": True}))
    elif not want_on and currently_on:
        saved = json.loads(state_file.read_text())
        state_file.unlink(missing_ok=True)
        r = saved.get("rounding", 14)
        lua_off = f"hl.config({{ decoration = {{ rounding = {r}, blur = {{ enabled = true }} }}, general = {{ gaps_in = 4, gaps_out = 6, border_size = 2 }} }})"
        batch = " ; ".join([
            "keyword decoration:blur:enabled 1",
            "keyword general:gaps_in 4",
            "keyword general:gaps_out 6",
            "keyword general:border_size 2",
            f"keyword decoration:rounding {r}",
        ])
        _hypr_apply(lua_off, batch)
        subprocess.run([sys.executable, cfg_script, "set", "general.profile", json.dumps(saved.get("profile", "liquid-glass"))], stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, cfg_script, "set", "bar.autohide", json.dumps(saved.get("bar_autohide", False))], stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, cfg_script, "set", "modes.monolith_mode", "false"], stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, theme_script, saved.get("theme_source", "wallpaper")], stdout=subprocess.DEVNULL)
        print(json.dumps({"monolith_mode": False}))
    else:
        print(json.dumps({"monolith_mode": currently_on}))


def screentime(tick: bool = False):
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    st_file = CACHE_DIR / "screentime.json"
    today = datetime.date.today().isoformat()
    data = {"date": today, "minutes": 0}
    if st_file.exists():
        try:
            loaded = json.loads(st_file.read_text())
            if loaded.get("date") == today:
                data = loaded
        except Exception:
            pass
    if tick:
        data["minutes"] = int(data.get("minutes", 0)) + 1
        st_file.write_text(json.dumps(data))
    print(json.dumps(data))


def main():
    if len(sys.argv) < 2:
        sys.exit(1)
    cmd = sys.argv[1]
    if cmd == "processes":
        sort_by = sys.argv[2] if len(sys.argv) > 2 else "cpu"
        query = sys.argv[3] if len(sys.argv) > 3 else ""
        list_processes(sort_by, query)
    elif cmd == "kill":
        safe_kill_process(int(sys.argv[2]))
    elif cmd == "wifi-list":
        wifi_list()
    elif cmd == "wifi-toggle":
        cur = subprocess.check_output(["nmcli", "radio", "wifi"], text=True).strip()
        nxt = "off" if cur == "enabled" else "on"
        subprocess.run(["nmcli", "radio", "wifi", nxt], check=False)
        print(json.dumps({"enabled": nxt == "on"}))
    elif cmd == "wifi-connect":
        wifi_connect(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "")
    elif cmd == "bt-list":
        bt_list()
    elif cmd == "bt-toggle":
        show = subprocess.check_output(["bluetoothctl", "show"], text=True)
        nxt = "off" if "Powered: yes" in show else "on"
        subprocess.run(["bluetoothctl", "power", nxt], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print(json.dumps({"powered": nxt == "on"}))
    elif cmd == "bt-connect":
        subprocess.run(["bluetoothctl", "connect", sys.argv[2]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif cmd == "bt-disconnect":
        subprocess.run(["bluetoothctl", "disconnect", sys.argv[2]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif cmd == "bt-scan":
        subprocess.Popen(["bluetoothctl", "--timeout", "8", "scan", "on"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print(json.dumps({"scanning": True}))
    elif cmd == "gamma":
        apply_gamma(sys.argv[2] if len(sys.argv) > 2 else "off")
    elif cmd == "wallpapers":
        list_wallpapers(sys.argv[2] if len(sys.argv) > 2 else "~/Pictures/Wallpapers")
    elif cmd == "weather":
        lat = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0
        lon = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0
        city = sys.argv[4] if len(sys.argv) > 4 else "Auto"
        fetch_weather(lat, lon, city)
    elif cmd == "gamemode":
        toggle_gamemode(sys.argv[2] if len(sys.argv) > 2 else "toggle")
    elif cmd == "monolith":
        toggle_monolith(sys.argv[2] if len(sys.argv) > 2 else "toggle")
    elif cmd == "screentime":
        screentime("--tick" in sys.argv)
    else:
        print(f"Unknown command: {cmd}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
