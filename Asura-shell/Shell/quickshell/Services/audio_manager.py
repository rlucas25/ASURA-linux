#!/usr/bin/env python3
import sys
import os
import subprocess
import json
import re

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from icon_resolver import resolve_app_icon

VOL_FILE = os.path.expanduser("~/.config/asura/data/app_volumes.json")

def load_saved_volumes():
    if os.path.exists(VOL_FILE):
        try:
            with open(VOL_FILE, "r") as f:
                return json.load(f)
        except Exception:
            pass
    return {"volumes": {}, "mutes": {}}

def save_app_volume(app_key, vol, muted=None, display_name=None):
    if not app_key:
        return
    data = load_saved_volumes()
    if "volumes" not in data or not isinstance(data["volumes"], dict):
        data["volumes"] = {}
    if vol is not None:
        data["volumes"][app_key] = vol
    if muted is not None:
        if "mutes" not in data or not isinstance(data["mutes"], dict):
            data["mutes"] = {}
        data["mutes"][app_key] = muted
    if display_name:
        if "names" not in data or not isinstance(data["names"], dict):
            data["names"] = {}
        data["names"][app_key] = display_name
    try:
        os.makedirs(os.path.dirname(VOL_FILE), exist_ok=True)
        with open(VOL_FILE, "w") as f:
            json.dump(data, f, indent=2)
    except Exception:
        pass

def forget_app_volume(app_key):
    if not app_key:
        return
    data = load_saved_volumes()
    for section in ("volumes", "mutes", "names"):
        if isinstance(data.get(section), dict):
            data[section].pop(app_key, None)
    try:
        os.makedirs(os.path.dirname(VOL_FILE), exist_ok=True)
        with open(VOL_FILE, "w") as f:
            json.dump(data, f, indent=2)
    except Exception:
        pass

def run_cmd(cmd):
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
        return res.returncode, res.stdout.strip(), res.stderr.strip()
    except Exception as e:
        return -1, "", str(e)

def get_app_icon(name, binary=None):
    return resolve_app_icon(name, binary)

def _shorten_device_name(desc, fallback):
    text = (desc or fallback or "Audio Device").strip()
    for suffix in (" Analog Stereo", " Digital Stereo (IEC958)", " Digital Stereo (HDMI)", " Mono", " Pro Audio", " Built-in Audio"):
        if text.endswith(suffix) and len(text) > len(suffix) + 2:
            text = text[:-len(suffix)].strip()
    return text or "Audio Device"

def _device_icon(name, desc, port, is_input=False):
    blob = f"{name or ''} {desc or ''} {port or ''}".lower()
    if is_input:
        if "headset" in blob or "headphone" in blob or "handsfree" in blob:
            return "headset_mic"
        return "mic"
    if "bluez" in blob or "bluetooth" in blob:
        return "bluetooth_audio"
    if "hdmi" in blob or "displayport" in blob or "tv" in blob:
        return "tv"
    if "headphone" in blob or "headset" in blob or "earbud" in blob or "usb" in blob:
        return "headphones"
    return "speaker"

def _list_pactl_devices(kind, default_name):
    is_input = (kind == "sources")
    code, out, _ = run_cmd(["pactl", "-f", "json", "list", kind])
    devices = []
    if code == 0 and out:
        try:
            raw = json.loads(out)
            if isinstance(raw, list):
                for item in raw:
                    name = str(item.get("name") or "").strip()
                    if not name:
                        continue
                    if is_input and (name.endswith(".monitor") or item.get("monitor_source")):
                        continue
                    desc = str(item.get("description") or name).strip()
                    port = str(item.get("active_port") or "").strip()
                    devices.append({
                        "name": name,
                        "description": desc,
                        "shortName": _shorten_device_name(desc, name),
                        "isDefault": (name == default_name),
                        "icon": _device_icon(name, desc, port, is_input=is_input)
                    })
        except Exception:
            pass
    return devices

def get_audio_info():
    code, out_vol, _ = run_cmd(['wpctl', 'get-volume', '@DEFAULT_AUDIO_SINK@'])
    master_vol = 70
    master_muted = False
    if code == 0 and out_vol:
        m = re.search(r'Volume:\s*([\d.]+)', out_vol)
        if m:
            master_vol = round(float(m.group(1)) * 100)
        master_muted = '[MUTED]' in out_vol

    code, out_mic, _ = run_cmd(['wpctl', 'get-volume', '@DEFAULT_AUDIO_SOURCE@'])
    mic_vol = 80
    mic_muted = False
    if code == 0 and out_mic:
        m = re.search(r'Volume:\s*([\d.]+)', out_mic)
        if m:
            mic_vol = round(float(m.group(1)) * 100)
        mic_muted = '[MUTED]' in out_mic

    code, out_sinks, _ = run_cmd(['pactl', 'list', 'sink-inputs'])
    apps = []

    saved_data = load_saved_volumes()
    saved_vols = saved_data.get("volumes", {})
    saved_mutes = saved_data.get("mutes", {})

    if code == 0 and out_sinks:
        blocks = out_sinks.split('Sink Input #')
        for block in blocks:
            if not block.strip():
                continue
            lines = block.strip().splitlines()
            first_line = lines[0].strip()
            sink_id = first_line.split()[0] if first_line else ""
            if not sink_id.isdigit():
                continue

            app_name = ""
            binary_name = ""
            media_name = ""
            vol = 100
            muted = False

            for line in lines:
                line_str = line.strip()
                if line_str.startswith('application.name ='):
                    m_name = re.search(r'=\s*"(.*)"', line_str)
                    if m_name and m_name.group(1):
                        app_name = m_name.group(1)
                elif line_str.startswith('application.process.binary ='):
                    m_bin = re.search(r'=\s*"(.*)"', line_str)
                    if m_bin and m_bin.group(1):
                        binary_name = m_bin.group(1)
                elif line_str.startswith('media.name ='):
                    m_med = re.search(r'=\s*"(.*)"', line_str)
                    if m_med and m_med.group(1):
                        media_name = m_med.group(1)
                elif line_str.startswith('Mute:'):
                    muted = 'yes' in line_str.lower()
                elif line_str.startswith('Volume:'):
                    m_vol = re.search(r'(\d+)%', line_str)
                    if m_vol:
                        vol = int(m_vol.group(1))

            final_name = app_name or binary_name or media_name or "Application"
            if "spotify" in final_name.lower() or "spotify" in binary_name.lower():
                final_name = "Spotify"

            app_key = final_name.lower().strip()

            if app_key in saved_vols:
                saved_vol = saved_vols[app_key]
                if abs(vol - saved_vol) > 1 and vol == 100:
                    run_cmd(['pactl', 'set-sink-input-volume', str(sink_id), f'{saved_vol}%'])
                    if 'spotify' in app_key:
                        run_cmd(['playerctl', '-p', 'spotify', 'volume', f'{saved_vol/100.0:.2f}'])
                    vol = saved_vol
                elif abs(vol - saved_vol) > 1 and vol != 100:
                    saved_vols[app_key] = vol
                    save_app_volume(app_key, vol)
            if app_key in saved_mutes:
                saved_mute = saved_mutes[app_key]
                if muted != saved_mute and 'spotify' in app_key:
                    run_cmd(['pactl', 'set-sink-input-mute', str(sink_id), '1' if saved_mute else '0'])
                    muted = saved_mute

            apps.append({
                'id': int(sink_id),
                'name': final_name,
                'icon': get_app_icon(final_name, binary_name),
                'volume': vol,
                'muted': muted
            })

    _, def_sink, _ = run_cmd(['pactl', 'get-default-sink'])
    _, def_source, _ = run_cmd(['pactl', 'get-default-source'])
    sinks = _list_pactl_devices('sinks', def_sink)
    sources = _list_pactl_devices('sources', def_source)

    # Build list of all apps whose volume/mute has ever been customized (online + offline)
    saved_names = saved_data.get("names", {}) if isinstance(saved_data.get("names"), dict) else {}
    live_by_key = {}
    for a in apps:
        k = str(a.get("name") or "").lower().strip()
        if k and k not in live_by_key:
            live_by_key[k] = a

    saved_keys = set(saved_vols.keys()) | set(saved_mutes.keys())
    saved_apps = []
    for k in saved_keys:
        if not k:
            continue
        live = live_by_key.get(k)
        if live:
            saved_apps.append({
                'key': k,
                'id': live['id'],
                'name': live['name'],
                'icon': live['icon'],
                'volume': live['volume'],
                'muted': live['muted'],
                'active': True
            })
        else:
            disp_name = saved_names.get(k) or k.title()
            saved_apps.append({
                'key': k,
                'id': -1,
                'name': disp_name,
                'icon': get_app_icon(disp_name, k),
                'volume': int(saved_vols.get(k, 100)),
                'muted': bool(saved_mutes.get(k, False)),
                'active': False
            })
    saved_apps.sort(key=lambda item: (not item['active'], item['name'].lower()))

    return {
        'master': {
            'volume': master_vol,
            'muted': master_muted
        },
        'mic': {
            'volume': mic_vol,
            'muted': mic_muted
        },
        'apps': apps,
        'savedApps': saved_apps,
        'sinks': sinks,
        'sources': sources,
        'defaultSink': def_sink,
        'defaultSource': def_source
    }

def main():
    if len(sys.argv) < 2 or sys.argv[1] == 'get':
        print(json.dumps(get_audio_info()))
        return

    cmd = sys.argv[1]

    if cmd == 'set-app' and len(sys.argv) >= 4:
        app_id = sys.argv[2]
        vol = max(0, min(100, int(sys.argv[3])))
        app_name = sys.argv[4] if len(sys.argv) > 4 else ""
        run_cmd(['pactl', 'set-sink-input-volume', str(app_id), f'{vol}%'])

        if not app_name:
            code, out_sinks, _ = run_cmd(['pactl', 'list', 'sink-inputs'])
            if code == 0 and out_sinks:
                blocks = out_sinks.split('Sink Input #')
                for block in blocks:
                    if block.strip().startswith(str(app_id)):
                        for line in block.splitlines():
                            l = line.strip()
                            if l.startswith('application.name ='):
                                m = re.search(r'=\s*"(.*)"', l)
                                if m:
                                    app_name = m.group(1)
                            elif l.startswith('application.process.binary =') and not app_name:
                                m = re.search(r'=\s*"(.*)"', l)
                                if m:
                                    app_name = m.group(1)

        if 'spotify' in app_name.lower():
            app_name = 'Spotify'
            run_cmd(['playerctl', '-p', 'spotify', 'volume', f'{vol/100.0:.2f}'])

        app_key = app_name.lower().strip()
        if app_key:
            save_app_volume(app_key, vol, display_name=app_name)

        print(json.dumps({'success': True}))

    elif cmd == 'mute-app' and len(sys.argv) >= 3:
        app_id = sys.argv[2]
        app_name = sys.argv[3] if len(sys.argv) > 3 else ""
        run_cmd(['pactl', 'set-sink-input-mute', str(app_id), 'toggle'])

        if not app_name:
            code, out_sinks, _ = run_cmd(['pactl', 'list', 'sink-inputs'])
            if code == 0 and out_sinks:
                blocks = out_sinks.split('Sink Input #')
                for block in blocks:
                    if block.strip().startswith(str(app_id)):
                        for line in block.splitlines():
                            l = line.strip()
                            if l.startswith('application.name ='):
                                m = re.search(r'=\s*"(.*)"', l)
                                if m:
                                    app_name = m.group(1)

        if 'spotify' in app_name.lower():
            app_name = 'Spotify'

        app_key = app_name.lower().strip()
        if app_key:
            saved_data = load_saved_volumes()
            curr_mute = saved_data.get("mutes", {}).get(app_key, False)
            save_app_volume(app_key, saved_data.get("volumes", {}).get(app_key, 100), not curr_mute, display_name=app_name)

        print(json.dumps({'success': True}))

    elif cmd == 'set-saved-app' and len(sys.argv) >= 4:
        app_key = sys.argv[2].lower().strip()
        vol = max(0, min(100, int(sys.argv[3])))
        display_name = sys.argv[4] if len(sys.argv) > 4 else ""
        if app_key:
            save_app_volume(app_key, vol, display_name=display_name or None)
        print(json.dumps({'success': True}))

    elif cmd == 'mute-saved-app' and len(sys.argv) >= 4:
        app_key = sys.argv[2].lower().strip()
        muted = sys.argv[3] in ('1', 'true', 'True', 'yes')
        display_name = sys.argv[4] if len(sys.argv) > 4 else ""
        if app_key:
            saved_data = load_saved_volumes()
            vol = saved_data.get("volumes", {}).get(app_key, 100)
            save_app_volume(app_key, vol, muted, display_name=display_name or None)
        print(json.dumps({'success': True}))

    elif cmd == 'forget-saved-app' and len(sys.argv) >= 3:
        app_key = sys.argv[2].lower().strip()
        if app_key:
            forget_app_volume(app_key)
        print(json.dumps({'success': True}))

    elif cmd == 'set-master' and len(sys.argv) >= 3:
        vol = max(0, min(100, int(sys.argv[2])))
        run_cmd(['wpctl', 'set-volume', '@DEFAULT_AUDIO_SINK@', f'{vol/100:.2f}'])
        print(json.dumps({'success': True}))

    elif cmd == 'mute-master':
        run_cmd(['wpctl', 'set-mute', '@DEFAULT_AUDIO_SINK@', 'toggle'])
        print(json.dumps({'success': True}))

    elif cmd == 'set-mic' and len(sys.argv) >= 3:
        vol = max(0, min(100, int(sys.argv[2])))
        run_cmd(['wpctl', 'set-volume', '@DEFAULT_AUDIO_SOURCE@', f'{vol/100:.2f}'])
        print(json.dumps({'success': True}))

    elif cmd == 'mute-mic':
        run_cmd(['wpctl', 'set-mute', '@DEFAULT_AUDIO_SOURCE@', 'toggle'])
        print(json.dumps({'success': True}))

    else:
        print(json.dumps({'error': 'Invalid command'}))

if __name__ == '__main__':
    main()
