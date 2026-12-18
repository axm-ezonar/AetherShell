#!/usr/bin/env python3
"""
AetherShell PipeWire Audio Engine Backend.
Supports per-app volume/mute, sink/source switching, L/R balance, Mono toggle,
and PipeWire filter-chain EQ presets (Flat, Bass Boost, Vocal, Studio, Late Night).
"""

import json
import os
import signal
import subprocess
import sys
from pathlib import Path

RUN_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "aether-shell"
STATE_FILE = RUN_DIR / "audio-state.json"
EQ_PID_FILE = RUN_DIR / "eq-filter.pid"
MONO_MOD_FILE = RUN_DIR / "mono-module.id"

EQ_PRESETS = {
    "flat": [0.0, 0.0, 0.0, 0.0, 0.0],
    "bass": [5.5, 3.0, 0.0, -0.5, 1.0],
    "vocal": [-2.0, 0.5, 4.0, 3.0, -1.0],
    "studio": [1.5, 0.0, -0.5, 1.5, 2.0],
    "night": [-3.0, 1.5, 2.5, 1.0, -3.5],
}


def load_state() -> dict:
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    if STATE_FILE.exists():
        try:
            return json.loads(STATE_FILE.read_text())
        except Exception:
            pass
    return {"eq": "flat", "balance": 0.0, "mono": False}


def save_state(st: dict):
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    STATE_FILE.write_text(json.dumps(st))


def pactl_json(args: list[str]):
    try:
        out = subprocess.check_output(["pactl", "-f", "json"] + args, text=True, timeout=3)
        return json.loads(out)
    except Exception:
        return []


def default_name(kind: str) -> str:
    try:
        return subprocess.check_output(["pactl", f"get-default-{kind}"], text=True, timeout=2).strip()
    except Exception:
        return ""


def parse_vol_pct(vol_obj: dict) -> tuple[int, int]:
    if not isinstance(vol_obj, dict):
        return (50, 50)
    vals = []
    for ch_data in vol_obj.values():
        vp = ch_data.get("value_percent", "50%").rstrip("%")
        try:
            vals.append(int(vp))
        except ValueError:
            vals.append(50)
    if not vals:
        return (50, 50)
    if len(vals) == 1:
        return (vals[0], vals[0])
    return (vals[0], vals[1])


def status():
    st = load_state()
    def_sink = default_name("sink")
    def_source = default_name("source")

    sinks = []
    for s in pactl_json(["list", "sinks"]):
        name = s.get("name", "")
        if "aether_eq" in name or "aether_mono" in name:
            continue
        vl, vr = parse_vol_pct(s.get("volume", {}))
        sinks.append({
            "id": s.get("index"),
            "name": name,
            "description": s.get("description") or name,
            "volume": round((vl + vr) / 2),
            "left": vl,
            "right": vr,
            "muted": bool(s.get("mute", False)),
            "isDefault": name == def_sink,
        })

    sources = []
    for s in pactl_json(["list", "sources"]):
        name = s.get("name", "")
        if ".monitor" in name:
            continue
        vl, vr = parse_vol_pct(s.get("volume", {}))
        sources.append({
            "id": s.get("index"),
            "name": name,
            "description": s.get("description") or name,
            "volume": round((vl + vr) / 2),
            "muted": bool(s.get("mute", False)),
            "isDefault": name == def_source,
        })

    apps = []
    for si in pactl_json(["list", "sink-inputs"]):
        props = si.get("properties", {})
        app_name = props.get("application.name") or props.get("media.name") or "Audio Stream"
        if app_name.lower() in ("serpantinum-audio", "aether-vis"):
            continue
        vl, vr = parse_vol_pct(si.get("volume", {}))
        apps.append({
            "id": si.get("index"),
            "name": app_name,
            "media": props.get("media.name") or "",
            "icon": props.get("application.icon_name") or props.get("application.process.binary") or "",
            "volume": round((vl + vr) / 2),
            "muted": bool(si.get("mute", False)),
        })

    print(json.dumps({
        "sinks": sinks,
        "sources": sources,
        "apps": apps,
        "eq": st.get("eq", "flat"),
        "balance": st.get("balance", 0.0),
        "mono": bool(st.get("mono", False)),
    }))


def set_balance(bal: float):
    bal = max(-1.0, min(1.0, bal))
    st = load_state()
    st["balance"] = round(bal, 2)
    save_state(st)

    # Read current base volume of default sink
    sinks = pactl_json(["list", "sinks"])
    def_sink = default_name("sink")
    base = 70
    for s in sinks:
        if s.get("name") == def_sink:
            vl, vr = parse_vol_pct(s.get("volume", {}))
            base = max(vl, vr, 5)
            break
    left = int(round(base * (1.0 if bal <= 0 else (1.0 - bal))))
    right = int(round(base * (1.0 if bal >= 0 else (1.0 + bal))))
    subprocess.run(["pactl", "set-sink-volume", "@DEFAULT_SINK@", f"{left}%", f"{right}%"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print(json.dumps({"balance": st["balance"], "left": left, "right": right}))


def set_mono(enabled: bool):
    st = load_state()
    if MONO_MOD_FILE.exists():
        mod_id = MONO_MOD_FILE.read_text().strip()
        if mod_id.isdigit():
            subprocess.run(["pactl", "unload-module", mod_id],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        MONO_MOD_FILE.unlink(missing_ok=True)

    if enabled:
        master = default_name("sink")
        try:
            mod_id = subprocess.check_output(
                ["pactl", "load-module", "module-remap-sink",
                 f"master={master}", "sink_name=aether_mono",
                 "channels=2", "channel_map=mono,mono",
                 "sink_properties=device.description=AetherShell-Mono"],
                text=True, timeout=3,
            ).strip()
            MONO_MOD_FILE.write_text(mod_id)
            subprocess.run(["pactl", "set-default-sink", "aether_mono"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except Exception:
            enabled = False
    st["mono"] = enabled
    save_state(st)
    print(json.dumps({"mono": enabled}))


def stop_eq():
    if EQ_PID_FILE.exists():
        try:
            pid = int(EQ_PID_FILE.read_text().strip())
            comm = Path(f"/proc/{pid}/comm").read_text().strip()
            if comm == "pipewire":
                os.kill(pid, signal.SIGTERM)
        except Exception:
            pass
        EQ_PID_FILE.unlink(missing_ok=True)


def set_eq(preset: str):
    preset = preset.lower()
    if preset not in EQ_PRESETS:
        preset = "flat"
    st = load_state()
    stop_eq()
    if preset != "flat":
        gains = EQ_PRESETS[preset]
        freqs = [60.0, 230.0, 910.0, 3600.0, 12000.0]
        eq_conf = RUN_DIR / "aether-eq.conf"
        nodes = []
        links = []
        for idx, (freq, gain) in enumerate(zip(freqs, gains), start=1):
            btype = "bq_lowshelf" if idx == 1 else ("bq_highshelf" if idx == 5 else "bq_peaking")
            nodes.append(
                f'{{ type = builtin name = eq_band_{idx} label = {btype} '
                f'control = {{ "Freq" = {freq} "Q" = 1.0 "Gain" = {gain} }} }}'
            )
            if idx > 1:
                links.append(f'{{ output = "eq_band_{idx - 1}:Out" input = "eq_band_{idx}:In" }}')
        conf_text = f"""context.modules = [
  {{ name = libpipewire-module-filter-chain
    args = {{
      node.description = "AetherShell EQ ({preset.title()})"
      media.name = "AetherShell EQ"
      filter.graph = {{
        nodes = [
          {" ".join(nodes)}
        ]
        links = [
          {" ".join(links)}
        ]
      }}
      audio.channels = 2
      audio.position = [ FL FR ]
      capture.props = {{
        node.name = "aether_eq_sink"
        media.class = Audio/Sink
        priority.session = 1500
      }}
      playback.props = {{
        node.name = "aether_eq_out"
        node.passive = true
      }}
    }}
  }}
]
"""
        eq_conf.write_text(conf_text)
        proc = subprocess.Popen(
            ["pipewire", "-c", str(eq_conf)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        EQ_PID_FILE.write_text(str(proc.pid))
    st["eq"] = preset
    save_state(st)
    print(json.dumps({"eq": preset}))


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    if cmd == "status":
        status()
    elif cmd == "set-sink":
        subprocess.run(["pactl", "set-default-sink", sys.argv[2]], check=False)
    elif cmd == "set-source":
        subprocess.run(["pactl", "set-default-source", sys.argv[2]], check=False)
    elif cmd == "app-vol":
        subprocess.run(["pactl", "set-sink-input-volume", sys.argv[2], f"{int(sys.argv[3])}%"], check=False)
    elif cmd == "app-mute":
        subprocess.run(["pactl", "set-sink-input-mute", sys.argv[2], "toggle"], check=False)
    elif cmd == "balance":
        set_balance(float(sys.argv[2]))
    elif cmd == "mono":
        set_mono(sys.argv[2].lower() in ("1", "true", "on"))
    elif cmd == "eq":
        set_eq(sys.argv[2])
    else:
        print(f"Unknown command: {cmd}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
