#!/usr/bin/env python3
import sys
import fcntl
import time

KEY_LEFTALT = 56
KEY_RIGHTALT = 100
KEY_MAX = 0x2ff
buf_len = (KEY_MAX + 7) // 8
EVIOCGKEY = (2 << 30) | (buf_len << 16) | (69 << 8) | 24

devs = []
try:
    with open('/proc/bus/input/devices') as f:
        text = f.read()
    for s in text.split('\n\n'):
        if 'Handlers=' in s and 'kbd' in s:
            for part in s.split():
                if part.startswith('event'):
                    devs.append('/dev/input/' + part)
except Exception:
    pass

fds = []
for d in devs:
    try:
        fds.append(open(d, 'rb'))
    except Exception:
        pass

if not fds:
    print("UNAVAILABLE", flush=True)
    sys.exit(1)

def is_alt_down():
    buf = bytearray(buf_len)
    for fd in fds:
        try:
            fcntl.ioctl(fd.fileno(), EVIOCGKEY, buf)
            if (buf[KEY_LEFTALT // 8] & (1 << (KEY_LEFTALT % 8))) or (buf[KEY_RIGHTALT // 8] & (1 << (KEY_RIGHTALT % 8))):
                return True
        except Exception:
            pass
    return False

# Small grace period to allow modifier state to register on open
time.sleep(0.04)

while is_alt_down():
    time.sleep(0.02)

print("RELEASED", flush=True)
sys.exit(0)

