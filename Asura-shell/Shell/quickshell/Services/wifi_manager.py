#!/usr/bin/env python3
import os
import sys
import subprocess
import json
import re

def run_cmd(cmd):
    try:
        env = dict(os.environ)
        env["LC_ALL"] = "C"
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=15, env=env)
        return res.returncode, res.stdout.strip(), res.stderr.strip()
    except subprocess.TimeoutExpired:
        return -1, "", "Command timed out"
    except Exception as e:
        return -1, "", str(e)

def get_wifi_interface():
    code, out, _ = run_cmd(['nmcli', '-t', '-f', 'DEVICE,TYPE', 'dev'])
    if code == 0:
        for line in out.splitlines():
            parts = line.strip().split(':')
            if len(parts) >= 2 and parts[1] == 'wifi':
                return parts[0]
    return 'wlan0'

def get_ip_address(iface):
    if not iface:
        return ""
    code, out, _ = run_cmd(['nmcli', '-t', '-f', 'IP4.ADDRESS', 'dev', 'show', iface])
    if code == 0:
        for line in out.splitlines():
            if line.startswith('IP4.ADDRESS'):
                parts = line.split(':')
                if len(parts) >= 2:
                    return parts[1].split('/')[0].strip()
    return ""

def get_ethernet_info():
    code, out, _ = run_cmd(['nmcli', '-t', '-f', 'DEVICE,TYPE,STATE,CONNECTION', 'dev'])
    if code == 0:
        for line in out.splitlines():
            parts = line.strip().split(':')
            if len(parts) >= 3 and parts[1] == 'ethernet' and parts[2] == 'connected':
                dev = parts[0]
                conn_name = parts[3] if len(parts) > 3 and parts[3] else "Wired Connection"
                ip_addr = get_ip_address(dev)
                return {
                    'connected': True,
                    'name': conn_name,
                    'iface': dev,
                    'ip': ip_addr
                }
    return {
        'connected': False,
        'name': '',
        'iface': '',
        'ip': ''
    }

def is_bluetooth_powered():
    bcode, bout, _ = run_cmd(['bluetoothctl', 'show'])
    if bcode == 0 and bout:
        for line in bout.splitlines():
            if 'Powered:' in line:
                return line.split(':', 1)[1].strip().lower() == 'yes'
    return False


def get_airplane_mode():
    code, out, _ = run_cmd(['nmcli', 'radio', 'wifi'])
    wifi_off = (code == 0 and out.strip().lower() == 'disabled')
    if not wifi_off:
        return False
    wcode, wout, _ = run_cmd(['nmcli', 'radio', 'wwan'])
    if wcode == 0 and wout.strip().lower() == 'enabled':
        return False
    if is_bluetooth_powered():
        return False
    return True


def set_airplane_mode(enabled: bool):
    action = 'off' if enabled else 'on'
    code, out, err = run_cmd(['nmcli', 'radio', 'all', action])
    if enabled:
        run_cmd(['bluetoothctl', 'power', 'off'])
        run_cmd(['rfkill', 'block', 'bluetooth'])
    else:
        run_cmd(['rfkill', 'unblock', 'bluetooth'])
        run_cmd(['bluetoothctl', 'power', 'on'])
    return {
        'success': code == 0,
        'airplane': bool(enabled) if code == 0 else get_airplane_mode(),
        'message': out if code == 0 else (err or 'Failed to toggle airplane mode.')
    }


def get_active_connection_info():
    code, out, _ = run_cmd(['nmcli', '-t', '-f', 'NAME,TYPE,DEVICE', 'connection', 'show', '--active'])
    if code == 0:
        for line in out.splitlines():
            parts = re.split(r'(?<!\\):', line)
            if len(parts) >= 3:
                name = parts[0].replace(r'\:', ':').strip()
                ctype = parts[1].strip()
                dev = parts[2].strip()
                if ctype in ('802-11-wireless', '802-3-ethernet') and dev:
                    return {'name': name, 'type': ctype, 'device': dev}
    return {'name': '', 'type': '', 'device': ''}


def get_hotspot_status():
    code, out, _ = run_cmd(['nmcli', '-t', '-f', 'NAME,TYPE,DEVICE', 'connection', 'show', '--active'])
    if code == 0:
        for line in out.splitlines():
            parts = re.split(r'(?<!\\):', line)
            if len(parts) >= 3 and parts[1].strip() == '802-11-wireless':
                conn_name = parts[0].replace(r'\:', ':').strip()
                dev = parts[2].strip()
                mcode, mout, _ = run_cmd(['nmcli', '-g', '802-11-wireless.mode,802-11-wireless.ssid', 'connection', 'show', 'id', conn_name])
                if mcode == 0:
                    mlines = [l.strip() for l in mout.splitlines()]
                    mode = mlines[0] if len(mlines) > 0 else ''
                    ssid = mlines[1] if len(mlines) > 1 else conn_name
                    if mode.lower() == 'ap' or conn_name.lower() == 'hotspot':
                        return {'active': True, 'name': conn_name, 'ssid': ssid, 'iface': dev}
    return {'active': False, 'name': '', 'ssid': '', 'iface': get_wifi_interface()}


def start_hotspot(ssid: str, password: str):
    ssid = (ssid or '').strip()
    password = (password or '').strip()
    if not ssid:
        return {'success': False, 'message': 'Hotspot SSID is required.'}
    if len(password) < 8:
        return {'success': False, 'message': 'Password must be at least 8 characters.'}

    iface = get_wifi_interface()
    # Ensure Wi-Fi radio is enabled before starting hotspot
    run_cmd(['nmcli', 'radio', 'wifi', 'on'])
    code, out, err = run_cmd(['nmcli', 'dev', 'wifi', 'hotspot', 'ifname', iface, 'ssid', ssid, 'password', password])
    success = (code == 0)
    return {
        'success': success,
        'active': success,
        'ssid': ssid,
        'iface': iface,
        'message': out if success else (err or 'Failed to start hotspot.')
    }


def stop_hotspot():
    hs = get_hotspot_status()
    target = hs.get('name') or 'Hotspot'
    code, out, err = run_cmd(['nmcli', 'connection', 'down', 'id', target])
    success = (code == 0) or (not hs.get('active'))
    return {
        'success': success,
        'active': False,
        'message': out if code == 0 else (err or 'Hotspot stopped.')
    }


def get_vpns():
    code, out, _ = run_cmd(['nmcli', '-t', '-f', 'NAME,UUID,TYPE,ACTIVE,DEVICE', 'connection', 'show'])
    vpns = []
    if code == 0:
        for line in out.splitlines():
            if not line.strip():
                continue
            parts = re.split(r'(?<!\\):', line)
            if len(parts) >= 4:
                name = parts[0].replace(r'\:', ':').strip()
                uuid = parts[1].strip()
                ctype = parts[2].strip().lower()
                active = parts[3].strip().lower() == 'yes'
                dev = parts[4].strip() if len(parts) > 4 else ''
                if ctype in ('vpn', 'wireguard'):
                    vpns.append({
                        'name': name,
                        'uuid': uuid,
                        'type': ctype,
                        'active': active,
                        'device': dev
                    })
    vpns.sort(key=lambda x: (not x['active'], x['name'].lower()))
    return {'vpns': vpns}


def toggle_vpn(name: str, enable: bool):
    name = (name or '').strip()
    if not name:
        return {'success': False, 'message': 'VPN name is required.'}
    action = 'up' if enable else 'down'
    code, out, err = run_cmd(['nmcli', 'connection', action, 'id', name])
    return {
        'success': code == 0,
        'name': name,
        'active': bool(enable) if code == 0 else (not enable),
        'message': out if code == 0 else (err or f'Failed to turn VPN {action}.')
    }


def get_dns(conn_name: str = ''):
    active_info = get_active_connection_info()
    target = (conn_name or '').strip() or active_info.get('name', '')
    dev = active_info.get('device', '')
    if not target:
        return {
            'connection': '',
            'device': '',
            'auto': True,
            'configured': [],
            'effective': []
        }

    configured = []
    ignore_auto = False
    code, out, _ = run_cmd(['nmcli', '-t', '-f', 'ipv4.dns,ipv4.ignore-auto-dns', 'connection', 'show', 'id', target])
    if code == 0:
        for line in out.splitlines():
            if line.startswith('ipv4.dns:'):
                val = line.split(':', 1)[1].strip()
                if val and val != '--':
                    configured = [s.strip() for s in re.split(r'[,\s]+', val) if s.strip()]
            elif line.startswith('ipv4.ignore-auto-dns:'):
                val = line.split(':', 1)[1].strip().lower()
                ignore_auto = (val == 'yes')

    effective = []
    if dev:
        dcode, dout, _ = run_cmd(['nmcli', '-t', '-f', 'IP4.DNS', 'dev', 'show', dev])
        if dcode == 0:
            for line in dout.splitlines():
                if line.startswith('IP4.DNS'):
                    parts = line.split(':', 1)
                    if len(parts) == 2 and parts[1].strip():
                        effective.append(parts[1].strip())

    return {
        'connection': target,
        'device': dev,
        'auto': (not ignore_auto and len(configured) == 0),
        'configured': configured,
        'effective': effective
    }


_DNS_IP_RE = re.compile(r'^[0-9a-fA-F.:]+$')


def set_dns(conn_name: str, servers_str: str):
    active_info = get_active_connection_info()
    target = (conn_name or '').strip() or active_info.get('name', '')
    dev = active_info.get('device', '')
    if not target:
        return {'success': False, 'message': 'No active network connection found.'}

    raw = (servers_str or '').strip()
    if not raw or raw.lower() == 'auto':
        code, out, err = run_cmd(['nmcli', 'connection', 'modify', 'id', target, 'ipv4.dns', '', 'ipv4.ignore-auto-dns', 'no'])
    else:
        tokens = [t.strip() for t in re.split(r'[,\s]+', raw) if t.strip()]
        if not tokens or any(not _DNS_IP_RE.match(t) for t in tokens):
            return {'success': False, 'message': 'Invalid DNS server address.'}
        dns_val = ' '.join(tokens)
        code, out, err = run_cmd(['nmcli', 'connection', 'modify', 'id', target, 'ipv4.dns', dns_val, 'ipv4.ignore-auto-dns', 'yes'])

    if code != 0:
        return {'success': False, 'message': err or 'Failed to update DNS settings.'}

    if dev:
        rcode, _, _ = run_cmd(['nmcli', 'dev', 'reapply', dev])
        if rcode != 0:
            run_cmd(['nmcli', 'connection', 'up', 'id', target])
    else:
        run_cmd(['nmcli', 'connection', 'up', 'id', target])

    info = get_dns(target)
    info['success'] = True
    info['message'] = 'DNS settings updated.'
    return info


def get_status():
    ethernet_info = get_ethernet_info()
    airplane = get_airplane_mode()
    hotspot_info = get_hotspot_status()
    active_conn = get_active_connection_info()

    code, out_radio, _ = run_cmd(['nmcli', 'radio', 'wifi'])
    wifi_enabled = (code == 0 and out_radio.lower() == 'enabled')

    iface = get_wifi_interface()
    ip_addr = get_ip_address(iface)

    if not wifi_enabled:
        return {
            'enabled': False,
            'airplane': airplane,
            'hotspot': hotspot_info,
            'activeConnection': active_conn.get('name', ''),
            'active': None,
            'networks': [],
            'iface': iface,
            'ip': '',
            'ethernet': ethernet_info
        }

    # Saved connections
    code, out_saved, _ = run_cmd(['nmcli', '-t', '-f', 'NAME,TYPE', 'connection', 'show'])
    saved_set = set()
    if code == 0:
        for line in out_saved.splitlines():
            if ':802-11-wireless' in line:
                parts = line.split(':')
                saved_set.add(parts[0])

    # Available networks
    code, out_nets, _ = run_cmd(['nmcli', '-t', '-f', 'IN-USE,SSID,SIGNAL,SECURITY,BSSID,FREQ,BARS', 'dev', 'wifi', 'list'])
    
    seen = {}
    active_net = None

    if code == 0:
        for line in out_nets.splitlines():
            if not line:
                continue
            parts = re.split(r'(?<!\\):', line)
            if len(parts) >= 6:
                in_use = parts[0].strip() == '*'
                ssid = parts[1].replace(r'\:', ':').strip()
                signal = int(parts[2]) if parts[2].isdigit() else 0
                security = parts[3].replace(r'\:', ':').strip()
                bssid = parts[4].replace(r'\:', ':').strip()
                freq = parts[5].replace(r'\:', ':').strip()
                bars = parts[6].replace(r'\:', ':').strip() if len(parts) > 6 else ""

                if not ssid:
                    continue  # skip unnamed APs without SSID

                is_saved = ssid in saved_set
                is_secure = bool(security and security != '--')

                band = "5 GHz" if ("5" in freq or (freq.replace(" MHz", "").isdigit() and int(freq.replace(" MHz", "")) > 4000)) else "2.4 GHz"

                entry = {
                    'ssid': ssid,
                    'signal': signal,
                    'security': security,
                    'secure': is_secure,
                    'bssid': bssid,
                    'freq': freq,
                    'band': band,
                    'bars': bars,
                    'active': in_use,
                    'saved': is_saved
                }

                if in_use:
                    active_net = entry
                    entry['ip'] = ip_addr

                if ssid not in seen:
                    seen[ssid] = entry
                else:
                    if in_use or (not seen[ssid]['active'] and signal > seen[ssid]['signal']):
                        seen[ssid] = entry

    net_list = list(seen.values())
    net_list.sort(key=lambda x: (not x['active'], not x['saved'], -x['signal'], x['ssid'].lower()))

    if active_net and ip_addr:
        active_net['ip'] = ip_addr

    return {
        'enabled': True,
        'airplane': airplane,
        'hotspot': hotspot_info,
        'activeConnection': active_conn.get('name', ''),
        'active': active_net,
        'networks': net_list,
        'iface': iface,
        'ip': ip_addr,
        'ethernet': ethernet_info
    }

def set_wifi_radio(state):
    action = 'on' if state else 'off'
    code, out, err = run_cmd(['nmcli', 'radio', 'wifi', action])
    return {
        'success': code == 0,
        'message': out if code == 0 else err,
        'enabled': state
    }

def connect_wifi(ssid, password=None, is_hidden=False):
    if not ssid:
        return {'success': False, 'message': 'SSID not specified.'}

    cmd = ['nmcli', 'dev', 'wifi', 'connect', ssid]
    if password:
        cmd.extend(['password', password])
    if is_hidden:
        cmd.extend(['hidden', 'yes'])

    code, out, err = run_cmd(cmd)
    success = (code == 0)
    msg = out if success else (err or "Failed to connect to Wi-Fi network.")
    return {
        'success': success,
        'message': msg,
        'ssid': ssid
    }

def disconnect_wifi():
    iface = get_wifi_interface()
    code, out, err = run_cmd(['nmcli', 'dev', 'disconnect', iface])
    success = (code == 0)
    return {
        'success': success,
        'message': out if success else (err or "Failed to disconnect."),
    }

def forget_wifi(ssid):
    if not ssid:
        return {'success': False, 'message': 'SSID not specified.'}
    code, out, err = run_cmd(['nmcli', 'connection', 'delete', 'id', ssid])
    success = (code == 0)
    return {
        'success': success,
        'message': out if success else (err or f"Failed to forget {ssid}."),
        'ssid': ssid
    }

def rescan_wifi():
    run_cmd(['nmcli', 'dev', 'wifi', 'rescan'])
    return get_status()

def main():
    if len(sys.argv) < 2 or sys.argv[1] == 'status':
        print(json.dumps(get_status()))
        return

    cmd = sys.argv[1].lower()
    
    if cmd == 'on':
        print(json.dumps(set_wifi_radio(True)))
    elif cmd == 'off':
        print(json.dumps(set_wifi_radio(False)))
    elif cmd == 'rescan' or cmd == 'scan':
        print(json.dumps(rescan_wifi()))
    elif cmd == 'disconnect':
        print(json.dumps(disconnect_wifi()))
    elif cmd == 'forget':
        if len(sys.argv) > 2:
            ssid = sys.argv[2]
            print(json.dumps(forget_wifi(ssid)))
        else:
            print(json.dumps({'success': False, 'message': 'Network name is required.'}))
    elif cmd == 'connect':
        if len(sys.argv) > 2:
            ssid = sys.argv[2]
            password = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] != "" else None
            is_hidden = len(sys.argv) > 4 and sys.argv[4].lower() in ['true', 'yes', '1', 'hidden']
            print(json.dumps(connect_wifi(ssid, password, is_hidden)))
        else:
            print(json.dumps({'success': False, 'message': 'Network name is required.'}))
    elif cmd == 'airplane':
        state = len(sys.argv) > 2 and sys.argv[2].lower() in ('on', 'true', '1', 'yes')
        print(json.dumps(set_airplane_mode(state)))
    elif cmd == 'hotspot_status':
        print(json.dumps(get_hotspot_status()))
    elif cmd == 'hotspot_start':
        ssid = sys.argv[2] if len(sys.argv) > 2 else ''
        password = sys.argv[3] if len(sys.argv) > 3 else ''
        print(json.dumps(start_hotspot(ssid, password)))
    elif cmd == 'hotspot_stop':
        print(json.dumps(stop_hotspot()))
    elif cmd == 'vpn_list':
        print(json.dumps(get_vpns()))
    elif cmd == 'vpn_toggle':
        name = sys.argv[2] if len(sys.argv) > 2 else ''
        enable = len(sys.argv) > 3 and sys.argv[3].lower() in ('up', 'on', 'true', '1')
        print(json.dumps(toggle_vpn(name, enable)))
    elif cmd == 'dns_get':
        conn = sys.argv[2] if len(sys.argv) > 2 else ''
        print(json.dumps(get_dns(conn)))
    elif cmd == 'dns_set':
        conn = sys.argv[2] if len(sys.argv) > 2 else ''
        servers = sys.argv[3] if len(sys.argv) > 3 else 'auto'
        print(json.dumps(set_dns(conn, servers)))
    else:
        print(json.dumps({'error': f'Unknown command: {cmd}'}))

if __name__ == '__main__':
    main()
