# Changelog

All notable changes to **ASURA Linux** are documented in this file.

## [1.1.1] - 2026-12-23

### Added
- **Desktop Clock Widget (11 Styles):** Redesigned `ClockDesktopWidget.qml` with modular `ClockWidgetConfig.js`, supporting `Simple`, `Expressive` (M3 organic shapes), `Paper`, `Analog`, `Blossom`, `Dot Matrix`, `Outline`, `Orbital`, `Pixel`, `ASCII`, and `Cyber` across `horizontal`/`vertical` orientations, `showDate`, and `12h/24h` formats.
- **Media Player Desktop Widget (7 Styles):** Added `MediaDesktopWidget.qml` and `MediaWidgetConfig.js` with `Minimal`, `Vinyl` (circular seek ring + animated tonearm), `Expressive` (M3 wavy progress track, vertical pill thumb, stop dot, edge-fade marquee, tabular numerals), `Paper` (adaptive Dark/Light Neobrutalist), `Pixel` (5×7 bitmap text + true 1:1 square progress), `ASCII` (distinct horizontal 2-column & vertical cassette TUIs), and `Cyber` HUD, plus adaptive `M:SS` / `H:MM:SS` duration formatting.
- **Audio Spectrum Desktop Widget (9 Styles):** Added Ryoku-inspired `SpectrumDesktopWidget.qml` and `SpectrumWidgetConfig.js` (`Bars`, `Split`, `Segments`, `Wave`, `Dots`, `Radial`, `Pixel`, `ASCII`, `Cyber`) with 1-click full-edge flush docking (`Free | Bottom | Top | Left | Right`), configurable bar count, opacity, mirror mode, peak caps (default `false`), and idle auto-hide (default `true`).
- **System Monitor Desktop Widget (6 Styles):** Added zero-flicker `SystemMonitorDesktopWidget.qml` and `SystemMonitorWidgetConfig.js` (`Rings`, `Expressive`, `Pills`, `Sparkline`, `Dot Matrix`, `Minimal`) with stable `metricIds` Repeater models, unified M3 Expressive Soft Squircle / Pill-Arch gauges, exact silhouette-clipped liquid fill, luminance-aware contrast (`on-token`) readouts, uniform label chips, and hover/click spring micro-interactions.
- **Battery & Power Desktop Widget (6 Styles):** Added `BatteryDesktopWidget.qml` and `BatteryWidgetConfig.js` (`Liquid`, `Expressive`, `Orbital`, `Minimal`, `Pills`, `ASCII`) with clickable Power Profile cycling, connected Bluetooth device battery tracking, dual-layer inverted-contrast readout in `Liquid`, and Hero 12-lobe Blossom sculpture with overlapping 4-lobe Clover crest in `Expressive`.
- **Tasks / To-Do Desktop Widget (5 Styles):** Added interactive `TasksDesktopWidget.qml` and `TasksWidgetConfig.js` (`Checklist`, `Expressive`, `Paper`, `Focus`, `ASCII`) integrated with `TaskService` (`task.text` schema & click-to-toggle).
- **DIY Mode Live Style Gallery & Universal Controls:** Added a live bottom **Style Gallery** tray (`DiyChromeSurface.qml`) with auto-fit `0.5x` mini-previews, editable rotation angle input (with Wayland focus handling), universal per-widget `Bg` backdrop toggle (`DesktopWidgetItem.qml`), small-scale virtual layout floor (`layoutScale >= 0.75`), and a rich multi-accent palette system (`DesktopWidgetService.resolveWidgetPalette`) exposing `primary`, `secondary`, `tertiary`, `base09`, `success`, `warning`, and `error` across `Accent`, `Light`, and `Dark` tones.

### Changed
- **Unified Style Naming:** Renamed display labels across all desktop widgets from `"Material"` → `"Expressive"` and `"Pixel Art"` → `"Pixel"` (preserving internal style IDs for backwards compatibility), and renamed Battery `"Devices"` → `"Pills"` to match System Monitor's tonal tile style.
- **Refined Multi-Accent Widget Palettes:** Upgraded `System Monitor`, `Battery & Power`, `Tasks`, and `Media Player` styles to draw from the full active theme palette (`secondary`, `tertiary`, thermal/battery semantic colors) instead of relying solely on `primary`.

### Fixed
- Fixed Bluetooth battery reporting showing `0.9%` or `0%` erroneously across `BluetoothService.qml`, `BluetoothMenu.qml`, `BluetoothSubpage.qml`, and Battery widgets via centralized `getDeviceBatteryPercent(d)` with `UPower.devices` fallback.
- Fixed System Monitor flickering on telemetry updates, empty Tasks widget readouts, Media Player layout breakage at small scales, editable angle input in Wayland, and `ReferenceError: index is not defined` in `BatteryDesktopWidget.qml` (`BtMiniStrip`).
- Guarded `ClockDesktopWidget.qml` and `MediaDesktopWidget.qml` `running` bindings against undefined evaluation during initialization.
- Fixed Wayland `text-input-v3` disableSurface spam in `AppLauncher.qml`.

## [1.1.0] - 2026-12-22

### Added
- **Native C++ Qt6 SceneGraph Liquid Engine (`Asura.Liquid`):** Added a compiled C++ Qt6 SceneGraph plugin (`Asura-shell/plugin/`) implementing `AsuraLiquidSurface` with render-thread spring tensor physics, tight padded union quads, `$ORIGIN` RPATH packaging, and automatic `ShaderEffect` fallback for high-FPS liquid animations.
- **Liquid Bar Mode Morphing & Relocation Overlay:** Added inter-segment liquid neck morphing when switching Bar modes (`liquid_blob.frag`) and a GPU-only relocation overlay (`BarLiquidRelocateTransition.qml` + `bar_liquid_relocate_v2.frag.qsb`) with corner-crawl (Horizontal ↔ Vertical), center-fling (opposite edges), and full DIY Mode transform support.
- **Edge-Attached Liquid Dock & Relocation:** Converted `AppDock.qml` to an edge-attached GPU SDF liquid surface with concave organic fillets, seamless welding to the Bar when sharing an edge, and a continuous 1D ribbon GPU relocation transition (`DockLiquidRelocateTransition.qml` + `dock_liquid_relocate_v4.frag.qsb`).
- **Adaptive Multi-Monitor Liquid Launcher:** Redesigned the App Launcher (`bottom` default, configurable across all 4 edges + `center`) with per-monitor integration (`AppLauncherState.qml`, `LauncherMath.js`) that directly morphs the Dock, transforms the Bar center capsule into an inline search bar, or emerges cleanly from bare screen edges (`EdgeLauncherWindow.qml`) with optional hover-to-open on standalone edges when `barHoverMenusEnabled` is active.
- **Pluggable Launcher Cover Architecture:** Replaced the legacy monolithic `ZenLauncher.qml` with a decoupled cover registry (`LauncherVariants.js` + `Variants/ZenCover.qml`) featuring a unified `470px` width, living day/night wave & clock card (respecting 12h/24h system settings), personalized user greeting, quick action chips (Settings, Wallpaper, Theme toggle, All Apps), and recent apps strip, controlled via a simplified **Launcher Cover** toggle in `Appearance > App Launcher`.
- **Unified Wallpaper & Theme Selector Routing:** Routed `WallpaperSelector` and `PresetSelector` directly into the active Launcher host (Dock, Bar, Standalone Edge, or Center) with in-place liquid morphing.
- **Config Migrations v2–v4 & Preset Schema Sync:** Added versioned config migrations (`migrations.py` v2–v4) for liquid motion, bottom launcher defaults, and decoupled `launcherMode`; updated `preset_manager.py` (builtin revision 5) with `clockFormat`, `clock24h`, `weekStartsOnMonday`, `desktopWidgetsSnap`, and automatic normalization of legacy launcher themes/presets.

### Changed
- **Refined Launcher Motion & Curvature:** Added dedicated critically-damped launcher resize and subtle open curves (`Motion.qml`), smooth height animations across Dock and Edge hosts, and concentric M3 container corner radii across all launcher heights.
- **Settings Liquid Emergence Polish:** Refined `SettingsLiquidTransition.qml` to adapt to all Bar modes (including Capsules), matched exact surface color without washout reflection, synchronized option reveal timing, and removed spurious Hyprland blur outside the liquid silhouette.

### Fixed
- Fixed Dock and Bar `autoHide` / `smart dodge` hide conditions so opening and closing the Launcher never flashes a hidden Dock or reveals an auto-hidden Bar.
- Fixed `EdgeLauncherWindow.qml` Hyprland `layersIn` `popin` jump on standalone edges by keeping the surface mapped with an empty input mask when closed and fixing `barThickness: 0` handling in `LiquidMath.js`.
- Fixed vertical Bar Control Panel background clipping, hover open/close oscillation on edge hover, and 1px seam between bar segments after relocation.
- Fixed `AppLauncher` commands (`Wallpaper` / `Themes`) immediately closing the newly opened selector and fixed `PathView` sizing during Dock/Edge morphs.

## [1.0.7] - 2026-12-22

### Added
- **Unified Liquid Bar Menu Engine:** Replaced static bar popout cutouts across `Bar.qml` and `VerticalBar.qml` with a single-pass Qt6 GPU SDF shader (`Shaders/liquid_blob.frag.qsb`), `LiquidSurface.qml`, `LiquidPopoutHost.qml`, `Motion.qml`, and `LiquidSpring.qml` supporting both **Organic** ($L_{2.45}$) and **Circular** ($L_2$) smooth-min melting, continuous silhouette outlining, exact icon-centered blooming, wall-hug clamping, and smooth sliding/morphing between open menus.
- **Liquid Motion Settings & Presets:** Added `barLiquidPhysicsEnabled`, `barLiquidIntensity`, `barOrganicOutlineEnabled`, `motionSpeed`, and `reduceMotion` controls in `Appearance > Bar` and persisted them across `Config` and `preset_manager.py`, backed by unit tests in `tests/test_liquid_math.py`.
- **Liquid Battery Charging Shader:** Added a continuous GPU liquid shader (`Shaders/liquid_battery.frag.qsb`) in `BatteryMenu.qml` with dual-layer meniscus waves, capillary wall curvature, specular rim lighting, and silk internal caustics active only while open and charging.
- **Semi-Liquid Settings Emergence Transition:** Added a 4-edge click-through overlay (`SettingsLiquidTransition.qml` + `Shaders/liquid_emerge.frag.qsb`) with synchronized asynchronous handoff (`SettingsService.qml`, `shell.qml`, `SettingsWindow.qml`) and updated Hyprland window/layer rules so `Shell Settings` emerges out of the active bar edge with a meniscus collar, asymmetric liquid filaments, viscoelastic edge ripples, and reverse submersion on close.

### Changed
- **Wi-Fi & Bluetooth Menus (Bar & Settings):** Compacted connected cards in `WifiMenu.qml` and `BluetoothMenu.qml` to a single row with right-aligned icon action buttons (`link_off` and destructive `delete`), styled tooltips, safe SSID/device eliding, and inline `Cancel` / `Confirm` forget confirmation; aligned `WifiSubpage.qml` and `BluetoothSubpage.qml` in Settings with right-aligned icon+label `Disconnect` / destructive `Forget` buttons and inline confirmation.
- **Battery Menu Layout:** Moved charging status and estimated remaining time to a discrete footer line beneath the liquid battery bar.

### Fixed
- Fixed `BatteryMenu.qml` hiding the battery bar while charging by gating visibility on `UPower.displayDevice.isPresent`.
- Fixed `WifiMenu.qml` showing a slashed Wi-Fi icon on available disconnected networks instead of live signal strength icons, and fixed empty tooltip bubbles on compact action buttons.
- Fixed unnatural Island and Capsules bar corner jitter when opening menus by stabilizing `activeSmoothK`.

## [1.0.6] - 2026-12-20

### Added
- **M3 Application Dock:** Added a GNOME-style Application Dock (`Modules/Dock/AppDock.qml`) enabled by default with **Smart Dodge** (including special workspaces), macOS-style icon magnification, all-4-edge positioning, live horizontal capsule reordering in `Appearance > Dock`, right-click Pin/Unpin context menu, and a live **ScreencopyView** multi-window preview picker when clicking apps with 2+ open windows.
- **Desktop Widgets & Unified DIY Mode:** Added an extensible Desktop Widgets architecture (`Modules/DesktopWidgets/`) starting with the **Clock** widget (Minimal, Stacked, Clock + Date, 12h/24h, 20%–500% scale, free rotation, and magnetic alignment guides), desktop right-click context menu, and a unified **DIY Desktop Mode** that shrinks the live workspace alongside the real Bar and Dock for drag-and-drop editing of widgets, bar applets, and pinned dock apps.
- **Native GTK / Icon / Cursor / Font Settings:** Migrated `nwg-look` functionality directly into `Appearance > Advanced` with native M3 subpages and live previews for **App Style**, **Icon Theme**, **Mouse Cursor**, and **System Font**, removing the `nwg-look` installer dependency.
- **Dynamic Icon Theme Resolution:** App Launchers, Dock, and `Asura Settings` now resolve icons dynamically from the active Icon Theme with live updates and Qt icon theme sync.
- **Sound & Notifications + Redesigned Audio Control:** Refactored the Bar `Audio Control` popover to Material Design 3 with dynamic height, inline output/input device selectors, and tonal mute states; expanded `Notifications` into **Sound & Notifications** with full audio device controls and persistent per-app custom volume profiles.

### Changed
- **M3 Menus & Appearance Polish:** Aligned `WifiMenu`, `BluetoothMenu`, and `ClipboardMenu` to Material Design 3 with global translucency/blur; added a concave top-left avatar cutout on the `Appearance` hero card; rendered structured M3 *What's New* release notes in `About`.
- **Performance & Image Quality:** Lazy-loaded heavy overlays and launchers (`LockScreen`, `WindowSwitcher`, `ShortcutsOSD`, `ClipboardPanel`, `CenterLauncher`, `ZenLauncher`) via `Loader` to cut idle RAM usage, and enabled trilinear mipmap filtering + HiDPI `sourceSize` across wallpapers and DIY mode.
- **Bar Applet Hover Consistency:** Unified the rounded hover capsule background across `Volume`, `Battery`, `Keyboard`, `WindowMode`, and `Brightness` applets.

### Fixed
- Fixed `Themes` and `Presets` to reliably preserve and restore all Dock configuration keys (`dockEnabled`, `dockPosition`, `dockIconSize`, `dockPinnedApps`, etc.) with default fallbacks.
- Fixed per-app volume sliders exceeding 100% and jumping back visually due to stale `AudioService` snapshots and `QVariantMap` bindings.
- Fixed `LockScreen` startup flash and `ZenLauncher` open/close animations with lazy loading, and fixed `AppDock` Smart Dodge / DIY positioning and Hyprland layer rules.
- Fixed `Settings` window to reopen on the current workspace when already open elsewhere.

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
