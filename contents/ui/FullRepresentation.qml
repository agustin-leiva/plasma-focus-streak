import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store

PlasmaExtras.Representation {
    id: fullRoot

    required property var appletRoot

    readonly property int presetWidth: {
        var p = Plasmoid.configuration.popupSizePreset || "normal";
        if (p === "compact") return Kirigami.Units.gridUnit * 16;
        if (p === "large") return Kirigami.Units.gridUnit * 25;
        return Kirigami.Units.gridUnit * 20;
    }

    readonly property int presetHeight: {
        var p = Plasmoid.configuration.popupSizePreset || "normal";
        if (p === "compact") return Kirigami.Units.gridUnit * 13;
        if (p === "large") return Kirigami.Units.gridUnit * 21;
        return Kirigami.Units.gridUnit * 17;
    }

    Layout.minimumWidth: Kirigami.Units.gridUnit * 14
    Layout.minimumHeight: Kirigami.Units.gridUnit * 12
    Layout.preferredWidth: Plasmoid.configuration.customPopupWidth > 0
        ? Plasmoid.configuration.customPopupWidth
        : presetWidth
    Layout.preferredHeight: Plasmoid.configuration.customPopupHeight > 0
        ? Plasmoid.configuration.customPopupHeight
        : presetHeight

    readonly property var activeModeStats: Store.computeModeStats(
        appletRoot.historyArr,
        appletRoot.recordsObj,
        appletRoot.currentMode,
        appletRoot.streakRulesCfg
    )

    function cycleSizePreset() {
        Plasmoid.configuration.customPopupWidth = 0;
        Plasmoid.configuration.customPopupHeight = 0;
        var cur = Plasmoid.configuration.popupSizePreset || "normal";
        Plasmoid.configuration.popupSizePreset = (cur === "compact")
            ? "normal"
            : (cur === "normal" ? "large" : "compact");
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        // Top Navigation Bar: Corner Home ("casita"), Streak pill, Hide/Show Ring, Size, Pin, Settings
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            // Corner Home ("casita") button -> switches between Minimal Big-Digits View and Fokus-like Hub View
            PlasmaComponents.ToolButton {
                icon.name: fullRoot.appletRoot.showHubView ? "chronometer" : "go-home"
                checkable: true
                checked: fullRoot.appletRoot.showHubView
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("homeTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: fullRoot.appletRoot.showHubView = !fullRoot.appletRoot.showHubView
            }

            // Active streak badge (click jumps right to Streaks chart in Hub)
            PlasmaComponents.ToolButton {
                text: "🔥 " + fullRoot.appletRoot.t("daysUnit", fullRoot.activeModeStats.currentStreak)
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                onClicked: {
                    fullRoot.appletRoot.activeHubTab = 3;
                    fullRoot.appletRoot.showHubView = true;
                }
            }

            Item { Layout.fillWidth: true }

            // Toggle animated clock ring (Fokus clock ring with option to remove/hide)
            PlasmaComponents.ToolButton {
                visible: !fullRoot.appletRoot.showHubView
                icon.name: Plasmoid.configuration.showClockAnimation ? "view-visible" : "view-hidden"
                PlasmaComponents.ToolTip.text: Plasmoid.configuration.showClockAnimation
                    ? fullRoot.appletRoot.t("hideRingTooltip")
                    : fullRoot.appletRoot.t("showRingTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: Plasmoid.configuration.showClockAnimation = !Plasmoid.configuration.showClockAnimation
            }

            // Cycle popup size (Compact / Normal / Large)
            PlasmaComponents.ToolButton {
                icon.name: "transform-scale"
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("sizeTooltip", Plasmoid.configuration.popupSizePreset || "normal")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: fullRoot.cycleSizePreset()
            }

            // Pin button (keep popup open when clicking outside)
            PlasmaComponents.ToolButton {
                icon.name: "window-pin"
                checkable: true
                checked: fullRoot.appletRoot.pinned
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("pinTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onToggled: fullRoot.appletRoot.pinned = checked
            }

            // Settings button
            PlasmaComponents.ToolButton {
                icon.name: "configure"
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("settingsTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: Plasmoid.internalAction("configure").trigger()
            }
        }

        // Dismissible Earned Break Banner (Fokus-style proportional or fixed break with Dismiss / Quitar button)
        Rectangle {
            Layout.fillWidth: true
            visible: fullRoot.appletRoot.breakSuggestionVisible
            implicitHeight: breakRow.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Kirigami.Units.cornerRadius
            color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.16)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.45)

            RowLayout {
                id: breakRow
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font: Kirigami.Theme.smallFont
                    text: fullRoot.appletRoot.t(
                        "breakSuggestion",
                        Engine.formatDuration(fullRoot.appletRoot.lastSavedFocusSec, false),
                        Engine.formatDuration(fullRoot.appletRoot.suggestedBreakSec, false)
                    )
                }

                PlasmaComponents.Button {
                    icon.name: "media-playback-start"
                    text: Engine.formatDuration(fullRoot.appletRoot.suggestedBreakSec, false)
                    onClicked: fullRoot.appletRoot.beginEarnedBreak(fullRoot.appletRoot.suggestedBreakSec)
                }

                PlasmaComponents.ToolButton {
                    icon.name: "window-close"
                    PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("dismiss")
                    PlasmaComponents.ToolTip.visible: hovered
                    onClicked: fullRoot.appletRoot.dismissBreak()
                }
            }
        }

        // Main Content Switcher: Minimal Big-Number View vs Hub View
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: fullRoot.appletRoot.showHubView ? 1 : 0

            MinimalView {
                appletRoot: fullRoot.appletRoot
            }

            HubView {
                id: hubViewItem
                appletRoot: fullRoot.appletRoot
            }
        }
    }

    // Bottom-right interactive resize grip so the user can freely drag-resize the popup
    Item {
        id: resizeGrip
        width: 16
        height: 16
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        z: 10

        Canvas {
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.35);
                ctx.lineWidth = 1.4;
                ctx.beginPath();
                ctx.moveTo(width - 4, height - 11);
                ctx.lineTo(width - 11, height - 4);
                ctx.moveTo(width - 4, height - 7);
                ctx.lineTo(width - 7, height - 4);
                ctx.stroke();
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.SizeFDiagCursor
            property real startGlobalX: 0
            property real startGlobalY: 0
            property int startW: 0
            property int startH: 0

            onPressed: function(mouse) {
                var gp = mapToGlobal(mouse.x, mouse.y);
                startGlobalX = gp.x;
                startGlobalY = gp.y;
                startW = fullRoot.width;
                startH = fullRoot.height;
            }
            onPositionChanged: function(mouse) {
                if (!pressed) return;
                var gp = mapToGlobal(mouse.x, mouse.y);
                var nw = Math.max(Kirigami.Units.gridUnit * 14, Math.min(Kirigami.Units.gridUnit * 40, Math.round(startW + (gp.x - startGlobalX))));
                var nh = Math.max(Kirigami.Units.gridUnit * 12, Math.min(Kirigami.Units.gridUnit * 34, Math.round(startH + (gp.y - startGlobalY))));
                Plasmoid.configuration.customPopupWidth = nw;
                Plasmoid.configuration.customPopupHeight = nh;
            }
            onDoubleClicked: {
                Plasmoid.configuration.customPopupWidth = 0;
                Plasmoid.configuration.customPopupHeight = 0;
            }
        }
    }
}
