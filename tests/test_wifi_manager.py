#!/usr/bin/env python3
"""Unit tests for wifi_manager.py NetworkManager extensions (Airplane, Hotspot, VPN, DNS)."""

import sys
import unittest
from pathlib import Path
from unittest.mock import patch

REPO_ROOT = Path(__file__).resolve().parent.parent
SERVICES_DIR = REPO_ROOT / "Asura-shell" / "Shell" / "quickshell" / "Services"
sys.path.insert(0, str(SERVICES_DIR))

import wifi_manager


class WifiManagerExtensionsTestCase(unittest.TestCase):
    def test_get_airplane_mode(self) -> None:
        def fake_cmd(cmd):
            if cmd == ["nmcli", "radio", "wifi"]:
                return 0, "disabled", ""
            if cmd == ["nmcli", "radio", "wwan"]:
                return 0, "disabled", ""
            if cmd == ["bluetoothctl", "show"]:
                return 0, "Controller AA:BB:CC\n\tPowered: no", ""
            return 0, "", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_cmd):
            self.assertTrue(wifi_manager.get_airplane_mode())

        def fake_cmd_bt_on(cmd):
            if cmd == ["nmcli", "radio", "wifi"]:
                return 0, "disabled", ""
            if cmd == ["nmcli", "radio", "wwan"]:
                return 0, "disabled", ""
            if cmd == ["bluetoothctl", "show"]:
                return 0, "Controller AA:BB:CC\n\tPowered: yes", ""
            return 0, "", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_cmd_bt_on):
            self.assertFalse(wifi_manager.get_airplane_mode())

        def fake_cmd_wifi_on(cmd):
            if cmd == ["nmcli", "radio", "wifi"]:
                return 0, "enabled", ""
            return 0, "", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_cmd_wifi_on):
            self.assertFalse(wifi_manager.get_airplane_mode())

    def test_set_airplane_mode(self) -> None:
        calls = []

        def fake_cmd(cmd):
            calls.append(cmd)
            return 0, "", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_cmd):
            res_on = wifi_manager.set_airplane_mode(True)
            res_off = wifi_manager.set_airplane_mode(False)

        self.assertTrue(res_on["success"])
        self.assertTrue(res_on["airplane"])
        self.assertTrue(res_off["success"])
        self.assertFalse(res_off["airplane"])
        self.assertIn(["nmcli", "radio", "all", "off"], calls)
        self.assertIn(["bluetoothctl", "power", "off"], calls)
        self.assertIn(["rfkill", "block", "bluetooth"], calls)
        self.assertIn(["nmcli", "radio", "all", "on"], calls)
        self.assertIn(["rfkill", "unblock", "bluetooth"], calls)
        self.assertIn(["bluetoothctl", "power", "on"], calls)

    def test_hotspot_validation_and_lifecycle(self) -> None:
        res_empty = wifi_manager.start_hotspot("", "12345678")
        self.assertFalse(res_empty["success"])
        self.assertIn("SSID", res_empty["message"])

        res_short = wifi_manager.start_hotspot("AsuraAP", "short")
        self.assertFalse(res_short["success"])
        self.assertIn("8 characters", res_short["message"])

        calls = []

        def fake_start(cmd):
            calls.append(cmd)
            if cmd == ["nmcli", "-t", "-f", "DEVICE,TYPE", "dev"]:
                return 0, "wlan0:wifi\neth0:ethernet", ""
            return 0, "Hotspot activated", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_start):
            res = wifi_manager.start_hotspot("AsuraAP", "supersecret123")

        self.assertTrue(res["success"])
        self.assertTrue(res["active"])
        self.assertEqual(res["ssid"], "AsuraAP")
        self.assertEqual(res["iface"], "wlan0")
        self.assertIn(
            ["nmcli", "dev", "wifi", "hotspot", "ifname", "wlan0", "ssid", "AsuraAP", "password", "supersecret123"],
            calls,
        )

        def fake_stop(cmd):
            if cmd == ["nmcli", "-t", "-f", "NAME,TYPE,DEVICE", "connection", "show", "--active"]:
                return 0, "Hotspot:802-11-wireless:wlan0", ""
            if cmd[:3] == ["nmcli", "-g", "802-11-wireless.mode,802-11-wireless.ssid"]:
                return 0, "ap\nAsuraAP", ""
            if cmd == ["nmcli", "connection", "down", "id", "Hotspot"]:
                return 0, "Connection successfully deactivated", ""
            return 0, "", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_stop):
            hs = wifi_manager.get_hotspot_status()
            self.assertTrue(hs["active"])
            self.assertEqual(hs["ssid"], "AsuraAP")

            stopped = wifi_manager.stop_hotspot()
            self.assertTrue(stopped["success"])
            self.assertFalse(stopped["active"])

    def test_vpn_list_and_toggle(self) -> None:
        def fake_cmd(cmd):
            if cmd == ["nmcli", "-t", "-f", "NAME,UUID,TYPE,ACTIVE,DEVICE", "connection", "show"]:
                return 0, (
                    "HomeWiFi:uuid-1:802-11-wireless:yes:wlan0\n"
                    "WorkVPN:uuid-2:vpn:no:\n"
                    "WireGuard\\:Prod:uuid-3:wireguard:yes:wg0\n"
                    "AlphaVPN:uuid-4:vpn:no:\n"
                ), ""
            if cmd == ["nmcli", "connection", "up", "id", "WorkVPN"]:
                return 0, "Connection successfully activated", ""
            return 1, "", "Unknown"

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_cmd):
            data = wifi_manager.get_vpns()
            vpns = data["vpns"]
            self.assertEqual(len(vpns), 3)
            # Active VPNs sort first, then alphabetical
            self.assertEqual(vpns[0]["name"], "WireGuard:Prod")
            self.assertTrue(vpns[0]["active"])
            self.assertEqual(vpns[1]["name"], "AlphaVPN")
            self.assertEqual(vpns[2]["name"], "WorkVPN")

            toggled = wifi_manager.toggle_vpn("WorkVPN", True)
            self.assertTrue(toggled["success"])
            self.assertTrue(toggled["active"])

            empty = wifi_manager.toggle_vpn("", True)
            self.assertFalse(empty["success"])

    def test_dns_get_and_set(self) -> None:
        calls = []

        def fake_cmd(cmd):
            calls.append(cmd)
            if cmd == ["nmcli", "-t", "-f", "NAME,TYPE,DEVICE", "connection", "show", "--active"]:
                return 0, "HomeWiFi:802-11-wireless:wlan0", ""
            if cmd == ["nmcli", "-t", "-f", "ipv4.dns,ipv4.ignore-auto-dns", "connection", "show", "id", "HomeWiFi"]:
                return 0, "ipv4.dns:1.1.1.1,1.0.0.1\nipv4.ignore-auto-dns:yes", ""
            if cmd == ["nmcli", "-t", "-f", "IP4.DNS", "dev", "show", "wlan0"]:
                return 0, "IP4.DNS[1]:1.1.1.1\nIP4.DNS[2]:1.0.0.1", ""
            return 0, "", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_cmd):
            info = wifi_manager.get_dns()
            self.assertEqual(info["connection"], "HomeWiFi")
            self.assertFalse(info["auto"])
            self.assertEqual(info["configured"], ["1.1.1.1", "1.0.0.1"])
            self.assertEqual(info["effective"], ["1.1.1.1", "1.0.0.1"])

            bad = wifi_manager.set_dns("HomeWiFi", "not-an-ip;rm -rf /")
            self.assertFalse(bad["success"])

            ok_custom = wifi_manager.set_dns("HomeWiFi", "9.9.9.9, 149.112.112.112")
            self.assertTrue(ok_custom["success"])
            self.assertIn(
                ["nmcli", "connection", "modify", "id", "HomeWiFi", "ipv4.dns", "9.9.9.9 149.112.112.112", "ipv4.ignore-auto-dns", "yes"],
                calls,
            )

            ok_auto = wifi_manager.set_dns("HomeWiFi", "auto")
            self.assertTrue(ok_auto["success"])
            self.assertIn(
                ["nmcli", "connection", "modify", "id", "HomeWiFi", "ipv4.dns", "", "ipv4.ignore-auto-dns", "no"],
                calls,
            )

    def test_get_status_includes_new_fields(self) -> None:
        def fake_cmd(cmd):
            if cmd == ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "dev"]:
                return 0, "wlan0:wifi:disconnected:", ""
            if cmd == ["nmcli", "radio", "wifi"]:
                return 0, "disabled", ""
            if cmd == ["nmcli", "radio", "wwan"]:
                return 0, "disabled", ""
            if cmd == ["nmcli", "-t", "-f", "NAME,TYPE,DEVICE", "connection", "show", "--active"]:
                return 0, "", ""
            if cmd == ["nmcli", "-t", "-f", "DEVICE,TYPE", "dev"]:
                return 0, "wlan0:wifi", ""
            return 0, "", ""

        with patch.object(wifi_manager, "run_cmd", side_effect=fake_cmd):
            st = wifi_manager.get_status()
            self.assertFalse(st["enabled"])
            self.assertTrue(st["airplane"])
            self.assertIn("hotspot", st)
            self.assertFalse(st["hotspot"]["active"])
            self.assertEqual(st["activeConnection"], "")


if __name__ == "__main__":
    unittest.main()

