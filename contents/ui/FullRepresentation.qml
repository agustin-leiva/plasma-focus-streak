import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store

PlasmaExtras.Representation {
    id: fullRoot

    required property var appletRoot

    readonly property bool isHub: appletRoot.showHubView
    // Hide top toolbar when Minimal view shrinks so buttons disappear gracefully leaving only the number
    readonly property bool hideToolbar: !isHub && (width < 210 || height < 180)
    readonly property bool numberOnlyStage: !isHub && (width < 175 || height < 135)
    clip: true

    property bool readyForResizeSave: false
    property bool switchingView: false

    readonly property int minimalPresetW: {
        var p = Plasmoid.configuration.minimalSizePreset || Plasmoid.configuration.popupSizePreset || "normal";
        if (p === "compact") return Kirigami.Units.gridUnit * 11;
        if (p === "large") return Kirigami.Units.gridUnit * 22;
        return Kirigami.Units.gridUnit * 16;
    }

    readonly property int minimalPresetH: {
        var p = Plasmoid.configuration.minimalSizePreset || Plasmoid.configuration.popupSizePreset || "normal";
        if (p === "compact") return Kirigami.Units.gridUnit * 9;
        if (p === "large") return Kirigami.Units.gridUnit * 19;
        return Kirigami.Units.gridUnit * 14;
    }

    readonly property int hubPresetW: {
        var p = Plasmoid.configuration.hubSizePreset || Plasmoid.configuration.popupSizePreset || "normal";
        if (p === "compact") return Kirigami.Units.gridUnit * 19;
        if (p === "large") return Kirigami.Units.gridUnit * 27;
        return Kirigami.Units.gridUnit * 22;
    }

    readonly property int hubPresetH: {
        var p = Plasmoid.configuration.hubSizePreset || Plasmoid.configuration.popupSizePreset || "normal";
        if (p === "compact") return Kirigami.Units.gridUnit * 17;
        if (p === "large") return Kirigami.Units.gridUnit * 24;
        return Kirigami.Units.gridUnit * 20;
    }

    readonly property int targetMinimalW: Plasmoid.configuration.minimalWidth > 0 ? Plasmoid.configuration.minimalWidth : minimalPresetW
    readonly property int targetMinimalH: Plasmoid.configuration.minimalHeight > 0 ? Plasmoid.configuration.minimalHeight : minimalPresetH
    readonly property int targetHubW: Plasmoid.configuration.hubWidth > 0 ? Plasmoid.configuration.hubWidth : hubPresetW
    readonly property int targetHubH: Plasmoid.configuration.hubHeight > 0 ? Plasmoid.configuration.hubHeight : hubPresetH

    // Allow Minimal view to shrink all the way down to ~72x44 (just the number), while keeping Hub readable
    Layout.minimumWidth: isHub ? (Kirigami.Units.gridUnit * 17) : (Kirigami.Units.gridUnit * 4)
    Layout.minimumHeight: isHub ? (Kirigami.Units.gridUnit * 15) : Math.round(Kirigami.Units.gridUnit * 2.5)
    Layout.preferredWidth: isHub ? targetHubW : targetMinimalW
    Layout.preferredHeight: isHub ? targetHubH : targetMinimalH

    readonly property var activeModeStats: Store.computeModeStats(
        appletRoot.historyArr,
        appletRoot.recordsObj,
        appletRoot.currentMode,
        appletRoot.streakRulesCfg
    )

    // True when hosted inside its own popup dialog (clicked from panel bar) or standalone plasmawindowed window
    function ownsPopupWindow() {
        var win = Window.window;
        if (!win) return false;
        var scrW = Screen.width || 1920;
        var scrH = Screen.height || 1080;
        return (win.width < scrW * 0.92 || win.height < scrH * 0.92);
    }

    function applyTargetWindowSize() {
        switchingView = true;
        var tw = isHub ? targetHubW : targetMinimalW;
        var th = isHub ? targetHubH : targetMinimalH;
        if (ownsPopupWindow()) {
            var win = Window.window;
            var padW = Math.max(0, win.width - fullRoot.width);
            var padH = Math.max(0, win.height - fullRoot.height);
            win.minimumWidth = fullRoot.Layout.minimumWidth + padW;
            win.minimumHeight = fullRoot.Layout.minimumHeight + padH;
            win.width = tw + padW;
            win.height = th + padH;
        }
        switchGuardTimer.restart();
    }

    Component.onCompleted: {
        initTimer.start();
    }

    onIsHubChanged: {
        applyTargetWindowSize();
    }

    onWidthChanged: {
        if (readyForResizeSave && !switchingView) {
            saveSizeTimer.restart();
        }
    }

    onHeightChanged: {
        if (readyForResizeSave && !switchingView) {
            saveSizeTimer.restart();
        }
    }

    Timer {
        id: initTimer
        interval: 120
        repeat: false
        onTriggered: {
            fullRoot.applyTargetWindowSize();
            fullRoot.readyForResizeSave = true;
        }
    }

    Timer {
        id: switchGuardTimer
        interval: 180
        repeat: false
        onTriggered: {
            fullRoot.switchingView = false;
        }
    }

    Timer {
        id: saveSizeTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (fullRoot.switchingView || !fullRoot.readyForResizeSave) return;
            var w = Math.round(fullRoot.width);
            var h = Math.round(fullRoot.height);
            if (w < 50 || h < 35) return;
            if (fullRoot.isHub) {
                if (w >= fullRoot.Layout.minimumWidth && h >= fullRoot.Layout.minimumHeight) {
                    Plasmoid.configuration.hubWidth = w;
                    Plasmoid.configuration.hubHeight = h;
                }
            } else {
                Plasmoid.configuration.minimalWidth = w;
                Plasmoid.configuration.minimalHeight = h;
            }
        }
    }

    function currentPresetName() {
        return isHub
            ? (Plasmoid.configuration.hubSizePreset || "normal")
            : (Plasmoid.configuration.minimalSizePreset || "normal");
    }

    function cycleSizePreset() {
        var cur = currentPresetName();
        var next = (cur === "compact") ? "normal" : (cur === "normal" ? "large" : "compact");
        if (isHub) {
            Plasmoid.configuration.hubWidth = 0;
            Plasmoid.configuration.hubHeight = 0;
            Plasmoid.configuration.hubSizePreset = next;
        } else {
            Plasmoid.configuration.minimalWidth = 0;
            Plasmoid.configuration.minimalHeight = 0;
            Plasmoid.configuration.minimalSizePreset = next;
        }
        Qt.callLater(applyTargetWindowSize);
    }

    // Right-click handler inside the popup/window (intercepts press so Plasma does not show the bar's context menu,
    // while keeping left-clicks and scroll wheel completely untouched for inner controls).
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        hoverEnabled: false
        z: 9
        onPressed: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                mouse.accepted = true;
                popupContextMenu.popup(mouse.x, mouse.y);
            }
        }
    }

    QQC2.Menu {
        id: popupContextMenu

        // 1. Session controls (always accessible even when hidden in tiny Minimal mode)
        QQC2.MenuItem {
            text: fullRoot.appletRoot.running
                ? (fullRoot.appletRoot.canPauseCurrent ? fullRoot.appletRoot.t("pause") : fullRoot.appletRoot.t("stopAndSave"))
                : (fullRoot.appletRoot.paused ? fullRoot.appletRoot.t("resume") : fullRoot.appletRoot.t("start"))
            icon.name: fullRoot.appletRoot.running
                ? (fullRoot.appletRoot.canPauseCurrent ? "media-playback-pause" : "media-playback-stop")
                : "media-playback-start"
            onTriggered: fullRoot.appletRoot.togglePlayPauseOrStop()
        }

        QQC2.MenuItem {
            text: fullRoot.appletRoot.inBreakPhase ? fullRoot.appletRoot.t("skipBreak") : fullRoot.appletRoot.t("stopAndSave")
            icon.name: fullRoot.appletRoot.inBreakPhase ? "media-skip-forward" : "document-save"
            visible: (fullRoot.appletRoot.running || fullRoot.appletRoot.paused)
                     && (fullRoot.appletRoot.canPauseCurrent || fullRoot.appletRoot.inBreakPhase)
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.inBreakPhase
                ? fullRoot.appletRoot.dismissBreak()
                : fullRoot.appletRoot.stopAndSaveSession()
        }

        QQC2.MenuItem {
            text: fullRoot.appletRoot.t("reset")
            icon.name: "edit-reset"
            visible: fullRoot.appletRoot.running || fullRoot.appletRoot.paused || fullRoot.appletRoot.currentElapsedSec > 0
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.resetSessionWithoutSaving()
        }

        QQC2.MenuSeparator {}

        // 2. Window & view controls (only inside the popup/window menu, NOT on the panel bar menu)
        QQC2.MenuItem {
            text: fullRoot.appletRoot.t("homeTooltip")
            icon.name: fullRoot.appletRoot.showHubView ? "chronometer" : "go-home"
            onTriggered: fullRoot.appletRoot.showHubView = !fullRoot.appletRoot.showHubView
        }

        QQC2.MenuItem {
            text: Plasmoid.configuration.showClockAnimation
                ? fullRoot.appletRoot.t("hideRingTooltip")
                : fullRoot.appletRoot.t("showRingTooltip")
            icon.name: Plasmoid.configuration.showClockAnimation ? "view-hidden" : "view-visible"
            checkable: true
            checked: Plasmoid.configuration.showClockAnimation
            onTriggered: Plasmoid.configuration.showClockAnimation = !Plasmoid.configuration.showClockAnimation
        }

        QQC2.MenuItem {
            text: fullRoot.appletRoot.t("sizeTooltip", fullRoot.currentPresetName())
            icon.name: "transform-scale"
            onTriggered: fullRoot.cycleSizePreset()
        }

        QQC2.MenuItem {
            text: fullRoot.appletRoot.t("pinTooltip")
            icon.name: "window-pin"
            checkable: true
            checked: fullRoot.appletRoot.pinned
            onTriggered: fullRoot.appletRoot.pinned = !fullRoot.appletRoot.pinned
        }

        QQC2.MenuItem {
            text: fullRoot.appletRoot.t("settingsTooltip")
            icon.name: "configure"
            onTriggered: Plasmoid.internalAction("configure").trigger()
        }

        QQC2.MenuSeparator {}

        // 3. Same quick-start mode & preset items shown when right-clicking the panel bar element
        QQC2.MenuItem {
            text: "⚡  " + fullRoot.appletRoot.t("ctxStartStopwatch")
            icon.name: "chronometer"
            onTriggered: fullRoot.appletRoot.startStopwatch()
        }

        QQC2.MenuSeparator {}

        QQC2.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(0)
            visible: fullRoot.appletRoot.timerPresets.length > 0
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[0])
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(1)
            visible: fullRoot.appletRoot.timerPresets.length > 1
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[1])
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(2)
            visible: fullRoot.appletRoot.timerPresets.length > 2
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[2])
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(3)
            visible: fullRoot.appletRoot.timerPresets.length > 3
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[3])
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(4)
            visible: fullRoot.appletRoot.timerPresets.length > 4
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[4])
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(5)
            visible: fullRoot.appletRoot.timerPresets.length > 5
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[5])
        }

        QQC2.MenuSeparator {}

        QQC2.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(0)
            visible: fullRoot.appletRoot.pomodoroPresets.length > 0
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[0].focus, fullRoot.appletRoot.pomodoroPresets[0].brk)
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(1)
            visible: fullRoot.appletRoot.pomodoroPresets.length > 1
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[1].focus, fullRoot.appletRoot.pomodoroPresets[1].brk)
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(2)
            visible: fullRoot.appletRoot.pomodoroPresets.length > 2
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[2].focus, fullRoot.appletRoot.pomodoroPresets[2].brk)
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(3)
            visible: fullRoot.appletRoot.pomodoroPresets.length > 3
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[3].focus, fullRoot.appletRoot.pomodoroPresets[3].brk)
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(4)
            visible: fullRoot.appletRoot.pomodoroPresets.length > 4
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[4].focus, fullRoot.appletRoot.pomodoroPresets[4].brk)
        }
        QQC2.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(5)
            visible: fullRoot.appletRoot.pomodoroPresets.length > 5
            height: visible ? implicitHeight : 0
            onTriggered: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[5].focus, fullRoot.appletRoot.pomodoroPresets[5].brk)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: fullRoot.numberOnlyStage ? 2 : (fullRoot.hideToolbar ? 4 : Kirigami.Units.smallSpacing)
        spacing: fullRoot.hideToolbar ? 2 : Kirigami.Units.smallSpacing
        z: 2

        // Top Navigation Bar (auto-hides when Minimal window shrinks)
        RowLayout {
            Layout.fillWidth: true
            visible: !fullRoot.hideToolbar
            spacing: 4

            PlasmaComponents.ToolButton {
                icon.name: fullRoot.appletRoot.showHubView ? "chronometer" : "go-home"
                checkable: true
                checked: fullRoot.appletRoot.showHubView
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("homeTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: fullRoot.appletRoot.showHubView = !fullRoot.appletRoot.showHubView
            }

            PlasmaComponents.ToolButton {
                text: "🔥 " + fullRoot.appletRoot.t("daysUnit", fullRoot.activeModeStats.currentStreak)
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                onClicked: {
                    fullRoot.appletRoot.activeHubTab = 3;
                    fullRoot.appletRoot.showHubView = true;
                }
            }

            Item { Layout.fillWidth: true }

            PlasmaComponents.ToolButton {
                visible: !fullRoot.appletRoot.showHubView
                icon.name: Plasmoid.configuration.showClockAnimation ? "view-visible" : "view-hidden"
                PlasmaComponents.ToolTip.text: Plasmoid.configuration.showClockAnimation
                    ? fullRoot.appletRoot.t("hideRingTooltip")
                    : fullRoot.appletRoot.t("showRingTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: Plasmoid.configuration.showClockAnimation = !Plasmoid.configuration.showClockAnimation
            }

            PlasmaComponents.ToolButton {
                icon.name: "transform-scale"
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("sizeTooltip", fullRoot.currentPresetName())
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: fullRoot.cycleSizePreset()
            }

            PlasmaComponents.ToolButton {
                icon.name: "window-pin"
                checkable: true
                checked: fullRoot.appletRoot.pinned
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("pinTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onToggled: fullRoot.appletRoot.pinned = checked
            }

            PlasmaComponents.ToolButton {
                icon.name: "configure"
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("settingsTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: Plasmoid.internalAction("configure").trigger()
            }
        }

        // Dismissible Earned Break Banner
        Rectangle {
            Layout.fillWidth: true
            visible: fullRoot.appletRoot.breakSuggestionVisible && !fullRoot.hideToolbar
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

        // Decoupled View Host (avoids StackLayout coupling MinimalView's minimum/implicit size to HubView!)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            MinimalView {
                anchors.fill: parent
                visible: !fullRoot.isHub
                appletRoot: fullRoot.appletRoot
            }

            Loader {
                anchors.fill: parent
                active: fullRoot.isHub
                visible: fullRoot.isHub
                sourceComponent: HubView {
                    appletRoot: fullRoot.appletRoot
                }
            }
        }
    }

    // Bottom-right interactive resize grip (saves separate size for Minimal vs Hub!)
    Item {
        id: resizeGrip
        width: 14
        height: 14
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        z: 10

        Canvas {
            anchors.fill: parent
            visible: !fullRoot.numberOnlyStage
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.35);
                ctx.lineWidth = 1.4;
                ctx.beginPath();
                ctx.moveTo(width - 3, height - 10);
                ctx.lineTo(width - 10, height - 3);
                ctx.moveTo(width - 3, height - 6);
                ctx.lineTo(width - 6, height - 3);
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
                var minW = fullRoot.Layout.minimumWidth;
                var minH = fullRoot.Layout.minimumHeight;
                var nw = Math.max(minW, Math.min(Kirigami.Units.gridUnit * 40, Math.round(startW + (gp.x - startGlobalX))));
                var nh = Math.max(minH, Math.min(Kirigami.Units.gridUnit * 34, Math.round(startH + (gp.y - startGlobalY))));
                if (fullRoot.isHub) {
                    Plasmoid.configuration.hubWidth = nw;
                    Plasmoid.configuration.hubHeight = nh;
                } else {
                    Plasmoid.configuration.minimalWidth = nw;
                    Plasmoid.configuration.minimalHeight = nh;
                }
                if (fullRoot.ownsPopupWindow()) {
                    var win = Window.window;
                    var padW = Math.max(0, win.width - fullRoot.width);
                    var padH = Math.max(0, win.height - fullRoot.height);
                    win.width = nw + padW;
                    win.height = nh + padH;
                }
            }
            onDoubleClicked: {
                if (fullRoot.isHub) {
                    Plasmoid.configuration.hubWidth = 0;
                    Plasmoid.configuration.hubHeight = 0;
                } else {
                    Plasmoid.configuration.minimalWidth = 0;
                    Plasmoid.configuration.minimalHeight = 0;
                }
                Qt.callLater(fullRoot.applyTargetWindowSize);
            }
        }
    }
}
