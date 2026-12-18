#!/usr/bin/env python3
"""
AetherShell Screenshot & Screen Recording Controller.
Uses grim + satty/swappy + wl-copy for screenshots, and wf-recorder for recording.
"""

import json
import os
import shutil
import signal
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

SHOT_DIR = Path.home() / "Pictures" / "Screenshots"
REC_DIR = Path.home() / "Videos" / "Recordings"
RUN_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "aether-shell"
REC_PID = RUN_DIR / "wf-recorder.pid"
REC_META = RUN_DIR / "recording.json"


def notify(title: str, body: str):
    if shutil.which("notify-send"):
        subprocess.Popen(["notify-send", "-a", "AetherShell", title, body],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def take_screenshot(mode: str, geom: str = "", edit: bool = False):
    SHOT_DIR.mkdir(parents=True, exist_ok=True)
    ts = datetime.now().strftime("%Y%m%d-%H%M%S")
    out_file = SHOT_DIR / f"aether-{ts}.png"

    cmd = ["grim"]
    if mode == "region" and geom:
        cmd += ["-g", geom]
    elif mode == "region" and shutil.which("slurp"):
        try:
            g = subprocess.check_output(["slurp"], text=True).strip()
            if not g:
                return
            cmd += ["-g", g]
        except Exception:
            return
    elif mode == "window":
        try:
            win = json.loads(subprocess.check_output(["hyprctl", "activewindow", "-j"], text=True))
            x, y = win["at"]
            w, h = win["size"]
            cmd += ["-g", f"{x},{y} {w}x{h}"]
        except Exception:
            pass

    cmd.append(str(out_file))
    subprocess.run(cmd, check=True)

    # Copy to clipboard automatically
    with open(out_file, "rb") as f:
        subprocess.Popen(["wl-copy", "--type", "image/png"], stdin=f,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    if edit:
        if shutil.which("satty"):
            subprocess.Popen(["satty", "--filename", str(out_file), "--output-filename", str(out_file)],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        elif shutil.which("swappy"):
            subprocess.Popen(["swappy", "-f", str(out_file), "-o", str(out_file)],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

    notify("Screenshot Saved", f"Copied & saved to {out_file.name}")
    print(json.dumps({"ok": True, "path": str(out_file)}))


def is_recording() -> tuple[bool, int]:
    if not REC_PID.exists():
        return (False, 0)
    try:
        pid = int(REC_PID.read_text().strip())
        if Path(f"/proc/{pid}/comm").read_text().strip() == "wf-recorder":
            return (True, pid)
    except Exception:
        pass
    REC_PID.unlink(missing_ok=True)
    return (False, 0)


def toggle_recording(geom: str = ""):
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    active, pid = is_recording()
    if active:
        os.kill(pid, signal.SIGINT)
        REC_PID.unlink(missing_ok=True)
        path = ""
        if REC_META.exists():
            try:
                path = json.loads(REC_META.read_text()).get("path", "")
            except Exception:
                pass
            REC_META.unlink(missing_ok=True)
        notify("Recording Stopped", f"Saved {Path(path).name}" if path else "Recording saved")
        print(json.dumps({"recording": False, "path": path}))
        return

    REC_DIR.mkdir(parents=True, exist_ok=True)
    ts = datetime.now().strftime("%Y%m%d-%H%M%S")
    out_file = REC_DIR / f"aether-{ts}.mp4"
    cmd = ["wf-recorder", "-f", str(out_file), "-c", "libx264", "-p", "preset=veryfast"]
    if geom:
        cmd += ["-g", geom]
    p = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    REC_PID.write_text(str(p.pid))
    REC_META.write_text(json.dumps({"recording": True, "pid": p.pid, "startedAt": int(time.time()), "path": str(out_file)}))
    print(json.dumps({"recording": True, "pid": p.pid, "path": str(out_file)}))


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "full"
    edit = "--edit" in sys.argv
    geom = ""
    if "--geom" in sys.argv:
        idx = sys.argv.index("--geom")
        if idx + 1 < len(sys.argv):
            geom = sys.argv[idx + 1]

    if cmd in ("full", "window", "region"):
        take_screenshot(cmd, geom=geom, edit=edit)
    elif cmd == "record":
        action = sys.argv[2] if len(sys.argv) > 2 else "toggle"
        if action == "status":
            active, pid = is_recording()
            started = 0
            if active and REC_META.exists():
                try:
                    started = json.loads(REC_META.read_text()).get("startedAt", 0)
                except Exception:
                    pass
            print(json.dumps({"recording": active, "pid": pid, "startedAt": started}))
        else:
            toggle_recording(geom=geom)
    else:
        print(f"Unknown command: {cmd}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
