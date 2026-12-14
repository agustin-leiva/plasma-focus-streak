import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: "General & Panel"
        icon: "preferences-desktop-plasma"
        source: "config/ConfigGeneral.qml"
    }
    ConfigCategory {
        name: "Appearance"
        icon: "preferences-desktop-color"
        source: "config/ConfigAppearance.qml"
    }
    ConfigCategory {
        name: "Hub & Views"
        icon: "view-list-details"
        source: "config/ConfigHub.qml"
    }
    ConfigCategory {
        name: "Modes & Breaks"
        icon: "chronometer"
        source: "config/ConfigModes.qml"
    }
    ConfigCategory {
        name: "Streaks & Forecast"
        icon: "office-chart-line"
        source: "config/ConfigStreaks.qml"
    }
    ConfigCategory {
        name: "Backup"
        icon: "document-save"
        source: "config/ConfigBackup.qml"
    }
}
