#!/usr/bin/env python3
"""Event-driven Hyprland client/monitor watcher and Smart Dodge engine for ASURA Dock."""

import json
import os
import select
import signal
import socket
import subprocess
import sys
import time


TRIGGER_EVENTS = (
    "openwindow>>",
    "closewindow>>",
    "activewindow>>",
    "activewindowv2>>",
    "movewindow>>",
    "movewindowv2>>",
    "workspace>>",
    "workspacev2>>",
    "activespecial>>",
    "activespecialv2>>",
    "focusedmon>>",
    "focusedmonv2>>",
    "fullscreen>>",
    "changefloatingmode>>",
    "windowtitlev2>>",
    "monitoradded>>",
    "monitorremoved>>",
    "moveintogroup>>",
    "moveoutofgroup>>",
)


def _sig_handler(_signum, _frame):
    sys.exit(0)


signal.signal(signal.SIGINT, _sig_handler)
signal.signal(signal.SIGTERM, _sig_handler)


def _run_hyprctl_json(subcmd):
    try:
        res = subprocess.run(
            ["hyprctl", subcmd, "-j"],
            capture_output=True,
            text=True,
            timeout=2,
        )
        if res.returncode == 0 and res.stdout.strip():
            return json.loads(res.stdout)
    except Exception:
        pass
    return None


def normalize_monitors(raw_monitors):
    if not isinstance(raw_monitors, list):
        return []
    monitors = []
    primary_idx = -1
    for idx, m in enumerate(raw_monitors):
        if not isinstance(m, dict) or m.get("disabled"):
            continue
        scale = float(m.get("scale") or 1.0)
        if scale <= 0:
            scale = 1.0
        w = float(m.get("width") or 1920) / scale
        h = float(m.get("height") or 1080) / scale
        transform = int(m.get("transform") or 0)
        if transform in (1, 3, 5, 7):
            w, h = h, w
        x = float(m.get("x") or 0)
        y = float(m.get("y") or 0)
        active_ws = m.get("activeWorkspace") or {}
        ws_id = int(active_ws.get("id") or 0)
        ws_name = str(active_ws.get("name") or (str(ws_id) if ws_id else "")).strip()
        special_ws = m.get("specialWorkspace") or {}
        special_ws_id = int(special_ws.get("id") or 0)
        special_ws_name = str(special_ws.get("name") or "").strip()
        focused = bool(m.get("focused", False))
        if primary_idx == -1 and x == 0 and y == 0:
            primary_idx = len(monitors)
        monitors.append({
            "id": m.get("id"),
            "name": str(m.get("name") or ""),
            "x": x,
            "y": y,
            "width": w,
            "height": h,
            "scale": scale,
            "activeWorkspaceId": ws_id,
            "activeWorkspaceName": ws_name,
            "activeSpecialWorkspaceId": special_ws_id,
            "activeSpecialWorkspaceName": special_ws_name,
            "focused": focused,
            "isPrimary": False,
        })
    if monitors:
        if primary_idx == -1:
            primary_idx = 0
        monitors[primary_idx]["isPrimary"] = True
    return monitors


def normalize_clients(raw_clients, active_address="", monitors=None):
    if not isinstance(raw_clients, list):
        return []
    mon_id_map = {}
    for m in (monitors or []):
        if m.get("id") is not None:
            mon_id_map[m["id"]] = m["name"]

    clients = []
    norm_active = str(active_address or "").lower()
    for c in raw_clients:
        if not isinstance(c, dict):
            continue
        if c.get("mapped") is False or c.get("hidden") is True:
            continue
        ws = c.get("workspace") or {}
        ws_id = int(ws.get("id") or 0)
        ws_name = str(ws.get("name") or "").strip()
        ws_type = str(ws.get("type") or "").strip().lower()
        is_special = (ws_type == "special") or (ws_id < 0) or ws_name.startswith("special:")
        if ws_id == 0 and not ws_name:
            # Skip truly unmapped/invalid workspaces
            continue
        addr = str(c.get("address") or "")
        klass = str(c.get("class") or "").strip()
        init_klass = str(c.get("initialClass") or "").strip()
        if not klass and not init_klass:
            continue
        at = c.get("at") or [0, 0]
        size = c.get("size") or [0, 0]
        mon_val = c.get("monitor")
        mon_name = mon_id_map.get(mon_val, str(mon_val or ""))
        fs_raw = c.get("fullscreen", 0)
        is_fs = bool(fs_raw) if isinstance(fs_raw, bool) else (int(fs_raw or 0) > 0)
        clients.append({
            "address": addr,
            "class": klass or init_klass,
            "initialClass": init_klass or klass,
            "title": str(c.get("title") or "").strip(),
            "workspaceId": ws_id,
            "workspaceName": ws_name,
            "isSpecial": is_special,
            "monitorName": mon_name,
            "at": [float(at[0]), float(at[1])] if len(at) >= 2 else [0.0, 0.0],
            "size": [float(size[0]), float(size[1])] if len(size) >= 2 else [0.0, 0.0],
            "floating": bool(c.get("floating", False)),
            "fullscreen": is_fs,
            "focused": bool(norm_active and addr.lower() == norm_active),
        })
    return clients


def compute_dodge_state(
    monitor,
    clients,
    dock_position="bottom",
    dock_thickness=64.0,
    edge_margin=10.0,
    bar_offset=0.0,
    dock_length_ratio=0.70,
):
    """Return True if any visible window on monitor's active workspace overlaps the dock zone."""
    if not monitor or not clients:
        return False

    mon_name = monitor.get("name", "")
    active_ws = int(monitor.get("activeWorkspaceId") or 0)
    active_ws_name = str(monitor.get("activeWorkspaceName") or "").strip()
    active_special_ws = int(monitor.get("activeSpecialWorkspaceId") or 0)
    active_special_name = str(monitor.get("activeSpecialWorkspaceName") or "").strip()
    mx = float(monitor.get("x", 0.0))
    my = float(monitor.get("y", 0.0))
    mw = float(monitor.get("width", 1920.0))
    mh = float(monitor.get("height", 1080.0))

    pad = 4.0
    total_depth = float(dock_thickness) + float(edge_margin) + float(bar_offset) + pad

    if dock_position == "top":
        span_w = mw * dock_length_ratio
        dx1 = mx + (mw - span_w) / 2.0
        dx2 = dx1 + span_w
        dy1 = my
        dy2 = my + total_depth
    elif dock_position == "left":
        span_h = mh * dock_length_ratio
        dx1 = mx
        dx2 = mx + total_depth
        dy1 = my + (mh - span_h) / 2.0
        dy2 = dy1 + span_h
    elif dock_position == "right":
        span_h = mh * dock_length_ratio
        dx1 = mx + mw - total_depth
        dx2 = mx + mw
        dy1 = my + (mh - span_h) / 2.0
        dy2 = dy1 + span_h
    else:  # bottom
        span_w = mw * dock_length_ratio
        dx1 = mx + (mw - span_w) / 2.0
        dx2 = dx1 + span_w
        dy1 = my + mh - total_depth
        dy2 = my + mh

    for c in clients:
        c_ws_id = int(c.get("workspaceId") or 0)
        c_ws_name = str(c.get("workspaceName") or "").strip()
        on_normal = (active_ws != 0 and c_ws_id == active_ws) or (
            bool(active_ws_name) and c_ws_name == active_ws_name
        )
        on_special = (active_special_ws < 0 and c_ws_id == active_special_ws) or (
            bool(active_special_name) and c_ws_name == active_special_name
        )
        if not (on_normal or on_special):
            continue
        if mon_name and c.get("monitorName") and c.get("monitorName") != mon_name:
            continue
        if c.get("fullscreen"):
            return True

        at = c.get("at") or [0.0, 0.0]
        sz = c.get("size") or [0.0, 0.0]
        cx1 = float(at[0])
        cy1 = float(at[1])
        cx2 = cx1 + float(sz[0])
        cy2 = cy1 + float(sz[1])
        if sz[0] <= 0 or sz[1] <= 0:
            continue

        # Axis-aligned bounding box intersection
        if cx1 < dx2 and cx2 > dx1 and cy1 < dy2 and cy2 > dy1:
            return True

    return False


def build_snapshot():
    raw_monitors = _run_hyprctl_json("monitors") or []
    raw_clients = _run_hyprctl_json("clients") or []
    raw_active = _run_hyprctl_json("activewindow") or {}
    active_addr = str(raw_active.get("address") or "") if isinstance(raw_active, dict) else ""
    monitors = normalize_monitors(raw_monitors)
    clients = normalize_clients(raw_clients, active_addr, monitors)
    return {
        "monitors": monitors,
        "clients": clients,
        "activeAddress": active_addr,
    }


def _emit_snapshot():
    snap = build_snapshot()
    sys.stdout.write(json.dumps(snap, separators=(",", ":")) + "\n")
    sys.stdout.flush()


def run_daemon():
    _emit_snapshot()

    his = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    xdg = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
    sock_path = f"{xdg}/hypr/{his}/.socket2.sock"

    while True:
        if not his or not os.path.exists(sock_path):
            time.sleep(1.5)
            his = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
            sock_path = f"{xdg}/hypr/{his}/.socket2.sock"
            continue
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.connect(sock_path)
            s.setblocking(False)
            buf = ""
            dirty = False
            last_event_ts = 0.0

            while True:
                timeout = 0.04 if dirty else 2.0
                rlist, _, _ = select.select([s], [], [], timeout)
                if rlist:
                    chunk = s.recv(4096).decode("utf-8", errors="ignore")
                    if not chunk:
                        break
                    buf += chunk
                    while "\n" in buf:
                        line, buf = buf.split("\n", 1)
                        line = line.strip()
                        if any(line.startswith(prefix) for prefix in TRIGGER_EVENTS):
                            dirty = True
                            last_event_ts = time.monotonic()
                if dirty and (time.monotonic() - last_event_ts) >= 0.03:
                    dirty = False
                    _emit_snapshot()
            s.close()
        except Exception:
            time.sleep(1.0)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "daemon"
    if cmd == "snapshot":
        _emit_snapshot()
    else:
        run_daemon()


if __name__ == "__main__":
    main()

