import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

ColumnLayout {
    id: tabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    Layout.fillWidth: true
    spacing: 22

    SettingSectionHeader {
        icon: "auto_awesome"
        title: qsTr("Themes")
        description: qsTr("Manage your saved visual themes or browse community themes")
    }

    SettingNavGroup {
        SettingNavItem {
            icon: "style"
            title: qsTr("My themes")
            description: qsTr("Saved appearance presets, custom rices, and snapshots")
            statusText: (PresetService.presets && PresetService.presets.length > 0)
                ? qsTr("%1 saved").arg(PresetService.presets.length)
                : ""
            onClicked: root.pushSubpage("my_themes", qsTr("My themes"), "style")
        }

        SettingNavItem {
            icon: "storefront"
            title: qsTr("Theme Store")
            description: qsTr("Discover and install curated community themes for Asura")
            isInConstruction: true
            showDivider: false
            onClicked: root.pushSubpage("theme_store", qsTr("Theme Store"), "storefront")
        }
    }
}

