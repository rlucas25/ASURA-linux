# Changelog

All notable changes to **ASURA Linux** are documented in this file.

## [1.0.5] - 2026-12-15

### Added
- **Material Design 3 Redesign:** Unified tonal surface hierarchy (zero 1px structural borders), dynamic corner curvature (with **Modern 20px** as default), and refined typography across Settings, Bar, VerticalBar, Control Panel, App Launchers (Default, Center, Zen), Wallpaper Selector, and Clipboard popover/panel.
- **Reorganized Settings Architecture:** 5 grouped visual navigation blocks with drill-down subpages for **Network** (Wi-Fi, Airplane Mode, Hotspot, VPN, DNS), **Connected Devices** (Bluetooth), **Appearance** (2-column Hero Card, Colors, App Auto Theming, Bar, App Launcher, Windows, Advanced), **Themes** (My Themes), **Display** (Brightness, Night Light, Monitors), **Power** (Battery estimate, Power Mode, Automatic Power Saver), **Mouse & Keyboard**, **Apps**, **Notifications**, **Shortcuts**, **Presets**, and **About**.
- **Themes vs. Presets Separation & Built-in Defaults:** Strict isolation between Appearance-only **Themes** (`Themes > My themes`, with contextual multi-selection and batch delete/export/import) and full-system **Presets** (all 7 modules with selective restore confirmation), plus pre-installed protected **Asura Default** theme and preset for instant factory restoration.
- **Native Screen Mirroring:** Hyprland/Hyprlua display mirroring support in `Display > Monitors` with single-screen Turn Off safety guard and M3 dropdowns for Resolution and Refresh Rate.
- **Scheduled Night Light Automation:** Automatic schedule for Night Light Mode in `Display` (defaulting to 19:00–06:00 and adapting to 12h/24h clock settings).
- **Control Panel Calendar & Tasks Upgrades:** 3-day compact / 7-day expanded calendar timeline with smart auto-scroll, current-time indicator, month picker across all modes, and a unified M3 Task Composer with inline schedule controls.
- **Global Glassmorphism & Blur:** Consistent translucency and Hyprland blur across Settings, VerticalBar popouts, OSDs, and PowerMenu.

### Changed
- **Bar Applets Terminology:** Renamed Bar items from *widgets* to *applets* across the UI, `BarAppletService`, and `Modules/Bar/Applets` (reserving *widgets* for future desktop widgets) while maintaining full backwards compatibility with existing configs, Themes, and Presets.
- **Apps & Input Settings:** Modularized `Apps` into Default Applications (13 categorized defaults with verified `.desktop` icon resolution) and Hidden Applications; refactored `Mouse & Keyboard` into compact M3 tabs and segmented cards; simplified technical jargon across setting descriptions.
- **Clean Reset Controls:** Icon-only reset buttons now appear on sliders and selectors only when values differ from defaults.

### Fixed
- Persisted `launcherHiddenApps` and favorite arrays reliably across restarts by normalizing Qt `QVariantList` via `Config.toArray`.
- Fixed Airplane Mode to also disable Bluetooth and centered the Bluetooth scanning state indicator in `BluetoothMenu`.
- Fixed `BarTab` / `ZoneAppletsColumn` drag-and-drop and action button bindings after the applets refactor.

## [1.0.4] - 2026-12-11

### Added
- Parameterized updater branch support via `--branch`, `ASURA_BRANCH`, persistent `~/.local/share/asura/.asura_branch`, automatic git branch detection in `install.py`, `update.sh` branch resolution, and a read-only branch badge in Settings → About when tracking a non-`main` branch.
- Unified alarm and timer ringing state (`TimerService.isAnyRinging` / `dismissRinging()`) with Control-Panel-style **Dismiss** controls on both horizontal (`Player.qml`) and vertical (`VerticalPlayer.qml`) bars, automatic switch to the ringing mode, and automatic restoration to the previous view/mode after dismissing.
- Collapsible *What's New* card in Settings → About displaying the full release notes without truncation.

### Fixed
- Eliminated duplicate task IDs and inconsistent `column`/`done` states in `task_manager.py` and `TaskService.qml` with automatic self-healing on load/save/sync, preventing uncompleted tasks from appearing in **Done** and blocking Kanban drag-and-drop.
- Eliminated vertical jitter on the bottom bar when opening or closing menus by stabilizing `backgroundSurface` height and disabling unnecessary FBO smoothing in `Bar.qml`.
- Fixed tray context menu (`TrayButton.qml` / `TrayContextMenu.qml`) and submenu positioning so menus open at the actual click coordinates with viewport clamping across all bar edges.
- Eliminated width/height transition jitter in `Player` and `VerticalBar` by migrating bar zone layouts from `GridLayout` to synchronous `Row`/`Column` positioners and removing competing `Behavior` animations in `ProgressBar.qml` and `VerticalBar.qml`.
- Removed the `Digital Rain`, `Jellybeans`, and `Tango` palettes from `palettes.json` and updated corresponding entries in `wallpaper_map.json`.

## [1.0.3] - 2026-12-11

### Fixed
- Window Switcher (`Alt + Tab`) keybinds now target the active Quickshell instance directly (`qs -p ~/.local/share/asura/Shell/quickshell ipc call switcher next/prev`) instead of `qs ipc -n`, eliminating IPC lookup failures and command latency.
- Replaced invalid Hyprlua expressions inside `Hyprland.dispatch()` calls in `WindowSwitcher.qml` with native `focuswindow address:` and `closewindow address:` dispatchers.
- Prevented the Window Switcher overlay from getting stuck on screen by releasing the input mask immediately on close, enforcing a 180ms hide timer, locking the active monitor during fade-out, and fixing the `altWatcherProc` restart race condition.
- Updated `alt_watcher.py` to emit `UNAVAILABLE` when `/dev/input/event*` cannot be opened instead of falsely triggering `RELEASED`.

## [1.0.2] - 2026-12-01

### Added
- Self-contained GUI and CLI updater (`asura update`) via GitHub tarball without requiring a local `.git` repository.
- Automatic pre-update backup and one-click rollback (`asura rollback` and *Restore* button in Settings → About).
- Versioned user configuration migrations (`migrations.py`) and post-update dependency check notifications.
- Release notes preview (*What's New*) in Settings → About, plus `update.sh` bootstrap recovery script.
- Separate curvature setting for bar widget capsules (`barWidgetCapsuleFollowsBarRadius` / `barWidgetCapsuleRadius`) and optional `workspacesFollowBarRadius` (enabled by default).
- Repeating brightness keybinds and `--last-region` default for Flameshot screenshot shortcuts.

### Fixed
- Event-driven sysfs backlight watcher (`brightness_watcher.py`) eliminating the 3-second delay on Brightness OSD.
- Proportional corner curvature scaling across bar capsules, hover backgrounds, cards, menus, AppLauncher, and ZenLauncher (with **Pill** as default).
- Vertical bar `Clock` formatting/separator and stacked layout below icons for `HardwareStat` (`Cpu`, `Ram`, `Gpu`, `Disk`).

## [1.0.1] - 2026-11-30

### Fixed
- Replaced hardcoded `powerprofilesctl` CLI calls with reactive `Quickshell.Services.UPower.PowerProfiles` D-Bus integration for native Fedora (`tuned` + `tuned-ppd`) and Arch support.
- Updated Polkit rules in `install.py` for `org.freedesktop.UPower.PowerProfiles.switch-profile` and added `Power Profiles` check to `asura doctor`.

## [1.0.0] - 2026-11-09

### Added
- Initial stable release of ASURA Shell, installer, dynamic Material You theming, and modular Hyprland environment.
