import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "Settings/Components"
import "Settings/Tabs"
import qs.Animations
import qs.Asura
import qs.Services

FloatingWindow {
    id: root

    readonly property var settingsWindowRoot: root
    property color primary: Colors.cfg.primary
    property color secondary: Colors.cfg.secondary
    property color background: Colors.m3Surface
    property color surface: Colors.m3SurfaceContainer
    property color surfaceContainer: Colors.m3SurfaceContainerHigh
    property color borderCol: Colors.cfg.base03
    property color textMuted: Colors.cfg.base04
    property color text: Colors.cfg.base05
    property color textBright: Colors.cfg.base06
    property color on_primary: Colors.cfg.on_primary
    property alias color1: root.primary
    property alias color2: root.secondary
    property alias foreground: root.on_primary
    property alias textColor: root.text
    property alias reloadShellProc: reloadShellProc
    property alias playSoundProc: playSoundProc
    property alias loadTemplatesProc: loadTemplatesProc
    property alias applyTemplatesProc: applyTemplatesProc
    property alias wpListProc: wpListProc
    property alias importWpProc: importWpProc
    property alias selectFolderProc: selectFolderProc
    property alias selectRecordingsFolderProc: selectRecordingsFolderProc
    property alias focusTimer: focusTimer
    readonly property bool isClosing: closeSequence.running || _waitingCloseTakeover
    property bool _waitingCloseTakeover: false
    property bool isOpen: false
    property real introBase: 0
    property real introSidebar: 0
    property real introTabs: 0
    property real introContent: 0
    readonly property real introDirX: Config.barPosition === "left" ? 1.0 : (Config.barPosition === "right" ? -1.0 : 0.0)
    readonly property real introDirY: Config.barPosition === "top" ? 1.0 : (Config.barPosition === "bottom" ? -1.0 : 0.0)
    readonly property var tabOrder: ["network", "connected_devices", "appearance", "themes", "display", "power", "keyboard", "apps", "notifications", "shortcuts", "presets", "plugins", "about"]
    property string currentTab: "network"
    property var subpageStack: []
    readonly property string currentSubpage: subpageStack.length > 0 ? subpageStack[subpageStack.length - 1].id : ""
    readonly property string activePageId: currentSubpage !== "" ? currentSubpage : currentTab
    readonly property var currentTabMeta: {
        for (var i = 0; i < allSettingsTabs.length; i++) {
            if (allSettingsTabs[i].id === currentTab)
                return allSettingsTabs[i];
        }
        return allSettingsTabs[0];
    }
    property string toastMessage: ""
    property string toastIcon: "check_circle"
    property bool showToastNotification: false
    readonly property var activeAppsTab: (appsTabLoader && appsTabLoader.item) ? appsTabLoader.item : null
    readonly property var activeMonitorsTab: (monitorsTabLoader && monitorsTabLoader.item) ? monitorsTabLoader.item : null
    property string settingsSearchQuery: ""
    readonly property var allSettingsTabs: [{
        "id": "network",
        "block": 1,
        "name": qsTr("Network"),
        "desc": qsTr("Wi-Fi, VPN, DNS"),
        "icon": "wifi",
        "keywords": "network internet wifi wi-fi wireless airplane mode aviao hotspot tethering vpn wireguard dns ip rede internet sem fio roteador"
    }, {
        "id": "connected_devices",
        "block": 1,
        "name": qsTr("Connected devices"),
        "desc": qsTr("Bluetooth & share"),
        "icon": "devices",
        "keywords": "connected devices bluetooth pairing fone headphone mouse teclado share sync asura share asura sync dispositivos conectados pareamento compartilhar sincronizar"
    }, {
        "id": "appearance",
        "block": 2,
        "name": qsTr("Appearance"),
        "desc": qsTr("Wallpaper & style"),
        "icon": "palette",
        "keywords": "appearance wallpaper background dark light mode colors theme palette base16 matugen app auto theming templates bar applets melt dock pinned autohide dodge launcher windows gaps borders shadows opacity blur glassmorphism curvature radius gtk font cursor aparencia papel de parede escuro claro cores barra dock janelas desfoque transparencia"
    }, {
        "id": "themes",
        "block": 2,
        "name": qsTr("Themes"),
        "desc": qsTr("Themes & store"),
        "icon": "auto_awesome",
        "keywords": "themes my themes theme store presets rices loja temas meus temas aparencias"
    }, {
        "id": "display",
        "block": 3,
        "name": qsTr("Display"),
        "desc": qsTr("Brightness, monitors"),
        "icon": "desktop_windows",
        "keywords": "display screen brightness backlight night light wlsunset warm monitors resolution refresh rate scale vrr mirror tela brilho luz noturna monitor monitores resolucao escala espelho"
    }, {
        "id": "power",
        "block": 3,
        "name": qsTr("Power"),
        "desc": qsTr("Battery & modes"),
        "icon": "battery_charging_full",
        "keywords": "power battery percentage energy charging discharging performance balanced power saver automatic eco mode energia bateria porcentagem carregamento desempenho economia automatico"
    }, {
        "id": "keyboard",
        "block": 3,
        "name": qsTr("Mouse & Keyboard"),
        "desc": qsTr("Input & layouts"),
        "icon": "keyboard",
        "keywords": "keyboard mouse touchpad layouts cursor speed acceleration typing mouse teclado sensibilidade pointer touch aceleracao rolagem layout abnt2 idiomas repeticao atraso taxa toque trackpad"
    }, {
        "id": "apps",
        "block": 4,
        "name": qsTr("Apps"),
        "desc": qsTr("Defaults & hidden"),
        "icon": "apps",
        "keywords": "apps default applications browser terminal file manager hidden launcher aplicativos padrao navegador terminal gerenciador arquivos ocultos programas padroes esconder"
    }, {
        "id": "notifications",
        "block": 4,
        "name": qsTr("Sound & Notifications"),
        "desc": qsTr("Audio, mixer & alerts"),
        "icon": "volume_up",
        "keywords": "notifications toasts sound alerts timeout do not disturb dnd som audio volume mixer output input microphone sink source headset speaker fone microfone notificacoes notificacao alertas campainha silencioso aviso toques efeitos sonoros chime bell"
    }, {
        "id": "shortcuts",
        "block": 4,
        "name": qsTr("Shortcuts"),
        "desc": qsTr("Custom keybinds"),
        "icon": "keyboard_command_key",
        "keywords": "shortcuts keybinds keys hotkeys hyprland super chords atalhos binds teclas teclado atalho comando binds combinacoes teclas de atalho super mod rebind custom"
    }, {
        "id": "presets",
        "block": 5,
        "name": qsTr("Presets"),
        "desc": qsTr("Full profiles"),
        "icon": "inventory_2",
        "keywords": "presets profiles backups snapshots restore save load export import predefinicoes perfis backups restaurar configuracoes completas"
    }, {
        "id": "plugins",
        "block": 5,
        "name": qsTr("Plugins"),
        "desc": qsTr("Add-ons & modules"),
        "icon": "extension",
        "keywords": "plugins extensions addons modules extensoes modulos complementos"
    }, {
        "id": "about",
        "block": 5,
        "name": qsTr("About"),
        "desc": qsTr("System & updates"),
        "icon": "info",
        "keywords": "about system specs hardware cpu gpu memory disk kernel distro uptime quickshell asura version update clock 24h recordings folder paths sobre sistema informacoes memoria processador placa video versao atualizacao relogio pastas"
    }]
    readonly property var searchSynonyms: ({
        "som": ["sound", "audio", "chime", "bell", "alert", "volume"],
        "audio": ["sound", "audio", "cava", "music", "volume"],
        "volume": ["sound", "audio", "volume"],
        "espessura": ["thickness", "width", "size"],
        "tamanho": ["size", "scale", "thickness"],
        "arredondamento": ["radius", "rounding", "curvature", "geometry"],
        "raio": ["radius", "rounding"],
        "desfoque": ["blur"],
        "transparencia": ["opacity", "transparent"],
        "opacidade": ["opacity"],
        "papel": ["wallpaper"],
        "fundo": ["background", "wallpaper"],
        "barra": ["bar"],
        "esconder": ["autohide", "hide"],
        "ocultar": ["autohide", "hide", "hidden"],
        "janela": ["window", "windows"],
        "janelas": ["window", "windows"],
        "borda": ["border", "borders"],
        "bordas": ["border", "borders"],
        "sombra": ["shadow", "shadows"],
        "sombras": ["shadow", "shadows"],
        "espacamento": ["gaps", "spacing", "padding"],
        "gaps": ["gaps", "spacing"],
        "atalho": ["shortcut", "keybind", "hotkey"],
        "atalhos": ["shortcuts", "keybinds", "hotkeys"],
        "teclado": ["keyboard"],
        "tecla": ["key", "keyboard"],
        "cursor": ["cursor", "pointer"],
        "ponteiro": ["pointer", "cursor"],
        "rolagem": ["scroll", "scrolling"],
        "tela": ["display", "monitor", "screen"],
        "telas": ["displays", "monitors", "screens"],
        "resolucao": ["resolution"],
        "cor": ["color", "palette", "theme"],
        "cores": ["colors", "palette", "theme"],
        "tema": ["theme"],
        "claro": ["light"],
        "escuro": ["dark"],
        "aplicativo": ["app", "apps", "application"],
        "aplicativos": ["apps", "applications"],
        "navegador": ["browser"],
        "pasta": ["path", "directory", "folder"],
        "pastas": ["paths", "directories", "folders"],
        "reiniciar": ["restart", "reload", "sync"]
    })
    readonly property var visibleSettingsTabs: {
        var q = root.normalizeSearchText(root.settingsSearchQuery.trim());
        return root.allSettingsTabs.filter(function(tab) {
            if (q !== "") {
                var tabName = root.normalizeSearchText(tab.name || "");
                var tabDesc = root.normalizeSearchText(tab.desc || "");
                var tabKw = root.normalizeSearchText(tab.keywords || "");
                var terms = root.getSearchTerms(q);
                for (var t = 0; t < terms.length; t++) {
                    var term = terms[t];
                    if (tabName.indexOf(term) !== -1 || tabDesc.indexOf(term) !== -1 || tabKw.indexOf(term) !== -1)
                        return true;
                }
                return false;
            }
            return true;
        });
    }
    readonly property var visibleSettingsBlocks: {
        var tabs = root.visibleSettingsTabs;
        var map = {};
        var order = [];
        for (var i = 0; i < tabs.length; i++) {
            var b = tabs[i].block || 1;
            if (!map[b]) {
                map[b] = [];
                order.push(b);
            }
            map[b].push(tabs[i]);
        }
        var blocks = [];
        for (var j = 0; j < order.length; j++) {
            blocks.push({ "blockId": order[j], "items": map[order[j]] });
        }
        return blocks;
    }
    readonly property string configDirPath: Quickshell.env("HOME") + "/.config/asura"
    readonly property string configFilePath: configDirPath
    property bool wallpaperListExpanded: false
    property int wallpaperGalleryHeight: 320
    property var availableWallpapers: []
    property string selectedCategory: "all"
    property string paletteSearchQuery: ""
    property bool showAddAppletModal: false
    property string selectedAddZone: "left"
    property bool showAppletConfigModal: false
    property var activeConfigApplet: null
    property string activeConfigZone: ""
    property bool showWallpaperPickerModal: false
    property real firstMatchedCardY: -1
    property bool tabHasNoMatches: false
    property int paletteDisplayLimit: 36
    property string launcherAppSearchQuery: ""
    property string launcherAppFilter: "all"
    property string templateSearchQuery: ""
    property string templateCategoryFilter: "all"
    property var loadedTemplatesData: []
    readonly property string templatesJsonPath: (typeof Quickshell.shellPath === "function") ? Quickshell.shellPath("templates/templates.json") : (Quickshell.env("HOME") + "/.config/quickshell/templates/templates.json")
    readonly property var defaultTemplatesCatalog: [{
        "name": "Asura",
        "title": "Quickshell (Asura)",
        "desc": qsTr("Dynamic colors for shell bar, windows, and applets"),
        "category": "desktop",
        "icon": "desktop_windows",
        "input": "quickshell/qs.json",
        "output": "~/.config/asura/colors.json"
    }, {
        "name": "hyprland",
        "title": "Hyprland",
        "desc": qsTr("Color scheme and active/inactive borders for compositor"),
        "category": "desktop",
        "icon": "grid_view",
        "input": "hyprland/hyprland-colors.lua",
        "output": "~/.config/hypr/scheme/current.lua",
        "post_hook": "hyprctl reload"
    }, {
        "name": "kitty",
        "title": "Kitty Terminal",
        "desc": qsTr("Color theme for Kitty terminal emulator"),
        "category": "terminal",
        "icon": "terminal",
        "input": "kitty/kitty-colors.conf",
        "output": "~/.config/kitty/themes/Asura.conf",
        "post_hook": "kitty +kitten themes --reload-in=all Asura"
    }, {
        "name": "btop",
        "title": "Btop",
        "desc": qsTr("Resource and process system monitor"),
        "category": "terminal",
        "icon": "monitoring",
        "input": "btop/btop.theme",
        "output": "~/.config/btop/themes/Asura.theme",
        "post_hook": "pkill -USR2 btop || true"
    }, {
        "name": "micro",
        "title": "Micro Editor",
        "desc": qsTr("Color scheme for Micro terminal text editor"),
        "category": "editor",
        "icon": "edit_note",
        "input": "micro/micro.micro",
        "output": "~/.config/micro/colorschemes/Asura.micro"
    }, {
        "name": "starship",
        "title": "Starship Prompt",
        "desc": qsTr("Color scheme for Starship prompt"),
        "category": "terminal",
        "icon": "rocket_launch",
        "input": "starship/starship-colors.toml",
        "output": "~/.config/starship.toml"
    }, {
        "name": "fish",
        "title": "Fish Shell",
        "desc": qsTr("Syntax and autocomplete colors for Fish shell"),
        "category": "terminal",
        "icon": "terminal",
        "input": "fish/fish-colors.fish",
        "output": "~/.config/fish/conf.d/material-colors.fish"
    }, {
        "name": "fastfetch",
        "title": "Fastfetch",
        "desc": qsTr("Visual configuration for system overview"),
        "category": "terminal",
        "icon": "info",
        "input": "fastfetch/fastfetch.jsonc",
        "output": "~/.config/fastfetch/config.jsonc"
    }, {
        "name": "flameshot",
        "title": "Flameshot",
        "desc": qsTr("Interface colors for screenshot capture tool"),
        "category": "apps",
        "icon": "photo_camera",
        "input": "flameshot/flameshot.ini",
        "output": "~/.config/flameshot/flameshot.ini"
    }, {
        "name": "gtk3",
        "title": "GTK 3 (CSS)",
        "desc": qsTr("Global CSS styling for GTK 3 applications"),
        "category": "desktop",
        "icon": "palette",
        "input": "gtk/gtk-colors.css",
        "output": "~/.config/gtk-3.0/gtk.css",
        "post_hook": "gsettings set org.gnome.desktop.interface gtk-theme \"\"; gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-{{mode}}"
    }, {
        "name": "gtk4",
        "title": "GTK 4 / Libadwaita",
        "desc": qsTr("Global CSS styling for GTK 4 / Libadwaita applications"),
        "category": "desktop",
        "icon": "palette",
        "input": "gtk/gtk-colors.css",
        "output": "~/.config/gtk-4.0/gtk.css",
        "post_hook": "{{script_dir}}/gtk-themes-reload.sh"
    }, {
        "name": "vivaldi",
        "title": "Vivaldi Browser",
        "desc": qsTr("UI colors and CSS mods for Vivaldi browser"),
        "category": "apps",
        "icon": "language",
        "input": "vivaldi/vivaldi.css",
        "output": "~/.config/asura/vivaldi/vivaldi.css"
    }, {
        "name": "vivaldi-compat",
        "title": "Vivaldi (Compat)",
        "desc": qsTr("Compatibility theme copy for Material extensions"),
        "category": "apps",
        "icon": "language",
        "input": "vivaldi/vivaldi.css",
        "output": "~/.config/matugen/vivaldi/vivaldi.css"
    }, {
        "name": "vscode-raw",
        "title": "VS Code (Tokens)",
        "desc": qsTr("Raw color definitions for Visual Studio Code"),
        "category": "editor",
        "icon": "code",
        "input": "vscode/vscode-colors",
        "output": "~/.local/state/quickshell/user/generated/vscode-colors"
    }, {
        "name": "vscode-json",
        "title": "VS Code (JSON)",
        "desc": qsTr("JSON theme scheme generated for Visual Studio Code"),
        "category": "editor",
        "icon": "code",
        "input": "vscode/vscode-colors.json",
        "output": "~/.local/state/quickshell/user/generated/vscode-colors.json"
    }, {
        "name": "vscode-raw-compat",
        "title": "VS Code Raw (Cache)",
        "desc": qsTr("Compatibility tokens for Material extensions"),
        "category": "editor",
        "icon": "code",
        "input": "vscode/vscode-colors",
        "output": "~/.cache/matugen/vscode-colors"
    }, {
        "name": "vscode-json-compat",
        "title": "VS Code JSON (Cache)",
        "desc": qsTr("Compatibility JSON scheme for Material extensions"),
        "category": "editor",
        "icon": "code",
        "input": "vscode/vscode-colors.json",
        "output": "~/.cache/matugen/vscode-colors.json"
    }, {
        "name": "cava",
        "title": "Cava Audio",
        "desc": qsTr("Gradient colors for Cava audio visualizer"),
        "category": "apps",
        "icon": "graphic_eq",
        "input": "cava/cava-colors.ini",
        "output": "~/.config/cava/config",
        "post_hook": "pkill -USR2 cava || true"
    }, {
        "name": "nvim",
        "title": "Neovim",
        "desc": qsTr("Vimscript/Lua colorscheme for Neovim editor"),
        "category": "editor",
        "icon": "code_blocks",
        "input": "nvim/nvim-colors.vim",
        "output": "~/.config/nvim/colors/asura.vim"
    }]
    readonly property var allTemplatesList: {
        if (root.loadedTemplatesData && root.loadedTemplatesData.length > 0)
            return root.loadedTemplatesData;

        return root.defaultTemplatesCatalog;
    }
    readonly property var filteredTemplates: {
        var q = root.templateSearchQuery.trim().toLowerCase();
        var cat = root.templateCategoryFilter;
        return root.allTemplatesList.filter(function(tpl) {
            var disabled = root.isTemplateDisabled(tpl.name);
            var active = root.isTemplateActive(tpl.name);
            if (cat === "active" && !active)
                return false;

            if (cat === "disabled" && !disabled)
                return false;

            if (cat !== "all" && cat !== "active" && cat !== "disabled") {
                if ((tpl.category || "other") !== cat)
                    return false;

            }
            if (q === "")
                return true;

            if (tpl.name && tpl.name.toLowerCase().indexOf(q) !== -1)
                return true;

            if (tpl.title && tpl.title.toLowerCase().indexOf(q) !== -1)
                return true;

            if (tpl.desc && tpl.desc.toLowerCase().indexOf(q) !== -1)
                return true;

            if (tpl.output && tpl.output.toLowerCase().indexOf(q) !== -1)
                return true;

            if (tpl.input && tpl.input.toLowerCase().indexOf(q) !== -1)
                return true;

            return false;
        });
    }
    readonly property int totalTemplatesCount: root.allTemplatesList.length
    readonly property int activeTemplatesCount: {
        var count = 0;
        for (var i = 0; i < root.allTemplatesList.length; i++) {
            if (root.isTemplateActive(root.allTemplatesList[i].name))
                count++;

        }
        return count;
    }
    readonly property int disabledTemplatesCount: totalTemplatesCount - activeTemplatesCount
    property var windowRootItem: windowContentWrapper
    property var appletDragData: null
    property string appletDragHoverZone: ""
    property int appletDragHoverIndex: -1
    property real appletDragX: 0
    property real appletDragY: 0
    readonly property bool isDraggingApplet: appletDragData !== null
    property var registeredZones: ({
    })
    readonly property var displayedPalettes: {
        var base = (Colors.categories && Colors.categories[root.selectedCategory]) ? Colors.categories[root.selectedCategory] : Colors.availablePalettes;
        if (!base || !Array.isArray(base))
            return [];

        var query = root.paletteSearchQuery.trim().toLowerCase();
        var active = [];
        var pinned = [];
        var unpinned = [];
        var curTheme = (Config.cfg && Config.cfg.theme) ? Config.cfg.theme : "";
        var pinnedList = Colors.pinnedPalettes || [];
        for (var i = 0; i < base.length; i++) {
            var item = base[i];
            if (!item)
                continue;

            if (query !== "") {
                var nameMatch = item.name && item.name.toLowerCase().indexOf(query) !== -1;
                var idMatch = item.id && item.id.toLowerCase().indexOf(query) !== -1;
                if (!nameMatch && !idMatch)
                    continue;

            }
            if (item.id === curTheme)
                active.push(item);
            else if (Colors.isPinned(item.id))
                pinned.push(item);
            else
                unpinned.push(item);
        }
        return active.concat(pinned).concat(unpinned);
    }
    readonly property var visiblePalettes: displayedPalettes.slice(0, paletteDisplayLimit)
    property int launcherHiddenRevision: 0
    property int launcherAppsRevision: 0
    readonly property var launcherAllApps: {
        var _rev = root.launcherAppsRevision;
        var raw = (DesktopEntries.applications && DesktopEntries.applications.values) ? DesktopEntries.applications.values : [];
        var arr = Array.from(raw);
        return arr.sort(function(a, b) {
            return (a.name || "").localeCompare(b.name || "");
        });
    }
    readonly property var launcherHiddenAppsList: {
        var _rev = root.launcherHiddenRevision;
        var _appsRev = root.launcherAppsRevision;
        var hiddenIds = Config.cfg ? Config.toArray(Config.cfg.launcherHiddenApps) : [];
        var result = [];
        var seen = {
        };
        for (var i = 0; i < hiddenIds.length; i++) {
            var rawId = hiddenIds[i];
            var norm = root.normalizeAppId(rawId);
            if (!norm || seen[norm])
                continue;

            seen[norm] = true;
            var info = root.getAppInfo(rawId);
            result.push({
                "id": norm,
                "rawId": rawId,
                "name": (info && info.name) ? info.name : norm,
                "icon": (info && info.icon) ? info.icon : "",
                "genericName": (info && info.genericName) ? info.genericName : ""
            });
        }
        result.sort(function(a, b) {
            return (a.name || "").localeCompare(b.name || "");
        });
        return result;
    }
    readonly property var launcherFilteredApps: {
        var _rev = root.launcherHiddenRevision;
        var _appsRev = root.launcherAppsRevision;
        var q = root.launcherAppSearchQuery.trim().toLowerCase();
        if (root.launcherAppFilter === "hidden")
            return root.launcherHiddenAppsList.filter(function(app) {
            if (q === "")
                return true;

            if ((app.name || "").toLowerCase().indexOf(q) !== -1)
                return true;

            if (app.genericName && app.genericName.toLowerCase().indexOf(q) !== -1)
                return true;

            if (app.id && app.id.toLowerCase().indexOf(q) !== -1)
                return true;

            return false;
        });

        return root.launcherAllApps.filter(function(app) {
            var isHidden = root.isAppHidden(app.id);
            if (root.launcherAppFilter === "visible" && isHidden)
                return false;

            if (q === "")
                return true;

            if ((app.name || "").toLowerCase().indexOf(q) !== -1)
                return true;

            if (app.genericName && app.genericName.toLowerCase().indexOf(q) !== -1)
                return true;

            if (app.id && app.id.toLowerCase().indexOf(q) !== -1)
                return true;

            return false;
        });
    }
    readonly property string wallpaperListScriptPath: {
        var p = (typeof Quickshell.shellPath === "function") ? Quickshell.shellPath("Services/wallpaper_list.py").toString() : (Quickshell.env("HOME") + "/.local/share/asura/Shell/quickshell/Services/wallpaper_list.py");
        return p.replace(/^file:\/\//, "").replace(/^file:/, "");
    }
    readonly property string switchwallScriptPath: {
        var p = (typeof Quickshell.shellPath === "function") ? Quickshell.shellPath("scripts/colors/switchwall.sh").toString() : (Quickshell.env("HOME") + "/.local/share/asura/Shell/quickshell/scripts/colors/switchwall.sh");
        return p.replace(/^file:\/\//, "").replace(/^file:/, "");
    }

    function showToast(msg, icon) {
        root.toastMessage = msg;
        root.toastIcon = icon || "check_circle";
        root.showToastNotification = true;
        toastTimer.restart();
    }

    function normalizeSearchText(str) {
        if (!str)
            return "";

        return String(str).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    }

    function getSearchTerms(query) {
        var qNorm = root.normalizeSearchText(query.trim());
        if (qNorm === "")
            return [];

        var terms = [qNorm];
        if (root.searchSynonyms[qNorm]) {
            var syns = root.searchSynonyms[qNorm];
            for (var s = 0; s < syns.length; s++) {
                terms.push(syns[s]);
            }
        }
        return terms;
    }

    function openAppletConfigModal(appletData, zoneName) {
        root.activeConfigApplet = appletData;
        root.activeConfigZone = zoneName;
        root.showAppletConfigModal = true;
    }

    function closeAppletConfigModal() {
        root.showAppletConfigModal = false;
        root.activeConfigApplet = null;
        root.activeConfigZone = "";
    }

    function openWallpaperPicker() {
        root.refreshWallpapers();
        root.showWallpaperPickerModal = true;
    }

    function closeWallpaperPicker() {
        root.showWallpaperPickerModal = false;
    }

    function openKeyRecorder(item) {
        keyRecorderModal.targetItem = item;
        keyRecorderModal.active = true;
    }

    function flashActiveTabHeaders() {
        root.applySearchFilter();
    }

    function itemMatchesSearch(item, terms, depth) {
        if (!item)
            return false;

        var d = depth || 0;
        if (d > 8)
            return false;

        var textProps = ["title", "description", "desc", "hint", "text", "label", "name", "caption", "subtitle", "keywords", "customValueText"];
        for (var p = 0; p < textProps.length; p++) {
            var propName = textProps[p];
            if (item[propName] !== undefined && typeof item[propName] === "string" && item[propName].trim() !== "") {
                var normText = root.normalizeSearchText(item[propName]);
                for (var t = 0; t < terms.length; t++) {
                    if (normText.indexOf(terms[t]) !== -1)
                        return true;

                }
            }
        }
        if (item.model !== undefined && item.model) {
            if (Array.isArray(item.model)) {
                for (var m = 0; m < item.model.length; m++) {
                    var entry = item.model[m];
                    if (typeof entry === "string") {
                        var normEntry = root.normalizeSearchText(entry);
                        for (var t1 = 0; t1 < terms.length; t1++) {
                            if (normEntry.indexOf(terms[t1]) !== -1)
                                return true;

                        }
                    } else if (entry && typeof entry === "object") {
                        var modelProps = ["label", "name", "title", "desc", "hint", "id"];
                        for (var mp = 0; mp < modelProps.length; mp++) {
                            var k = modelProps[mp];
                            if (entry[k] !== undefined && typeof entry[k] === "string") {
                                var normVal = root.normalizeSearchText(entry[k]);
                                for (var t2 = 0; t2 < terms.length; t2++) {
                                    if (normVal.indexOf(terms[t2]) !== -1)
                                        return true;

                                }
                            }
                        }
                    }
                }
            }
        }
        if (item.children && item.children.length > 0) {
            for (var c = 0; c < item.children.length; c++) {
                if (root.itemMatchesSearch(item.children[c], terms, d + 1))
                    return true;

            }
        }
        return false;
    }

    function restoreTabItems(tabItem) {
        if (!tabItem)
            return ;

        root.tabHasNoMatches = false;
        if (tabItem.searchQuery !== undefined)
            tabItem.searchQuery = "";

    }

    function applySearchFilter() {
        var activeLoader = root.getActiveTabLoader();
        if (!activeLoader)
            return ;

        if (activeLoader.status === Loader.Loading) {
            flashTabTimer.restart();
            return ;
        }
        if (!activeLoader.item)
            return ;

        var tabItem = activeLoader.item;
        var rawQ = root.settingsSearchQuery.trim();
        if (rawQ === "") {
            root.restoreTabItems(tabItem);
            return ;
        }
        var terms = root.getSearchTerms(rawQ);
        if (terms.length === 0) {
            root.restoreTabItems(tabItem);
            return ;
        }
        if (tabItem.searchQuery !== undefined)
            tabItem.searchQuery = rawQ;

        var totalMatches = 0;
        root.firstMatchedCardY = -1;
        var children = tabItem.children || [];
        for (var i = 0; i < children.length; i++) {
            var child = children[i];
            if (!child || child.width === undefined)
                continue;

            var matches = root.itemMatchesSearch(child, terms);
            if (matches) {
                totalMatches++;
                if (typeof child.flash === "function")
                    child.flash();

                if (typeof child.collapsible !== "undefined" && child.collapsible && child.collapsed)
                    child.collapsed = false;

                if (root.firstMatchedCardY < 0 && typeof contentCol !== "undefined" && contentCol) {
                    try {
                        var mapCoord = child.mapToItem(contentCol, 0, 0);
                        if (mapCoord)
                            root.firstMatchedCardY = mapCoord.y;

                    } catch (e) {
                    }
                }
            }
        }
        root.tabHasNoMatches = (totalMatches === 0);
        if (root.firstMatchedCardY >= 0 && typeof contentFlickable !== "undefined" && contentFlickable) {
            var targetY = Math.max(0, Math.min(contentFlickable.contentHeight - contentFlickable.height, root.firstMatchedCardY - 20));
            contentFlickable.contentY = targetY;
        }
    }

    function getActiveTabLoader() {
        switch (root.activePageId) {
        case "network":
            return networkTabLoader;
        case "wifi":
            return wifiSubpageLoader;
        case "hotspot":
            return hotspotSubpageLoader;
        case "vpn":
            return vpnSubpageLoader;
        case "dns":
            return dnsSubpageLoader;
        case "connected_devices":
            return connectedDevicesTabLoader;
        case "bluetooth":
            return bluetoothSubpageLoader;
        case "asura_share":
            return asuraShareSubpageLoader;
        case "asura_sync":
            return asuraSyncSubpageLoader;
        case "appearance":
            return appearanceTabLoader;
        case "colors":
            return themeTabLoader;
        case "apptheming":
            return appthemingTabLoader;
        case "bar":
            return barTabLoader;
        case "dock":
            return dockTabLoader;
        case "launcher":
            return launcherTabLoader;
        case "windows":
            return windowsTabLoader;
        case "appearance_advanced":
            return appearanceAdvancedSubpageLoader;
        case "advanced_app_style":
            return appStyleSubpageLoader;
        case "advanced_icon_theme":
            return iconThemeSubpageLoader;
        case "advanced_mouse_cursor":
            return mouseCursorSubpageLoader;
        case "advanced_system_font":
            return systemFontSubpageLoader;
        case "themes":
            return themesTabLoader;
        case "my_themes":
        case "presets":
            return presetsTabLoader;
        case "theme_store":
            return themeStoreSubpageLoader;
        case "display":
            return displayTabLoader;
        case "monitors":
            return monitorsTabLoader;
        case "power":
            return powerTabLoader;
        case "keyboard":
            return keyboardTabLoader;
        case "apps":
            return appsTabLoader;
        case "notifications":
            return notificationsTabLoader;
        case "shortcuts":
            return shortcutsTabLoader;
        case "plugins":
            return pluginsTabLoader;
        case "about":
            return aboutTabLoader;
        default:
            return null;
        }
    }

    function playContentTransition() {
        if (typeof contentFlickable !== "undefined" && contentFlickable) {
            contentFlickable.contentY = 0;
            contentFlickable.scrollTargetY = 0;
        }
        if (typeof tabSwitchAnim !== "undefined" && tabSwitchAnim)
            tabSwitchAnim.restart();
        if (typeof tabSlideAnim !== "undefined" && tabSlideAnim)
            tabSlideAnim.restart();
    }

    function selectTab(tabId) {
        root.subpageStack = [];
        if (root.currentTab !== tabId) {
            root.currentTab = tabId;
        } else {
            root.playContentTransition();
        }
    }

    function pushSubpage(subId, title, icon) {
        var stack = root.subpageStack.slice();
        if (stack.length > 0 && stack[stack.length - 1].id === subId)
            return;
        stack.push({ "id": subId, "title": title || subId, "icon": icon || "" });
        root.subpageStack = stack;
        root.playContentTransition();
    }

    function popSubpage() {
        if (root.subpageStack.length === 0)
            return;
        var stack = root.subpageStack.slice();
        stack.pop();
        root.subpageStack = stack;
        root.playContentTransition();
    }

    function popToRoot() {
        if (root.subpageStack.length === 0)
            return;
        root.subpageStack = [];
        root.playContentTransition();
    }

    function navigateToRoute(tabName) {
        if (!tabName || typeof tabName !== "string")
            return;
        var key = tabName.trim().toLowerCase();
        var subRoutes = {
            "general": { "tab": "appearance", "sub": null },
            "theme": { "tab": "appearance", "sub": { "id": "colors", "title": qsTr("Colors"), "icon": "color_lens" } },
            "colors": { "tab": "appearance", "sub": { "id": "colors", "title": qsTr("Colors"), "icon": "color_lens" } },
            "apptheming": { "tab": "appearance", "sub": { "id": "apptheming", "title": qsTr("App auto theming"), "icon": "format_paint" } },
            "bar": { "tab": "appearance", "sub": { "id": "bar", "title": qsTr("Bar"), "icon": "space_bar" } },
            "dock": { "tab": "appearance", "sub": { "id": "dock", "title": qsTr("Dock"), "icon": "dock_to_bottom" } },
            "launcher": { "tab": "appearance", "sub": { "id": "launcher", "title": qsTr("App Launcher"), "icon": "rocket_launch" } },
            "windows": { "tab": "appearance", "sub": { "id": "windows", "title": qsTr("Windows"), "icon": "space_dashboard" } },
            "gtk": { "tab": "appearance", "sub": { "id": "appearance_advanced", "title": qsTr("Advanced"), "icon": "tune" } },
            "appearance_advanced": { "tab": "appearance", "sub": { "id": "appearance_advanced", "title": qsTr("Advanced"), "icon": "tune" } },
            "monitors": { "tab": "display", "sub": { "id": "monitors", "title": qsTr("Monitors"), "icon": "monitor" } },
            "wifi": { "tab": "network", "sub": { "id": "wifi", "title": qsTr("Wi-Fi"), "icon": "wifi" } },
            "hotspot": { "tab": "network", "sub": { "id": "hotspot", "title": qsTr("Hotspot"), "icon": "wifi_tethering" } },
            "vpn": { "tab": "network", "sub": { "id": "vpn", "title": qsTr("VPN"), "icon": "vpn_lock" } },
            "dns": { "tab": "network", "sub": { "id": "dns", "title": qsTr("DNS"), "icon": "dns" } },
            "bluetooth": { "tab": "connected_devices", "sub": { "id": "bluetooth", "title": qsTr("Bluetooth"), "icon": "bluetooth" } },
            "my_themes": { "tab": "themes", "sub": { "id": "my_themes", "title": qsTr("My themes"), "icon": "style" } },
            "defaultapps": { "tab": "apps", "sub": null }
        };
        if (subRoutes[key]) {
            var route = subRoutes[key];
            root.currentTab = route.tab;
            root.subpageStack = route.sub ? [route.sub] : [];
            root.playContentTransition();
            return;
        }
        if (root.tabOrder.indexOf(key) !== -1) {
            root.selectTab(key);
        }
    }

    function registerZoneCol(name, col) {
        var r = Object.assign({
        }, registeredZones);
        r[name] = col;
        registeredZones = r;
    }

    function startAppletDrag(zone, index, id, name, icon, hasBackground, startX, startY) {
        appletDragData = {
            "zone": zone,
            "index": index,
            "id": id,
            "name": name,
            "icon": icon,
            "hasBackground": hasBackground
        };
        appletDragHoverZone = zone;
        appletDragHoverIndex = index;
        appletDragX = startX;
        appletDragY = startY;
    }

    function updateAppletDrag(posX, posY, targetZone, targetIndex) {
        if (!isDraggingApplet)
            return ;

        appletDragX = posX;
        appletDragY = posY;
        if (targetZone !== undefined && targetZone !== "")
            appletDragHoverZone = targetZone;

        if (targetIndex !== undefined && targetIndex >= 0)
            appletDragHoverIndex = targetIndex;

    }

    function finishAppletDrag() {
        if (isDraggingApplet && appletDragHoverZone !== "" && appletDragHoverIndex >= 0)
            BarAppletService.dropMove(appletDragData.zone, appletDragData.index, appletDragData.id, appletDragHoverZone, appletDragHoverIndex);

        appletDragData = null;
        appletDragHoverZone = "";
        appletDragHoverIndex = -1;
    }

    function cancelAppletDrag() {
        appletDragData = null;
        appletDragHoverZone = "";
        appletDragHoverIndex = -1;
    }

    function _waveIndex(idx) {
        var count = root.visibleSettingsBlocks ? root.visibleSettingsBlocks.length : 5;
        if (Config.barPosition === "bottom" && count > 1)
            return Math.max(0, (count - 1) - idx);
        return idx;
    }

    function getTabProgress(idx) {
        if (introTabs >= 1)
            return 1;

        if (introTabs <= 0)
            return 0;

        var wIdx = _waveIndex(idx);
        var start = wIdx * 0.045;
        var p = Math.min(1, Math.max(0, (introTabs - start) / 0.52));
        if (p <= 0)
            return 0;

        if (p >= 1)
            return 1;

        // Smooth fluid OutQuart deceleration (no mechanical overshoot bounce)
        var inv = 1 - p;
        return 1 - inv * inv * inv * inv;
    }

    function getTabOpacity(idx) {
        if (introTabs >= 1)
            return 1;

        if (introTabs <= 0)
            return 0;

        var wIdx = _waveIndex(idx);
        var start = wIdx * 0.045;
        var p = Math.min(1, Math.max(0, (introTabs - start) / 0.34));
        return p * (2 - p); // smooth OutQuad fade
    }

    function resetAndPlayIntro() {
        startupSequence.stop();
        introBase = 0;
        introSidebar = 0;
        introTabs = 0;
        introContent = 0;
        if (Motion.reduce) {
            introBase = 1;
            introSidebar = 1;
            introTabs = 1;
            introContent = 1;
            return;
        }
        if (SettingsService.liquidHandoffPending) {
            return;
        }
        startupSequence.restart();
    }

    function openWindow() {
        if (closeSequence.running)
            closeSequence.stop();
        closeTakeoverFallbackTimer.stop();
        root._waitingCloseTakeover = false;

        // If isOpen got out of sync (e.g. killed externally via compositor WIN+Q),
        // reset the state so visibility and intro animations fire cleanly.
        if (root.isOpen && !root.visible && !SettingsService.liquidHandoffPending)
            root.isOpen = false;

        root.isOpen = true;
        if (!SettingsService.liquidHandoffPending) {
            focusTimer.restart();
            resetAndPlayIntro();
        }
    }

    function _finalizeClose() {
        closeTakeoverFallbackTimer.stop();
        root._waitingCloseTakeover = false;
        root.isOpen = false;
        SettingsService.forceClose();
    }

    function closeWindow() {
        if (root.activeMonitorsTab && root.activeMonitorsTab.confirmationActive)
            root.activeMonitorsTab.revertToPreviousConfig();

        if (root.isOpen && !closeSequence.running && !root._waitingCloseTakeover) {
            if (Motion.reduce) {
                root._finalizeClose();
            } else {
                closeSequence.restart();
            }
        }
    }

    function openTab(tabName) {
        if (tabName && typeof tabName === "string" && tabName.length > 0)
            root.navigateToRoute(tabName);

        openWindow();
    }

    function scrollTo(y) {
        if (typeof contentFlickable !== "undefined" && contentFlickable) {
            contentFlickable.contentY = y;
            contentFlickable.scrollTargetY = y;
        }
    }

    function setSearchQuery(q) {
        root.settingsSearchQuery = q || "";
        if (typeof settingsSearchInput !== "undefined" && settingsSearchInput)
            settingsSearchInput.text = q || "";

    }

    function refreshWallpapers() {
        wpListProc.command = ["python3", root.wallpaperListScriptPath, Config.toLocalPath(Config.cfg.wallpaperFolder || "/Pictures/Wallpapers")];
        wpListProc.running = false;
        wpListProc.running = true;
    }

    function playTestSound() {
        var sound = Config.cfg.notificationSound || "message.oga";
        var soundPath = sound.startsWith("/") ? sound : ("/usr/share/sounds/freedesktop/stereo/" + sound);
        playSoundProc.command = ["paplay", soundPath];
        playSoundProc.running = false;
        playSoundProc.running = true;
    }

    function normalizeAppId(appId) {
        if (!appId)
            return "";

        return String(appId).trim().replace(/\.desktop$/i, "");
    }

    function isAppHidden(appId) {
        var _rev = root.launcherHiddenRevision;
        if (!appId)
            return false;

        var norm = root.normalizeAppId(appId);
        var list = Config.cfg ? Config.toArray(Config.cfg.launcherHiddenApps) : [];
        for (var i = 0; i < list.length; i++) {
            if (root.normalizeAppId(list[i]) === norm)
                return true;

        }
        return false;
    }

    function toggleAppHidden(appId) {
        if (!appId)
            return ;

        var norm = root.normalizeAppId(appId);
        var list = Config.cfg ? Config.toArray(Config.cfg.launcherHiddenApps) : [];
        var exists = false;
        var newList = [];
        for (var i = 0; i < list.length; i++) {
            if (root.normalizeAppId(list[i]) === norm)
                exists = true;
            else
                newList.push(list[i]);
        }
        if (!exists)
            newList.push(norm);

        Config.cfg.launcherHiddenApps = newList;
        Config.save();
        root.launcherHiddenRevision++;
    }

    function unhideAllApps() {
        if (Config.cfg) {
            Config.cfg.launcherHiddenApps = [];
            Config.save();
            root.launcherHiddenRevision++;
        }
    }

    function getAppInfo(appId) {
        if (!appId)
            return {
            "id": "",
            "name": "",
            "icon": "",
            "genericName": ""
        };

        var norm = root.normalizeAppId(appId);
        if (typeof DesktopEntries !== "undefined" && DesktopEntries.byId) {
            var e1 = DesktopEntries.byId(appId);
            if (e1 && e1.name)
                return e1;

            var e1Norm = DesktopEntries.byId(norm);
            if (e1Norm && e1Norm.name)
                return e1Norm;

            var e1Desk = DesktopEntries.byId(norm + ".desktop");
            if (e1Desk && e1Desk.name)
                return e1Desk;

        }
        var all = root.launcherAllApps;
        if (all && all.length) {
            for (var i = 0; i < all.length; i++) {
                if (all[i].id === appId || root.normalizeAppId(all[i].id) === norm)
                    return all[i];

            }
        }
        if (typeof DesktopEntries !== "undefined" && DesktopEntries.heuristicLookup) {
            var e2 = DesktopEntries.heuristicLookup(appId) || DesktopEntries.heuristicLookup(norm);
            if (e2 && e2.name)
                return e2;

        }
        var niceName = norm.replace(/[-_.]/g, " ");
        niceName = niceName.charAt(0).toUpperCase() + niceName.slice(1);
        return {
            "id": norm,
            "name": niceName,
            "icon": norm,
            "genericName": norm
        };
    }

    function isTemplateDisabled(tplName) {
        var list = Config.cfg ? Config.toArray(Config.cfg.disabledTemplates) : [];
        return list.indexOf(tplName) !== -1;
    }

    function isTemplateActive(tplName) {
        if (!Config.cfg || Config.cfg.appThemingEnabled === false)
            return false;

        return !isTemplateDisabled(tplName);
    }

    function toggleTemplate(tplName) {
        var list = Config.cfg ? Config.toArray(Config.cfg.disabledTemplates) : [];
        var idx = list.indexOf(tplName);
        if (idx !== -1)
            list.splice(idx, 1);
        else
            list.push(tplName);
        Config.cfg.disabledTemplates = list;
        Config.save();
    }

    function enableAllTemplates() {
        Config.cfg.disabledTemplates = [];
        Config.cfg.appThemingEnabled = true;
        Config.save();
    }

    function disableAllTemplates() {
        var all = [];
        for (var i = 0; i < root.allTemplatesList.length; i++) {
            all.push(root.allTemplatesList[i].name);
        }
        Config.cfg.disabledTemplates = all;
        Config.save();
    }

    function resetTemplatesDefault() {
        Config.cfg.disabledTemplates = [];
        Config.cfg.appThemingEnabled = true;
        Config.save();
    }

    function applyTemplatesNow() {
        applyTemplatesProc.running = false;
        applyTemplatesProc.running = true;
        if (Config.cfg && Config.cfg.theme)
            Colors.loadPalette(Config.cfg.theme);

    }

    function resetDefaults() {
        Config.cfg.theme = "primer-dark-dimmed";
        Config.cfg.colorsAutoGenerate = true;
        Config.cfg.isDarkMode = true;
        Config.cfg.appThemingEnabled = true;
        Config.cfg.disabledTemplates = [];
        Config.cfg.barMode = 0;
        Config.cfg.exclusiveMode = true;
        Config.cfg.autoHide = false;
        Config.cfg.opacity = 0.85;
        Config.cfg.widthS = 0.85;
        Config.cfg.wallpaperFolder = "/Pictures/Wallpapers";
        Config.cfg.soundEffects = true;
        Config.cfg.alertsPopups = true;
        Config.cfg.notificationSound = "message.oga";
        Config.cfg.workspacesCount = 3;
        Config.cfg.workspacesShowNumbers = true;
        Config.cfg.workspacesFollowBarRadius = true;
        Config.cfg.workspacesNumberStyle = "roman";
        Config.cfg.barEdgeSpacing = 10;
        Config.cfg.barCapsulePadding = 6;
        Config.cfg.barWidgetSpacing = 4;
        Config.cfg.barCapsuleWidgetSpacing = 2;
        Config.cfg.generalRadius = 20;
        Config.cfg.barFollowsGeneralRadius = true;
        Config.cfg.barCapsuleRadius = 24;
        Config.cfg.barWidgetCapsuleFollowsBarRadius = true;
        Config.cfg.barWidgetCapsuleRadius = 24;
        Config.cfg.recordingsFolder = "~/Videos/Recordings";
        Config.save();
        Colors.loadPalette("primer-dark-dimmed");
    }

    onSettingsSearchQueryChanged: {
        var q = root.settingsSearchQuery.trim();
        if (q !== "") {
            var isCurrentVisible = false;
            for (var i = 0; i < root.visibleSettingsTabs.length; i++) {
                if (root.visibleSettingsTabs[i].id === root.currentTab) {
                    isCurrentVisible = true;
                    break;
                }
            }
            if (!isCurrentVisible && root.visibleSettingsTabs.length > 0)
                root.selectTab(root.visibleSettingsTabs[0].id);

        }
        flashTabTimer.restart();
    }
    onPaletteSearchQueryChanged: paletteDisplayLimit = 36
    onSelectedCategoryChanged: paletteDisplayLimit = 36
    title: "Shell Settings"
    implicitWidth: 1200
    implicitHeight: 700
    color: "transparent"
    visible: root.isOpen && !SettingsService.liquidHandoffPending
    onClosed: {
        closeTakeoverFallbackTimer.stop();
        root._waitingCloseTakeover = false;
        root.isOpen = false;
        SettingsService.forceClose();
    }
    onVisibleChanged: {
        if (!visible && root.isOpen && !SettingsService.liquidHandoffPending && !root._waitingCloseTakeover && SettingsService.transitionMode !== "closing") {
            root.isOpen = false;
            SettingsService.forceClose();
        }
    }
    Component.onCompleted: {
        root.isOpen = true;
        SettingsService.activeWindow = root;
        if (SettingsService.currentTab)
            root.navigateToRoute(SettingsService.currentTab);

        if (SettingsService.pendingKeyRecorder) {
            SettingsService.pendingKeyRecorder = false;
            root.openKeyRecorder({
                "id": "new",
                "label": "Custom Hotkey",
                "chord": "SUPER + ALT + K",
                "action": "exec",
                "value": "kitty",
                "isCustom": true
            });
        }
        refreshWallpapers();
        loadTemplatesProc.running = true;
        if (!SettingsService.liquidHandoffPending) {
            focusTimer.restart();
        }
        SettingsService.markWindowReady();
    }
    Component.onDestruction: {
        closeTakeoverFallbackTimer.stop();
        if (SettingsService.activeWindow === root)
            SettingsService.activeWindow = null;

        SettingsService.forceClose();
        wpListProc.running = false;
        reloadShellProc.running = false;
        importWpProc.running = false;
        selectFolderProc.running = false;
        selectRecordingsFolderProc.running = false;
        loadTemplatesProc.running = false;
        applyTemplatesProc.running = false;
    }
    onIsOpenChanged: {
        if (isOpen) {
            if (!SettingsService.liquidHandoffPending) {
                focusTimer.restart();
            }
            resetAndPlayIntro();
        } else {
            startupSequence.stop();
            closeSequence.stop();
            closeTakeoverFallbackTimer.stop();
            root._waitingCloseTakeover = false;
            introBase = 0;
            introSidebar = 0;
            introTabs = 0;
            introContent = 0;
        }
    }
    onCurrentTabChanged: {
        root.playContentTransition();
        if (root.settingsSearchQuery.trim() !== "") {
            flashTabTimer.restart();
        } else {
            root.tabHasNoMatches = false;
            var activeL = root.getActiveTabLoader();
            if (activeL && activeL.item && activeL.item.searchQuery !== undefined)
                activeL.item.searchQuery = "";
        }
    }

    Timer {
        id: toastTimer

        interval: 3200
        repeat: false
        onTriggered: root.showToastNotification = false
    }

    Connections {
        function onPresetSaved(id, name) {
            root.showToast(qsTr("Preset '%1' saved").arg(name), "inventory_2");
        }

        function onThemeSaved(id, name) {
            root.showToast(qsTr("Theme '%1' saved").arg(name), "style");
        }

        target: PresetService
    }

    Timer {
        id: flashTabTimer

        interval: 100
        repeat: false
        onTriggered: root.applySearchFilter()
    }

    Connections {
        function onValuesChanged() {
            root.launcherAppsRevision++;
        }

        target: DesktopEntries.applications
    }

    Timer {
        id: focusTimer

        interval: 50
        repeat: false
        onTriggered: {
            if (typeof windowContentWrapper !== "undefined" && windowContentWrapper)
                windowContentWrapper.forceActiveFocus();

        }
    }

    Timer {
        id: closeTakeoverFallbackTimer
        interval: 90
        repeat: false
        onTriggered: {
            if (root._waitingCloseTakeover) {
                root._finalizeClose();
            }
        }
    }

    Connections {
        target: SettingsService
        function onLiquidHandoffReady() {
            if (root.isOpen && !closeSequence.running && !root._waitingCloseTakeover) {
                startupSequence.restart();
                focusTimer.restart();
            }
        }
        function onCloseTakeoverReady() {
            if (root._waitingCloseTakeover) {
                root._finalizeClose();
            }
        }
    }

    ParallelAnimation {
        id: startupSequence

        running: false

        NumberAnimation {
            target: root
            property: "introBase"
            from: 0
            to: 1
            duration: SettingsService.transitionMode === "opening" ? Motion.dur(95) : Motion.dur(360)
            easing.type: Easing.OutCubic
        }

        SequentialAnimation {
            PauseAnimation {
                duration: SettingsService.transitionMode === "opening" ? 0 : 40
            }

            NumberAnimation {
                target: root
                property: "introSidebar"
                from: 0
                to: 1
                duration: Motion.dur(240)
                easing.type: Easing.OutQuart
            }

        }

        SequentialAnimation {
            PauseAnimation {
                duration: SettingsService.transitionMode === "opening" ? 0 : 60
            }

            NumberAnimation {
                target: root
                property: "introTabs"
                from: 0
                to: 1
                duration: Motion.dur(280)
                easing.type: Easing.Linear
            }

        }

        SequentialAnimation {
            PauseAnimation {
                duration: SettingsService.transitionMode === "opening" ? 20 : 100
            }

            NumberAnimation {
                target: root
                property: "introContent"
                from: 0
                to: 1
                duration: Motion.dur(300)
                easing.type: Easing.OutQuart
            }

        }

    }

    SequentialAnimation {
        id: closeSequence

        running: false

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "introContent"
                to: 0
                duration: Motion.dur(90)
                easing.type: Easing.InExpo
            }

            NumberAnimation {
                target: root
                property: "introSidebar"
                to: 0
                duration: Motion.dur(90)
                easing.type: Easing.InExpo
            }

            NumberAnimation {
                target: root
                property: "introTabs"
                to: 0
                duration: Motion.dur(75)
                easing.type: Easing.InQuad
            }

        }

        ScriptAction {
            script: {
                root._waitingCloseTakeover = true;
                closeTakeoverFallbackTimer.restart();
                SettingsService.triggerLiquidClose();
            }
        }

    }

    WallpaperService {
        id: wallpaperService
    }

    Process {
        id: reloadShellProc

        command: ["asura", "reload"]
        onExited: (exitCode) => {
            root.showToast(qsTr("Asura Shell reloaded"), "refresh");
        }
    }

    Process {
        id: playSoundProc

        command: []
    }

    Process {
        id: loadTemplatesProc

        command: ["cat", root.templatesJsonPath]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return ;

                try {
                    var data = JSON.parse(text.trim());
                    if (data && Array.isArray(data.templates))
                        root.loadedTemplatesData = data.templates;

                } catch (e) {
                    console.warn("SettingsWindow: Error parsing templates.json:", e);
                }
            }
        }

    }

    Process {
        id: applyTemplatesProc

        property bool feedbackActive: false

        command: ["/usr/bin/bash", root.switchwallScriptPath]
        running: false
        onExited: (code) => {
            applyTemplatesProc.feedbackActive = true;
            applyFeedbackTimer.restart();
        }
    }

    Timer {
        id: applyFeedbackTimer

        interval: 2500
        repeat: false
        onTriggered: applyTemplatesProc.feedbackActive = false
    }

    Process {
        id: wpListProc

        command: ["python3", root.wallpaperListScriptPath, Config.toLocalPath(Config.cfg.wallpaperFolder || "/Pictures/Wallpapers")]

        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return ;

                try {
                    var data = JSON.parse(text.trim());
                    if (Array.isArray(data.wallpapers))
                        root.availableWallpapers = data.wallpapers;

                } catch (e) {
                    console.warn("Error parsing wallpapers:", e);
                }
            }
        }

    }

    Process {
        id: importWpProc

        command: ["zenity", "--file-selection", "--title=Select Wallpaper", "--file-filter=Images | *.jpg *.jpeg *.png *.webp *.bmp *.svg"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return ;

                var chosenPath = text.trim();
                Config.cfg.wallpaper = chosenPath;
                Config.save();
                if (Config.cfg.colorsAutoGenerate)
                    Colors.generateDynamicColors(chosenPath, Config.cfg.isDarkMode, Config.cfg.scheme);

                root.refreshWallpapers();
            }
        }

    }

    Process {
        id: selectFolderProc

        command: ["zenity", "--file-selection", "--directory", "--title=Select Wallpaper Folder"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return ;

                var folderPath = text.trim();
                var home = Quickshell.env("HOME");
                if (folderPath.startsWith(home))
                    folderPath = folderPath.substring(home.length);

                Config.cfg.wallpaperFolder = folderPath;
                Config.save();
                root.refreshWallpapers();
            }
        }

    }

    Process {
        id: selectRecordingsFolderProc

        command: ["zenity", "--file-selection", "--directory", "--title=Select Screen Recordings Folder"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return ;

                var folderPath = text.trim();
                var home = Quickshell.env("HOME");
                if (folderPath.startsWith(home))
                    folderPath = "~" + folderPath.substring(home.length);

                Config.cfg.recordingsFolder = folderPath;
                Config.save();
            }
        }

    }

    Item {
        id: windowContentWrapper

        anchors.fill: parent
        focus: true
        opacity: root.introBase
        scale: (SettingsService.transitionMode === "opening" || SettingsService.transitionMode === "closing") ? 1.0 : (0.95 + (0.05 * root.introBase))
        Keys.onEscapePressed: (event) => {
            if (root.activeMonitorsTab && root.activeMonitorsTab.confirmationActive) {
                root.activeMonitorsTab.revertToPreviousConfig();
                event.accepted = true;
                return ;
            }
            if (root.showAppletConfigModal) {
                root.closeAppletConfigModal();
                event.accepted = true;
                return ;
            }
            if (root.showWallpaperPickerModal) {
                root.closeWallpaperPicker();
                event.accepted = true;
                return ;
            }
            if (root.activeAppsTab && root.activeAppsTab.activePickerCategory !== null) {
                root.activeAppsTab.closeAppPicker();
                event.accepted = true;
                return ;
            }
            if (root.subpageStack.length > 0) {
                root.popSubpage();
                event.accepted = true;
                return ;
            }
            root.closeWindow();
            event.accepted = true;
        }
        Keys.onPressed: (event) => {
            if (event.modifiers === Qt.AltModifier && event.key === Qt.Key_Left && root.subpageStack.length > 0) {
                root.popSubpage();
                event.accepted = true;
                return ;
            }
            if (root.activeMonitorsTab && root.activeMonitorsTab.confirmationActive) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.activeMonitorsTab.confirmChanges();
                    event.accepted = true;
                    return ;
                }
            }
            if (event.modifiers === Qt.ControlModifier) {
                if (event.key === Qt.Key_F) {
                    settingsSearchInput.forceActiveFocus();
                    settingsSearchInput.selectAll();
                    event.accepted = true;
                    return ;
                }
                var currIdx = root.tabOrder.indexOf(root.currentTab);
                if (currIdx === -1)
                    currIdx = 0;

                if (event.key === Qt.Key_PageDown || event.key === Qt.Key_Tab) {
                    root.selectTab(root.tabOrder[(currIdx + 1) % root.tabOrder.length]);
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_Backtab) {
                    root.selectTab(root.tabOrder[(currIdx - 1 + root.tabOrder.length) % root.tabOrder.length]);
                    event.accepted = true;
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Colors.m3Surface, Config.effectiveGeneralOpacity)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46
                    opacity: root.introSidebar

                    transform: Translate {
                        x: -10 * root.introDirX * (1 - root.introSidebar)
                        y: -10 * root.introDirY * (1 - root.introSidebar)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        spacing: 12

                        Rectangle {
                            implicitWidth: 38
                            implicitHeight: 38
                            radius: Config.m3PillRadius(width)
                            color: Colors.m3IconContainer

                            Text {
                                anchors.centerIn: parent
                                text: "settings"
                                font.pixelSize: 21
                                font.family: "Material Symbols Rounded"
                                color: root.color1
                            }

                        }

                        ColumnLayout {
                            spacing: 1

                            Text {
                                text: qsTr("Settings")
                                font.pixelSize: 16
                                font.bold: true
                                font.family: "Google Sans"
                                color: root.textBright
                            }

                            Text {
                                text: qsTr("Asura Shell Configuration")
                                font.pixelSize: 12
                                font.family: "Google Sans"
                                color: root.textMuted
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            implicitWidth: 36
                            implicitHeight: 36
                            radius: Config.m3PillRadius(width)
                            color: winCloseH.hovered ? Qt.alpha(Colors.cfg.error, 0.20) : (winCloseMa.pressed ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer)
                            scale: winCloseMa.pressed ? 0.92 : 1

                            Text {
                                anchors.centerIn: parent
                                text: "close"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 18
                                color: winCloseH.hovered ? Colors.cfg.error : root.textBright
                                rotation: winCloseH.hovered ? 90 : 0

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 150
                                    }

                                }

                                Behavior on rotation {
                                    NumberAnimation {
                                        duration: 240
                                        easing.type: Easing.OutCubic
                                    }

                                }

                            }

                            HoverHandler {
                                id: winCloseH
                            }

                            MouseArea {
                                id: winCloseMa

                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeWindow()
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 150
                                }

                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 150
                                    easing.type: Easing.OutCubic
                                }

                            }

                        }

                    }

                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 18

                    Item {
                        id: navRailCard

                        Layout.fillHeight: true
                        Layout.preferredWidth: 262
                        opacity: root.introSidebar

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 12

                            Rectangle {
                                id: fabConfig

                                property bool justCopied: false

                                Layout.fillWidth: true
                                Layout.preferredHeight: 58
                                radius: Config.m3ClampedCardRadius(height)
                                color: fabConfig.justCopied
                                    ? Qt.alpha(Colors.cfg.success, 0.16)
                                    : (fabH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)
                                scale: fabMa.pressed ? 0.97 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 12

                                    Rectangle {
                                        implicitWidth: 36
                                        implicitHeight: 36
                                        radius: Config.m3PillRadius(width)
                                        color: fabConfig.justCopied ? Qt.alpha(Colors.cfg.success, 0.22) : Colors.m3SecondaryContainer

                                        Text {
                                            anchors.centerIn: parent
                                            text: fabConfig.justCopied ? "check" : "folder"
                                            font.pixelSize: 19
                                            font.family: "Material Symbols Rounded"
                                            color: fabConfig.justCopied ? Colors.cfg.success : Colors.m3OnSecondaryContainer
                                        }

                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: fabConfig.justCopied ? qsTr("Path Copied!") : qsTr("Config files")
                                            font.pixelSize: 13
                                            font.bold: true
                                            font.family: "Google Sans"
                                            color: root.textBright
                                        }

                                        Text {
                                            text: fabConfig.justCopied ? qsTr("Copied to clipboard") : qsTr("Open or copy path")
                                            font.pixelSize: 11
                                            font.family: "Google Sans"
                                            color: root.textMuted
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                    }

                                }

                                Timer {
                                    id: revertFabTimer

                                    interval: 1600
                                    onTriggered: fabConfig.justCopied = false
                                }

                                HoverHandler {
                                    id: fabH
                                }

                                MouseArea {
                                    id: fabMa

                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton) {
                                            Quickshell.clipboardText = root.configDirPath;
                                            fabConfig.justCopied = true;
                                            revertFabTimer.restart();
                                        } else {
                                            Qt.openUrlExternally("file://" + root.configDirPath);
                                        }
                                    }
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 150
                                    }

                                }

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.OutCubic
                                    }

                                }

                            }

                            Rectangle {
                                id: searchBoxRect

                                Layout.fillWidth: true
                                implicitHeight: 42
                                radius: Config.m3PillRadius(height)
                                color: settingsSearchInput.activeFocus ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.06) : Colors.m3SurfaceContainerHigh

                                Behavior on color {
                                    ColorAnimation { duration: 150 }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Text {
                                        text: "search"
                                        font.pixelSize: 18
                                        font.family: "Material Symbols Rounded"
                                        color: settingsSearchInput.activeFocus ? Colors.m3OnSecondaryContainer : root.textMuted
                                    }

                                    TextInput {
                                        id: settingsSearchInput

                                        Layout.fillWidth: true
                                        font.pixelSize: 13
                                        font.family: "Google Sans"
                                        color: root.textBright
                                        clip: true
                                        selectByMouse: true
                                        text: root.settingsSearchQuery
                                        onTextChanged: root.settingsSearchQuery = text
                                        onAccepted: {
                                            if (root.visibleSettingsTabs.length > 0) {
                                                root.selectTab(root.visibleSettingsTabs[0].id);
                                                flashTabTimer.restart();
                                            }
                                        }

                                        Text {
                                            text: qsTr("Search settings...")
                                            font.pixelSize: 13
                                            font.family: "Google Sans"
                                            color: Qt.alpha(root.textMuted, 0.72)
                                            visible: parent.text === "" && !parent.activeFocus
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                    }

                                    Rectangle {
                                        visible: root.settingsSearchQuery !== ""
                                        implicitWidth: 20
                                        implicitHeight: 20
                                        radius: 10
                                        color: searchClearMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(root.textColor, 0.12)
                                        scale: searchClearMa.pressed ? 0.88 : 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "close"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 13
                                            color: searchClearMa.containsMouse ? Colors.m3OnSecondaryContainer : root.textMuted
                                        }

                                        MouseArea {
                                            id: searchClearMa

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.settingsSearchQuery = "";
                                                settingsSearchInput.text = "";
                                            }
                                        }

                                        Behavior on color {
                                            ColorAnimation {
                                                duration: 150
                                            }

                                        }

                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: 150
                                                easing.type: Easing.OutCubic
                                            }

                                        }

                                    }

                                }

                            }

                            Flickable {
                                id: navRailFlickable

                                property real scrollTargetY: contentY

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentHeight: tabsColContainer.implicitHeight + 16
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                maximumFlickVelocity: 4000
                                flickDeceleration: 1500
                                onContentYChanged: {
                                    if (!navScrollAnim.running)
                                        scrollTargetY = contentY;

                                }

                                WheelHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    onWheel: (event) => {
                                        var delta = event.angleDelta.y;
                                        if (delta === 0)
                                            return ;

                                        var step = (delta / 120) * 100;
                                        var maxY = Math.max(0, navRailFlickable.contentHeight - navRailFlickable.height);
                                        var base = navScrollAnim.running ? navRailFlickable.scrollTargetY : navRailFlickable.contentY;
                                        var target = Math.max(0, Math.min(maxY, base - step));
                                        navRailFlickable.scrollTargetY = target;
                                        navRailFlickable.contentY = target;
                                    }
                                }

                                Item {
                                    id: tabsColContainer

                                    width: navRailFlickable.width
                                    implicitHeight: tabsCol.implicitHeight

                                    ColumnLayout {
                                        id: tabsCol

                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        spacing: 14
                                        z: 1

                                        Repeater {
                                            model: root.visibleSettingsBlocks

                                            delegate: Item {
                                                id: navBlockCard

                                                required property var modelData
                                                required property int index

                                                Layout.fillWidth: true
                                                implicitHeight: blockItemsCol.implicitHeight
                                                opacity: root.getTabOpacity(index)
                                                scale: 0.975 + 0.025 * root.getTabProgress(index)

                                                transform: Translate {
                                                    x: -12 * root.introDirX * (1 - root.getTabProgress(navBlockCard.index))
                                                    y: -12 * root.introDirY * (1 - root.getTabProgress(navBlockCard.index))
                                                }

                                                ColumnLayout {
                                                    id: blockItemsCol

                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.top: parent.top
                                                    spacing: 3

                                                    Repeater {
                                                        model: navBlockCard.modelData.items

                                                        delegate: Rectangle {
                                                            id: tabItemDelegate

                                                            required property var modelData
                                                            required property int index
                                                            readonly property bool isActive: root.currentTab === modelData.id
                                                            readonly property bool isFirstInBlock: index === 0
                                                            readonly property bool isLastInBlock: index === (navBlockCard.modelData.items.length - 1)

                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: 58
                                                            topLeftRadius: isActive ? Config.m3ClampedCardRadius(height) : (isFirstInBlock ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius)
                                                            topRightRadius: isActive ? Config.m3ClampedCardRadius(height) : (isFirstInBlock ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius)
                                                            bottomLeftRadius: isActive ? Config.m3ClampedCardRadius(height) : (isLastInBlock ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius)
                                                            bottomRightRadius: isActive ? Config.m3ClampedCardRadius(height) : (isLastInBlock ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius)
                                                            color: isActive
                                                                ? Colors.m3SecondaryContainer
                                                                : (tabMaItem.pressed
                                                                    ? Colors.m3SecondaryContainer
                                                                    : (tabMaItem.containsMouse
                                                                        ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
                                                                        : Qt.alpha(Colors.m3SurfaceContainer, Math.min(1.0, Config.effectiveGeneralOpacity + 0.05))))

                                                            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                            Behavior on topLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                            Behavior on topRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                            Behavior on bottomLeftRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                            Behavior on bottomRightRadius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                                            RowLayout {
                                                                anchors.fill: parent
                                                                anchors.leftMargin: 14
                                                                anchors.rightMargin: 14
                                                                spacing: 12

                                                                Rectangle {
                                                                    implicitWidth: 36
                                                                    implicitHeight: 36
                                                                    radius: Config.m3PillRadius(width)
                                                                    color: tabItemDelegate.isActive
                                                                        ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16)
                                                                        : Colors.m3IconContainer

                                                                    Behavior on color {
                                                                        ColorAnimation { duration: 160 }
                                                                    }

                                                                    Text {
                                                                        anchors.centerIn: parent
                                                                        text: tabItemDelegate.modelData.icon
                                                                        font.pixelSize: 18
                                                                        font.family: "Material Symbols Rounded"
                                                                        color: tabItemDelegate.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.primary

                                                                        Behavior on color {
                                                                            ColorAnimation { duration: 160 }
                                                                        }
                                                                    }
                                                                }

                                                                ColumnLayout {
                                                                    Layout.fillWidth: true
                                                                    spacing: 2

                                                                    Text {
                                                                        text: tabItemDelegate.modelData.name
                                                                        font.pixelSize: 13
                                                                        font.bold: true
                                                                        font.family: "Google Sans"
                                                                        color: tabItemDelegate.isActive ? Colors.m3OnSecondaryContainer : root.textBright
                                                                        Layout.fillWidth: true
                                                                        elide: Text.ElideRight

                                                                        Behavior on color {
                                                                            ColorAnimation { duration: 160 }
                                                                        }
                                                                    }

                                                                    Text {
                                                                        text: tabItemDelegate.modelData.desc
                                                                        font.pixelSize: 11
                                                                        font.family: "Google Sans"
                                                                        color: tabItemDelegate.isActive ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : root.textMuted
                                                                        Layout.fillWidth: true
                                                                        elide: Text.ElideRight

                                                                        Behavior on color {
                                                                            ColorAnimation { duration: 160 }
                                                                        }
                                                                    }
                                                                }
                                                            }

                                                            MouseArea {
                                                                id: tabMaItem

                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    root.selectTab(tabItemDelegate.modelData.id);
                                                                    if (root.settingsSearchQuery.trim() !== "")
                                                                        flashTabTimer.restart();
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Behavior on contentY {
                                    NumberAnimation {
                                        id: navScrollAnim

                                        duration: 180
                                        easing.type: Easing.OutQuad
                                    }

                                }

                            }

                        }

                        transform: Translate {
                            x: -14 * root.introDirX * (1 - root.introSidebar)
                            y: -14 * root.introDirY * (1 - root.introSidebar)
                        }

                    }

                    Item {
                        id: contentContainerCard

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        opacity: root.introContent
                        scale: 0.985 + (0.015 * root.introContent)

                        Rectangle {
                            id: subpageHeaderBar

                            visible: root.subpageStack.length > 0
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: visible ? 52 : 0
                            color: Colors.m3Surface
                            z: 10

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    implicitWidth: 36
                                    implicitHeight: 36
                                    radius: Config.m3PillRadius(width)
                                    color: backBtnMa.pressed
                                        ? Colors.m3SecondaryContainer
                                        : (backBtnMa.containsMouse ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                                    Behavior on color {
                                        ColorAnimation { duration: 140 }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "arrow_back"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 19
                                        color: backBtnMa.containsMouse ? Colors.m3OnSecondaryContainer : root.textBright
                                    }

                                    MouseArea {
                                        id: backBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.popSubpage()
                                    }
                                }

                                Text {
                                    text: root.currentTabMeta ? root.currentTabMeta.name : ""
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: rootCrumbMa.containsMouse ? Colors.m3OnSecondaryContainer : root.textMuted

                                    MouseArea {
                                        id: rootCrumbMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.popToRoot()
                                    }
                                }

                                Repeater {
                                    model: root.subpageStack

                                    delegate: RowLayout {
                                        required property var modelData
                                        required property int index
                                        readonly property bool isCurrent: index === (root.subpageStack.length - 1)

                                        spacing: 6

                                        Text {
                                            text: "chevron_right"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 17
                                            color: root.textMuted
                                        }

                                        Text {
                                            text: modelData.title || modelData.id
                                            font.family: "Google Sans"
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: isCurrent ? root.textBright : root.textMuted
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }
                            }
                        }

                        Flickable {
                            id: contentFlickable

                            property real scrollTargetY: contentY

                            anchors.top: subpageHeaderBar.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 6
                            anchors.rightMargin: 10
                            anchors.topMargin: root.subpageStack.length > 0 ? 12 : 4
                            anchors.bottomMargin: 12
                            contentHeight: contentCol.implicitHeight + 16
                            clip: true
                            layer.enabled: tabSwitchAnim.running || tabSlideAnim.running
                            layer.smooth: true
                            boundsBehavior: Flickable.StopAtBounds
                            maximumFlickVelocity: 4000
                            flickDeceleration: 1500
                            onContentYChanged: {
                                if (!scrollAnim.running)
                                    scrollTargetY = contentY;

                                if (root.activePageId === "colors" && contentY + height >= contentHeight - 400) {
                                    if (root.paletteDisplayLimit < root.displayedPalettes.length)
                                        root.paletteDisplayLimit += 36;

                                }
                            }

                            WheelHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: (event) => {
                                    var delta = event.angleDelta.y;
                                    if (delta === 0)
                                        return ;

                                    var step = (delta / 120) * 120;
                                    var maxY = Math.max(0, contentFlickable.contentHeight - contentFlickable.height);
                                    var base = scrollAnim.running ? contentFlickable.scrollTargetY : contentFlickable.contentY;
                                    var target = Math.max(0, Math.min(maxY, base - step));
                                    contentFlickable.scrollTargetY = target;
                                    contentFlickable.contentY = target;
                                }
                            }

                            ColumnLayout {
                                id: contentCol

                                width: parent.width
                                spacing: 22
                                opacity: 1

                                NumberAnimation {
                                    id: tabSwitchAnim

                                    target: contentCol
                                    property: "opacity"
                                    from: 0
                                    to: 1
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    id: tabSlideAnim

                                    target: tabTranslate
                                    property: "y"
                                    from: 14
                                    to: 0
                                    duration: 250
                                    easing.type: Easing.OutCubic
                                }

                                Component {
                                    id: networkTabComp
                                    NetworkTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: wifiSubpageComp
                                    WifiSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: hotspotSubpageComp
                                    HotspotSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: vpnSubpageComp
                                    VpnSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: dnsSubpageComp
                                    DnsSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: connectedDevicesTabComp
                                    ConnectedDevicesTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: bluetoothSubpageComp
                                    BluetoothSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: asuraShareSubpageComp
                                    InConstructionView {
                                        icon: "share"
                                        title: qsTr("Asura share")
                                        subtitle: qsTr("Fast peer-to-peer file and link sharing between nearby devices is under construction.")
                                    }
                                }
                                Component {
                                    id: asuraSyncSubpageComp
                                    InConstructionView {
                                        icon: "sync"
                                        title: qsTr("Asura sync")
                                        subtitle: qsTr("Cross-device clipboard, notification, and settings sync is under construction.")
                                    }
                                }
                                Component {
                                    id: appearanceTabComp
                                    AppearanceTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: themeTabComp
                                    ThemeTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: appthemingTabComp
                                    AppThemingTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: barTabComp
                                    BarTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: dockTabComp
                                    DockTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: launcherTabComp
                                    LauncherTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: windowsTabComp
                                    WindowsTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: appearanceAdvancedSubpageComp
                                    AppearanceAdvancedSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: appStyleSubpageComp
                                    AppStyleSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: iconThemeSubpageComp
                                    IconThemeSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: mouseCursorSubpageComp
                                    MouseCursorSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: systemFontSubpageComp
                                    SystemFontSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: themesTabComp
                                    ThemesTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: myThemesSubpageComp
                                    MyThemesSubpage { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: themeStoreSubpageComp
                                    InConstructionView {
                                        icon: "storefront"
                                        title: qsTr("Theme Store")
                                        subtitle: qsTr("Community theme gallery and one-click theme installs are under construction.")
                                    }
                                }
                                Component {
                                    id: displayTabComp
                                    DisplayTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: monitorsTabComp
                                    MonitorsTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: powerTabComp
                                    PowerTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: keyboardTabComp
                                    KeyboardTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: appsTabComp
                                    AppsTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: notificationsTabComp
                                    NotificationsTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: shortcutsTabComp
                                    ShortcutsTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: presetsTabComp
                                    PresetsTab { settingsRoot: settingsWindowRoot }
                                }
                                Component {
                                    id: pluginsTabComp
                                    InConstructionView {
                                        icon: "extension"
                                        title: qsTr("Plugins")
                                        subtitle: qsTr("The Asura Shell plugin manager and extension API are currently under construction.")
                                    }
                                }
                                Component {
                                    id: aboutTabComp
                                    AboutTab { settingsRoot: settingsWindowRoot }
                                }

                                // Block 1 Loaders
                                Loader {
                                    id: networkTabLoader
                                    property bool loadedOnce: root.activePageId === "network"
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "network" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "network"
                                    sourceComponent: active ? networkTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: wifiSubpageLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "wifi" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "wifi"
                                    sourceComponent: active ? wifiSubpageComp : null
                                }
                                Loader {
                                    id: hotspotSubpageLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "hotspot" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "hotspot"
                                    sourceComponent: active ? hotspotSubpageComp : null
                                }
                                Loader {
                                    id: vpnSubpageLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "vpn" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "vpn"
                                    sourceComponent: active ? vpnSubpageComp : null
                                }
                                Loader {
                                    id: dnsSubpageLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "dns" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "dns"
                                    sourceComponent: active ? dnsSubpageComp : null
                                }
                                Loader {
                                    id: connectedDevicesTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "connected_devices" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "connected_devices"
                                    sourceComponent: active ? connectedDevicesTabComp : null
                                }
                                Loader {
                                    id: bluetoothSubpageLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "bluetooth" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "bluetooth"
                                    sourceComponent: active ? bluetoothSubpageComp : null
                                }
                                Loader {
                                    id: asuraShareSubpageLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "asura_share"
                                    visible: active
                                    sourceComponent: active ? asuraShareSubpageComp : null
                                }
                                Loader {
                                    id: asuraSyncSubpageLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "asura_sync"
                                    visible: active
                                    sourceComponent: active ? asuraSyncSubpageComp : null
                                }

                                // Block 2 Loaders
                                Loader {
                                    id: appearanceTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "appearance" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "appearance"
                                    sourceComponent: active ? appearanceTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: themeTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "colors" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "colors"
                                    sourceComponent: active ? themeTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: appthemingTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "apptheming" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "apptheming"
                                    sourceComponent: active ? appthemingTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: barTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "bar" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "bar"
                                    sourceComponent: active ? barTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: dockTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "dock" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "dock"
                                    sourceComponent: active ? dockTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: launcherTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "launcher" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "launcher"
                                    sourceComponent: active ? launcherTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: windowsTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "windows" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "windows"
                                    sourceComponent: active ? windowsTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: appearanceAdvancedSubpageLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "appearance_advanced" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "appearance_advanced"
                                    sourceComponent: active ? appearanceAdvancedSubpageComp : null
                                }
                                Loader {
                                    id: appStyleSubpageLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "advanced_app_style"
                                    visible: active
                                    sourceComponent: active ? appStyleSubpageComp : null
                                }
                                Loader {
                                    id: iconThemeSubpageLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "advanced_icon_theme"
                                    visible: active
                                    sourceComponent: active ? iconThemeSubpageComp : null
                                }
                                Loader {
                                    id: mouseCursorSubpageLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "advanced_mouse_cursor"
                                    visible: active
                                    sourceComponent: active ? mouseCursorSubpageComp : null
                                }
                                Loader {
                                    id: systemFontSubpageLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "advanced_system_font"
                                    visible: active
                                    sourceComponent: active ? systemFontSubpageComp : null
                                }
                                Loader {
                                    id: themesTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "themes" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "themes"
                                    sourceComponent: active ? themesTabComp : null
                                }
                                Loader {
                                    id: themeStoreSubpageLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "theme_store"
                                    visible: active
                                    sourceComponent: active ? themeStoreSubpageComp : null
                                }

                                // Block 3 Loaders
                                Loader {
                                    id: displayTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "display" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "display"
                                    sourceComponent: active ? displayTabComp : null
                                }
                                Loader {
                                    id: monitorsTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "monitors" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "monitors"
                                    sourceComponent: active ? monitorsTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: powerTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "power" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "power"
                                    sourceComponent: active ? powerTabComp : null
                                }
                                Loader {
                                    id: keyboardTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "keyboard" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "keyboard"
                                    sourceComponent: active ? keyboardTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }

                                // Block 4 Loaders
                                Loader {
                                    id: appsTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "apps" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "apps"
                                    sourceComponent: active ? appsTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: notificationsTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "notifications" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "notifications"
                                    sourceComponent: active ? notificationsTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: shortcutsTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "shortcuts" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "shortcuts"
                                    sourceComponent: active ? shortcutsTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }

                                // Themes -> My themes dedicated loader (Appearance-only themes)
                                Loader {
                                    id: myThemesSubpageLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "my_themes" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "my_themes"
                                    sourceComponent: active ? myThemesSubpageComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }

                                // Block 5 Loaders (Presets = Full System Snapshots)
                                Loader {
                                    id: presetsTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "presets" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "presets"
                                    sourceComponent: active ? presetsTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }
                                Loader {
                                    id: pluginsTabLoader
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "plugins"
                                    visible: active
                                    sourceComponent: active ? pluginsTabComp : null
                                }
                                Loader {
                                    id: aboutTabLoader
                                    property bool loadedOnce: false
                                    asynchronous: true
                                    Layout.fillWidth: true
                                    active: root.activePageId === "about" || loadedOnce
                                    onActiveChanged: if (active) loadedOnce = true
                                    visible: root.activePageId === "about"
                                    sourceComponent: active ? aboutTabComp : null
                                    onLoaded: if (visible && root.settingsSearchQuery.trim() !== "") flashTabTimer.restart()
                                }

                                Item {
                                    id: noResultsPlaceholder

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 260
                                    visible: root.settingsSearchQuery.trim() !== "" && root.tabHasNoMatches

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 12

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            implicitWidth: 56
                                            implicitHeight: 56
                                            radius: 28
                                            color: Qt.alpha(Colors.cfg.base03, 0.4)

                                            Text {
                                                anchors.centerIn: parent
                                                text: "search_off"
                                                font.family: "Material Symbols Rounded"
                                                font.pixelSize: 28
                                                color: Colors.cfg.base04
                                            }

                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: qsTr("No matching settings found in this tab")
                                            font.family: "Google Sans"
                                            font.pixelSize: 15
                                            font.bold: true
                                            color: Colors.cfg.base06
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: qsTr("Try searching other suggested tabs on the left or clear the search query")
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            color: Colors.cfg.base04
                                        }

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.topMargin: 8
                                            implicitWidth: clearSearchBtnText.implicitWidth + 24
                                            implicitHeight: 32
                                            radius: 16
                                            color: clearSearchBtnMa.containsMouse ? Qt.alpha(Colors.cfg.primary, 0.25) : Qt.alpha(Colors.cfg.base03, 0.5)
                                            border.color: Qt.alpha(Colors.cfg.primary, 0.4)
                                            border.width: 1

                                            Text {
                                                id: clearSearchBtnText

                                                anchors.centerIn: parent
                                                text: qsTr("Clear Search")
                                                font.family: "Google Sans"
                                                font.pixelSize: 12
                                                font.bold: true
                                                color: Colors.cfg.primary
                                            }

                                            MouseArea {
                                                id: clearSearchBtnMa

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.settingsSearchQuery = "";
                                                    if (typeof settingsSearchInput !== "undefined" && settingsSearchInput)
                                                        settingsSearchInput.text = "";

                                                }
                                            }

                                        }

                                    }

                                }

                                transform: Translate {
                                    id: tabTranslate

                                    y: 0
                                }

                            }

                            Behavior on contentY {
                                NumberAnimation {
                                    id: scrollAnim

                                    duration: 180
                                    easing.type: Easing.OutQuad
                                }

                            }

                            ScrollBar.vertical: ScrollBar {
                                id: vScrollBar

                                policy: ScrollBar.AsNeeded
                                active: vScrollBar.hovered || vScrollBar.pressed

                                contentItem: Rectangle {
                                    implicitWidth: 3
                                    radius: 1.5
                                    color: vScrollBar.pressed ? root.color1 : (vScrollBar.hovered ? Qt.alpha(root.color1, 0.8) : Qt.alpha(root.textColor, 0.2))
                                }

                                background: Item {
                                    implicitWidth: 3
                                }

                            }

                        }

                        transform: Translate {
                            x: -18 * root.introDirX * (1 - root.introContent)
                            y: -18 * root.introDirY * (1 - root.introContent)
                        }

                    }

                }

            }

        }

    }

    AppletConfigModal {
        id: appletConfigModal

        settingsRoot: settingsWindowRoot
    }

    Rectangle {
        id: floatingAppletDrag

        visible: root.isDraggingApplet
        z: 99999
        width: 250
        height: 44
        radius: 8
        x: Math.max(10, Math.min(root.width - width - 10, root.appletDragX - 30))
        y: Math.max(10, Math.min(root.height - height - 10, root.appletDragY - 22))
        color: root.surfaceContainer
        border.color: root.color1
        border.width: 2
        opacity: 0.95

        RowLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 8

            Text {
                text: "drag_indicator"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: root.color1
            }

            Rectangle {
                implicitWidth: 26
                implicitHeight: 26
                radius: 6
                color: Qt.alpha(root.color1, 0.2)

                Text {
                    anchors.centerIn: parent
                    text: root.appletDragData ? root.appletDragData.icon : ""
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: root.color1
                }

            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: root.appletDragData ? root.appletDragData.name : ""
                    font.pixelSize: 10
                    font.bold: true
                    font.family: "Google Sans"
                    color: root.textColor
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: root.appletDragHoverZone !== "" ? (qsTr("Moving to ") + root.appletDragHoverZone + " [" + root.appletDragHoverIndex + "]") : qsTr("Dragging...")
                    font.pixelSize: 8
                    font.family: "Google Sans"
                    color: root.color1
                }

            }

            Rectangle {
                implicitWidth: dragBgBadge.implicitWidth + 8
                implicitHeight: 20
                radius: 4
                color: (root.appletDragData && root.appletDragData.hasBackground) ? Qt.alpha(root.color1, 0.2) : root.surface
                border.color: (root.appletDragData && root.appletDragData.hasBackground) ? root.color1 : root.borderCol
                border.width: 1

                Text {
                    id: dragBgBadge

                    anchors.centerIn: parent
                    text: (root.appletDragData && root.appletDragData.hasBackground) ? qsTr("Capsule") : qsTr("No Bg")
                    font.pixelSize: 8
                    font.bold: true
                    font.family: "Google Sans"
                    color: (root.appletDragData && root.appletDragData.hasBackground) ? root.color1 : root.textMuted
                }

            }

        }

    }

    Rectangle {
        id: toastCard

        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        anchors.horizontalCenter: parent.horizontalCenter
        z: 999999
        visible: opacity > 0
        opacity: root.showToastNotification ? 1 : 0
        scale: root.showToastNotification ? 1 : 0.92
        implicitWidth: toastRow.implicitWidth + 28
        implicitHeight: 38
        radius: 19
        color: root.surface
        border.color: Qt.alpha(root.color1, 0.6)
        border.width: 1.5

        RowLayout {
            id: toastRow

            anchors.centerIn: parent
            spacing: 8

            Text {
                text: root.toastIcon
                font.pixelSize: 18
                font.family: "Material Symbols Rounded"
                color: root.color1
            }

            Text {
                text: root.toastMessage
                font.pixelSize: 11
                font.bold: true
                font.family: "Google Sans"
                color: root.textBright
            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }

        }

        Behavior on scale {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutBack
            }

        }

    }

    Rectangle {
        id: monitorConfirmCard

        readonly property int countdown: (root.activeMonitorsTab ? root.activeMonitorsTab.revertCountdown : 15)

        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        anchors.horizontalCenter: parent.horizontalCenter
        z: 999998
        visible: opacity > 0
        opacity: (root.activeMonitorsTab && root.activeMonitorsTab.confirmationActive) ? 1 : 0
        scale: (root.activeMonitorsTab && root.activeMonitorsTab.confirmationActive) ? 1 : 0.94
        implicitWidth: Math.min(parent.width - 48, Math.max(720, monitorConfirmRow.implicitWidth + 36))
        width: implicitWidth
        implicitHeight: monitorConfirmRow.implicitHeight + 24
        height: implicitHeight
        radius: 18
        color: root.surface
        border.color: (countdown <= 5) ? Colors.cfg.error : Qt.alpha(root.color1, 0.6)
        border.width: 1.5
        clip: true

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            height: 3
            width: parent.width * Math.max(0, Math.min(1, monitorConfirmCard.countdown / 15))
            color: (monitorConfirmCard.countdown <= 5) ? Colors.cfg.error : root.color1

            Behavior on width {
                NumberAnimation {
                    duration: 950
                    easing.type: Easing.Linear
                }

            }

            Behavior on color {
                ColorAnimation {
                    duration: 200
                }

            }

        }

        RowLayout {
            id: monitorConfirmRow

            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            anchors.topMargin: 12
            anchors.bottomMargin: 12
            spacing: 14

            Rectangle {
                implicitWidth: 38
                implicitHeight: 38
                radius: 19
                color: (monitorConfirmCard.countdown <= 5) ? Qt.alpha(Colors.cfg.error, 0.22) : Qt.alpha(root.color1, 0.18)
                border.color: (monitorConfirmCard.countdown <= 5) ? Colors.cfg.error : Qt.alpha(root.color1, 0.4)
                border.width: 1.5

                Text {
                    anchors.centerIn: parent
                    text: monitorConfirmCard.countdown + "s"
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: (monitorConfirmCard.countdown <= 5) ? Colors.cfg.error : root.color1
                }

            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 160
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: qsTr("Keep these display settings?")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: root.textBright
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: qsTr("Reverting in %1s if not confirmed • Press Enter to keep, Esc to revert").arg(monitorConfirmCard.countdown)
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    color: root.textMuted
                    elide: Text.ElideRight
                }

            }

            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 8

                SettingButton {
                    text: qsTr("Revert Now")
                    icon: "undo"
                    variant: "danger"
                    compact: true
                    Layout.minimumWidth: implicitWidth
                    onClicked: {
                        if (root.activeMonitorsTab)
                            root.activeMonitorsTab.revertToPreviousConfig();

                    }
                }

                SettingButton {
                    text: qsTr("Keep Changes")
                    icon: "check"
                    variant: "primary"
                    compact: true
                    Layout.minimumWidth: implicitWidth
                    onClicked: {
                        if (root.activeMonitorsTab)
                            root.activeMonitorsTab.confirmChanges();

                    }
                }

            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }

        }

        Behavior on scale {
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutBack
            }

        }

    }

    DefaultAppPickerModal {
        id: defaultAppPickerModal

        settingsRoot: settingsWindowRoot
        defaultAppsTab: root.activeAppsTab
    }

    WallpaperPickerModal {
        id: wallpaperPickerModal

        settingsRoot: settingsWindowRoot
    }

    KeyRecorderModal {
        id: keyRecorderModal
    }

}
