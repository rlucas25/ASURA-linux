#!/usr/bin/env python3
"""Event-driven sysfs backlight watcher using inotify + POLLPRI."""

import ctypes
import ctypes.util
import json
import os
import select
import signal
import sys
import time
from pathlib import Path


def sig_handler(_signum, _frame):
    sys.exit(0)


signal.signal(signal.SIGINT, sig_handler)
signal.signal(signal.SIGTERM, sig_handler)

BACKLIGHT_DIR = Path("/sys/class/backlight")
TYPE_PRIORITY = {"raw": 0, "platform": 1, "firmware": 2}

IN_NONBLOCK = 0x00000800
IN_CLOEXEC = 0x00080000
IN_MODIFY = 0x00000002
IN_CLOSE_WRITE = 0x00000008


def read_int(path: Path) -> int | None:
    """Read an integer from a sysfs attribute file."""
    try:
        return int(path.read_text().strip())
    except (OSError, ValueError):
        return None


def find_backlight_device() -> tuple[Path, int] | None:
    """Select the primary backlight sysfs directory and its max_brightness."""
    if not BACKLIGHT_DIR.exists():
        return None

    candidates: list[tuple[int, str, Path, int]] = []
    for entry in BACKLIGHT_DIR.iterdir():
        max_val = read_int(entry / "max_brightness")
        if max_val is None or max_val <= 0:
            continue
        if not (entry / "brightness").exists():
            continue
        dev_type = ""
        try:
            dev_type = (entry / "type").read_text().strip().lower()
        except OSError:
            pass
        prio = TYPE_PRIORITY.get(dev_type, 3)
        candidates.append((prio, entry.name, entry, max_val))

    if not candidates:
        return None
    candidates.sort(key=lambda item: (item[0], item[1]))
    _, _, chosen, max_val = candidates[0]
    return chosen, max_val


def setup_inotify(brightness_path: Path) -> int | None:
    """Initialize a non-blocking inotify fd watching brightness attribute writes."""
    try:
        libc_name = ctypes.util.find_library("c") or "libc.so.6"
        libc = ctypes.CDLL(libc_name, use_errno=True)
        libc.inotify_init1.argtypes = [ctypes.c_int]
        libc.inotify_init1.restype = ctypes.c_int
        libc.inotify_add_watch.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_uint32]
        libc.inotify_add_watch.restype = ctypes.c_int

        ifd = libc.inotify_init1(IN_NONBLOCK | IN_CLOEXEC)
        if ifd < 0:
            return None

        wd = libc.inotify_add_watch(
            ifd,
            str(brightness_path).encode("utf-8"),
            IN_MODIFY | IN_CLOSE_WRITE,
        )
        if wd < 0:
            os.close(ifd)
            return None
        return ifd
    except Exception:
        return None


def compute_percent(raw: int, max_val: int) -> int:
    return max(0, min(100, round((raw / max_val) * 100)))


def read_current_raw(dev: Path) -> int | None:
    val = read_int(dev / "brightness")
    if val is not None:
        return val
    return read_int(dev / "actual_brightness")


def emit_state(device_name: str, pct: int, raw: int, max_val: int, initial: bool) -> None:
    payload = {
        "available": True,
        "device": device_name,
        "brightness": pct,
        "raw": raw,
        "max": max_val,
        "initial": initial,
    }
    print(json.dumps(payload), flush=True)


def main() -> int:
    found = find_backlight_device()
    if found is None:
        print(json.dumps({"available": False}), flush=True)
        return 0

    dev, max_val = found
    brightness_path = dev / "brightness"
    actual_path = dev / "actual_brightness"

    raw = read_current_raw(dev)
    if raw is None:
        print(json.dumps({"available": False}), flush=True)
        return 0

    last_pct = compute_percent(raw, max_val)
    emit_state(dev.name, last_pct, raw, max_val, initial=True)

    ifd = setup_inotify(brightness_path)
    sysfs_fds: list[int] = []
    for attr_path in (brightness_path, actual_path):
        if attr_path.exists():
            afd = None
            try:
                afd = os.open(attr_path, os.O_RDONLY)
                os.lseek(afd, 0, os.SEEK_SET)
                os.read(afd, 64)
                sysfs_fds.append(afd)
            except OSError:
                if afd is not None:
                    try:
                        os.close(afd)
                    except OSError:
                        pass

    poller = select.poll()
    has_events = False
    if ifd is not None:
        poller.register(ifd, select.POLLIN)
        has_events = True
    for afd in sysfs_fds:
        poller.register(afd, select.POLLPRI | select.POLLERR)
        has_events = True

    try:
        while True:
            if has_events:
                events = poller.poll()
                for fd, _mask in events:
                    if ifd is not None and fd == ifd:
                        while True:
                            try:
                                chunk = os.read(ifd, 4096)
                                if not chunk:
                                    break
                            except BlockingIOError:
                                break
                            except OSError:
                                break
                    elif fd in sysfs_fds:
                        try:
                            os.lseek(fd, 0, os.SEEK_SET)
                            os.read(fd, 64)
                        except OSError:
                            pass
            else:
                time.sleep(0.5)

            new_raw = read_current_raw(dev)
            if new_raw is None:
                continue
            new_pct = compute_percent(new_raw, max_val)
            if new_pct != last_pct:
                last_pct = new_pct
                emit_state(dev.name, new_pct, new_raw, max_val, initial=False)
    finally:
        if ifd is not None:
            try:
                os.close(ifd)
            except OSError:
                pass
        for afd in sysfs_fds:
            try:
                os.close(afd)
            except OSError:
                pass


if __name__ == "__main__":
    sys.exit(main())
