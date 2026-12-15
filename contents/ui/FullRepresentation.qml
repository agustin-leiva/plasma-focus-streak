import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store

PlasmaExtras.Representation {
    id: fullRoot

    required property var appletRoot

    readonly property bool isHub: appletRoot.showHubView
    readonly property bool hideToolbar: !isHub && (width < 210 || height < 180) && !Plasmoid.configuration.keepToolbarOnShrink
    readonly property bool numberOnlyStage: !isHub && (width < 175 || height < 135)
    clip: true

    property bool readyForResizeSave: false
    property bool switchingView: false
    property int lastStableMinimalW: 0
    property int lastStableMinimalH: 0
    property double lastWindowMenuClosedMs: 0
    property string pinToastIconName: "window-pin"

    function togglePinWithFeedback() {
        var nextPinned = !appletRoot.pinned;
        appletRoot.pinned = nextPinned;
        pinToastIconName = nextPinned ? "window-pin" : "window-unpin";
        pinToastAnim.restart();
    }

    // Safely switches between Minimal and Hub while preserving even ultra-small Minimal dimensions
    function requestHubViewChange(nextHub) {
        if (nextHub === appletRoot.showHubView) return;
        switchingView = true;
        saveSizeTimer.stop();
        if (!appletRoot.showHubView && readyForResizeSave && (!appletRoot.inPanel || appletRoot.expanded)) {
            var curW = Math.round(fullRoot.width);
            var curH = Math.round(fullRoot.height);
            if (curW >= 16 && curH >= 10) {
                lastStableMinimalW = curW;
                lastStableMinimalH = curH;
                Plasmoid.configuration.minimalWidth = curW;
                Plasmoid.configuration.minimalHeight = curH;
            }
        } else if (appletRoot.showHubView && readyForResizeSave && (!appletRoot.inPanel || appletRoot.expanded)) {
            var curHW = Math.round(fullRoot.width);
            var curHH = Math.round(fullRoot.height);
            if (curHW >= Kirigami.Units.gridUnit * 17 && curHH >= Kirigami.Units.gridUnit * 15) {
                Plasmoid.configuration.hubWidth = curHW;
                Plasmoid.configuration.hubHeight = curHH;
            }
        }
        appletRoot.showHubView = nextHub;
    }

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
        return Kirigami.Units.gridUnit * 23;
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

    // Ultra-low Minimal floor (16x10 px!) so shrinking Minimal down to hide items always saves and restores cleanly
    Layout.minimumWidth: isHub ? (Kirigami.Units.gridUnit * 17) : 16
    Layout.minimumHeight: isHub ? (Kirigami.Units.gridUnit * 15) : 10
    Layout.preferredWidth: isHub ? targetHubW : targetMinimalW
    Layout.preferredHeight: isHub ? targetHubH : targetMinimalH

    readonly property var activeModeStats: Store.computeModeStats(
        appletRoot.historyArr,
        appletRoot.recordsObj,
        appletRoot.currentMode,
        appletRoot.streakRulesCfg,
        appletRoot.activeCatId !== "" ? appletRoot.activeCatId : "__all__",
        appletRoot.categoriesList
    )

    function ownsPopupWindow() {
        if (appletRoot.inPanel && !appletRoot.expanded) return false;
        var win = Window.window;
        if (!win) return false;
        var scrW = Screen.width || 1920;
        var scrH = Screen.height || 1080;
        return (win.width < scrW * 0.92 && win.height < scrH * 0.92);
    }

    function applyWindowResizePass() {
        var tw = isHub ? targetHubW : targetMinimalW;
        var th = isHub ? targetHubH : targetMinimalH;
        if (ownsPopupWindow()) {
            var win = Window.window;
            var padW = Math.max(0, win.width - fullRoot.width);
            var padH = Math.max(0, win.height - fullRoot.height);
            var minW = isHub ? (Kirigami.Units.gridUnit * 17) : 16;
            var minH = isHub ? (Kirigami.Units.gridUnit * 15) : 10;
            win.minimumWidth = minW + padW;
            win.minimumHeight = minH + padH;
            win.width = Math.max(minW, tw) + padW;
            win.height = Math.max(minH, th) + padH;
        }
    }

    function applyTargetWindowSize() {
        switchingView = true;
        saveSizeTimer.stop();
        applyWindowResizePass();
        // Second pass after HubView Loader unloads and AppletPopup C++ updates its minimumSize constraints
        postResizePassTimer.restart();
        switchGuardTimer.restart();
    }

    Component.onCompleted: {
        initTimer.start();
    }

    onIsHubChanged: {
        if (isHub && !switchingView && lastStableMinimalW >= 16 && lastStableMinimalH >= 10) {
            Plasmoid.configuration.minimalWidth = lastStableMinimalW;
            Plasmoid.configuration.minimalHeight = lastStableMinimalH;
        }
        applyTargetWindowSize();
    }

    Connections {
        target: fullRoot.appletRoot
        function onExpandedChanged() {
            if (fullRoot.appletRoot.expanded) {
                fullRoot.applyTargetWindowSize();
            }
        }
    }

    onWidthChanged: {
        if (readyForResizeSave && !switchingView && (!appletRoot.inPanel || appletRoot.expanded)) {
            if (!isHub && width >= 16 && height >= 10) {
                lastStableMinimalW = Math.round(width);
                lastStableMinimalH = Math.round(height);
            }
            saveSizeTimer.restart();
        }
    }

    onHeightChanged: {
        if (readyForResizeSave && !switchingView && (!appletRoot.inPanel || appletRoot.expanded)) {
            if (!isHub && width >= 16 && height >= 10) {
                lastStableMinimalW = Math.round(width);
                lastStableMinimalH = Math.round(height);
            }
            saveSizeTimer.restart();
        }
    }

    Timer {
        id: initTimer
        interval: 100
        repeat: false
        onTriggered: {
            fullRoot.applyTargetWindowSize();
            fullRoot.readyForResizeSave = true;
        }
    }

    Timer {
        id: postResizePassTimer
        interval: 55
        repeat: false
        onTriggered: {
            fullRoot.applyWindowResizePass();
        }
    }

    Timer {
        id: switchGuardTimer
        interval: 280
        repeat: false
        onTriggered: {
            fullRoot.applyWindowResizePass();
            fullRoot.switchingView = false;
        }
    }

    Timer {
        id: saveSizeTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (fullRoot.switchingView || !fullRoot.readyForResizeSave) return;
            if (fullRoot.appletRoot.inPanel && !fullRoot.appletRoot.expanded) return;
            if (!fullRoot.ownsPopupWindow()) return;
            var w = Math.round(fullRoot.width);
            var h = Math.round(fullRoot.height);
            if (w < 16 || h < 10) return;
            if (fullRoot.isHub) {
                if (w >= fullRoot.Layout.minimumWidth && h >= fullRoot.Layout.minimumHeight) {
                    Plasmoid.configuration.hubWidth = w;
                    Plasmoid.configuration.hubHeight = h;
                }
            } else {
                fullRoot.lastStableMinimalW = w;
                fullRoot.lastStableMinimalH = h;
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
            lastStableMinimalW = 0;
            lastStableMinimalH = 0;
            Plasmoid.configuration.minimalWidth = 0;
            Plasmoid.configuration.minimalHeight = 0;
            Plasmoid.configuration.minimalSizePreset = next;
        }
        Qt.callLater(applyTargetWindowSize);
    }

    // Double-click anywhere on non-button window area to Pin / Unpin with momentary icon feedback
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: false
        z: 0
        onDoubleClicked: {
            fullRoot.togglePinWithFeedback();
        }
    }

    Rectangle {
        id: pinToastBadge
        readonly property int badgeDim: Math.max(22, Math.min(52, Math.round(Math.min(fullRoot.width, fullRoot.height) * 0.65)))
        width: badgeDim
        height: badgeDim
        radius: Math.round(badgeDim / 2)
        anchors.centerIn: parent
        z: 50
        opacity: 0
        visible: opacity > 0.01
        scale: 0.85
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.88)
        border.width: 1
        border.color: Qt.alpha(
            fullRoot.appletRoot.pinned ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor,
            0.45
        )

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.58)
            height: width
            source: fullRoot.pinToastIconName
        }

        SequentialAnimation {
            id: pinToastAnim

            ParallelAnimation {
                NumberAnimation { target: pinToastBadge; property: "opacity"; from: 0.0; to: 0.96; duration: 110; easing.type: Easing.OutCubic }
                NumberAnimation { target: pinToastBadge; property: "scale"; from: 0.80; to: 1.0; duration: 130; easing.type: Easing.OutBack }
            }
            PauseAnimation { duration: 520 }
            ParallelAnimation {
                NumberAnimation { target: pinToastBadge; property: "opacity"; to: 0.0; duration: 220; easing.type: Easing.InQuad }
                NumberAnimation { target: pinToastBadge; property: "scale"; to: 0.88; duration: 220; easing.type: Easing.InQuad }
            }
        }
    }

    // Right-click handler inside the popup/window (opens native KDE QMenu; right-clicking again closes it)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        hoverEnabled: false
        z: 9
        onPressed: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                mouse.accepted = true;
                if (windowContextMenu.status === PlasmaExtras.Menu.Open
                    || windowContextMenu.status === PlasmaExtras.Menu.Opening
                    || (Date.now() - fullRoot.lastWindowMenuClosedMs) < 180) {
                    windowContextMenu.close();
                    return;
                }
                windowContextMenu.open(Math.round(mouse.x), Math.round(mouse.y));
            }
        }
    }

    // Reusable native QMenu submenu attached directly to a PlasmaCore.Action for exact row-height alignment
    component WindowCategorySubmenu: Item {
        id: wSubBind
        required property string targetMode
        required property string selectedCatId
        required property PlasmaCore.Action hostAction
        visible: false

        PlasmaExtras.Menu {
            id: wSubMenu
            visualParent: wSubBind.hostAction

            PlasmaExtras.MenuItem {
                text: fullRoot.appletRoot.t("uncategorized")
                checkable: true
                checked: wSubBind.selectedCatId === ""
                onClicked: fullRoot.appletRoot.selectModeCategory(wSubBind.targetMode, "")
            }

            PlasmaExtras.MenuItem {
                separator: true
                visible: fullRoot.appletRoot.categoriesList.length > 0
            }
        }

        Instantiator {
            model: fullRoot.appletRoot.categoriesList
            delegate: PlasmaExtras.MenuItem {
                required property var modelData
                text: modelData.name
                checkable: true
                checked: wSubBind.selectedCatId === modelData.id
                onClicked: fullRoot.appletRoot.selectModeCategory(wSubBind.targetMode, modelData.id)
            }
            onObjectAdded: function(index, object) {
                wSubMenu.addMenuItem(object);
            }
            onObjectRemoved: function(index, object) {
                wSubMenu.removeMenuItem(object);
            }
        }
    }

    PlasmaCore.Action {
        id: winSwCatAction
        text: "      " + fullRoot.appletRoot.t("categoryMenu", fullRoot.appletRoot.stopwatchCatName)
    }

    PlasmaCore.Action {
        id: winTimerCatAction
        text: fullRoot.appletRoot.t("modeTimer") + " — " + fullRoot.appletRoot.t("categoryMenu", fullRoot.appletRoot.timerCatName)
        icon.name: "tag"
    }

    PlasmaCore.Action {
        id: winPomoCatAction
        text: fullRoot.appletRoot.t("modePomodoro") + " — " + fullRoot.appletRoot.t("categoryMenu", fullRoot.appletRoot.pomodoroCatName)
        icon.name: "tag"
    }

    WindowCategorySubmenu {
        targetMode: "stopwatch"
        selectedCatId: fullRoot.appletRoot.stopwatchCatId
        hostAction: winSwCatAction
    }

    WindowCategorySubmenu {
        targetMode: "timer"
        selectedCatId: fullRoot.appletRoot.timerCatId
        hostAction: winTimerCatAction
    }

    WindowCategorySubmenu {
        targetMode: "pomodoro"
        selectedCatId: fullRoot.appletRoot.pomodoroCatId
        hostAction: winPomoCatAction
    }

    readonly property bool ctxShowWinHub: Plasmoid.configuration.ctxShowToggleHub !== false
    readonly property bool ctxShowWinRing: Plasmoid.configuration.ctxShowToggleRing !== false
    readonly property bool ctxShowWinSize: Plasmoid.configuration.ctxShowCycleSize !== false
    readonly property bool ctxShowWinPin: Plasmoid.configuration.ctxShowPin !== false
    readonly property bool ctxShowWinCfg: Plasmoid.configuration.ctxShowSettings !== false
    readonly property bool ctxHasWinBlock: ctxShowWinHub || ctxShowWinRing || ctxShowWinSize || ctxShowWinPin || ctxShowWinCfg

    // Native KDE QMenu for in-window right-click (scrollable, exact row-aligned cascading submenus)
    PlasmaExtras.Menu {
        id: windowContextMenu
        visualParent: fullRoot
        transientParent: fullRoot.Window.window

        onStatusChanged: {
            var isOpen = (status === PlasmaExtras.Menu.Open || status === PlasmaExtras.Menu.Opening);
            fullRoot.appletRoot.contextMenuOpen = isOpen;
            if (status === PlasmaExtras.Menu.Closed) {
                fullRoot.lastWindowMenuClosedMs = Date.now();
            }
        }

        // 1. Session controls
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.running
                ? (fullRoot.appletRoot.canPauseCurrent ? fullRoot.appletRoot.t("pause") : fullRoot.appletRoot.t("stopAndSave"))
                : (fullRoot.appletRoot.paused ? fullRoot.appletRoot.t("resume") : fullRoot.appletRoot.t("start"))
            icon: fullRoot.appletRoot.running
                ? (fullRoot.appletRoot.canPauseCurrent ? "media-playback-pause" : "media-playback-stop")
                : "media-playback-start"
            visible: fullRoot.appletRoot.ctxShowSession
            onClicked: fullRoot.appletRoot.togglePlayPauseOrStop()
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.inBreakPhase ? fullRoot.appletRoot.t("skipBreak") : fullRoot.appletRoot.t("stopAndSave")
            icon: fullRoot.appletRoot.inBreakPhase ? "media-skip-forward" : "document-save"
            visible: fullRoot.appletRoot.ctxShowSession
                     && (fullRoot.appletRoot.running || fullRoot.appletRoot.paused)
                     && (fullRoot.appletRoot.canPauseCurrent || fullRoot.appletRoot.inBreakPhase)
            onClicked: fullRoot.appletRoot.inBreakPhase
                ? fullRoot.appletRoot.dismissBreak()
                : fullRoot.appletRoot.stopAndSaveSession()
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.t("reset")
            icon: "edit-reset"
            visible: fullRoot.appletRoot.ctxShowSession
                     && (fullRoot.appletRoot.running || fullRoot.appletRoot.paused || fullRoot.appletRoot.currentElapsedSec > 0)
            onClicked: fullRoot.appletRoot.resetSessionWithoutSaving()
        }

        PlasmaExtras.MenuItem {
            separator: true
            visible: fullRoot.appletRoot.ctxShowSession
                     && (fullRoot.ctxHasWinBlock || fullRoot.appletRoot.ctxShowSw || fullRoot.appletRoot.ctxShowTm || fullRoot.appletRoot.ctxShowPm)
        }

        // 2. Window & view controls
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.t("homeTooltip")
            icon: fullRoot.appletRoot.showHubView ? "chronometer" : "go-home"
            visible: fullRoot.ctxShowWinHub
            onClicked: fullRoot.requestHubViewChange(!fullRoot.appletRoot.showHubView)
        }

        PlasmaExtras.MenuItem {
            text: Plasmoid.configuration.showClockAnimation
                ? fullRoot.appletRoot.t("hideRingTooltip")
                : fullRoot.appletRoot.t("showRingTooltip")
            icon: Plasmoid.configuration.showClockAnimation ? "view-hidden" : "view-visible"
            checkable: true
            checked: Plasmoid.configuration.showClockAnimation
            visible: fullRoot.ctxShowWinRing
            onClicked: Plasmoid.configuration.showClockAnimation = !Plasmoid.configuration.showClockAnimation
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.t("sizeTooltip", fullRoot.currentPresetName())
            icon: "transform-scale"
            visible: fullRoot.ctxShowWinSize
            onClicked: fullRoot.cycleSizePreset()
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.t("pinTooltip")
            icon: "window-pin"
            checkable: true
            checked: fullRoot.appletRoot.pinned
            visible: fullRoot.ctxShowWinPin
            onClicked: fullRoot.appletRoot.pinned = !fullRoot.appletRoot.pinned
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.t("settingsTooltip")
            icon: "configure"
            visible: fullRoot.ctxShowWinCfg
            onClicked: Plasmoid.internalAction("configure").trigger()
        }

        PlasmaExtras.MenuItem {
            separator: true
            visible: fullRoot.ctxHasWinBlock
                     && (fullRoot.appletRoot.ctxShowSw || fullRoot.appletRoot.ctxShowTm || fullRoot.appletRoot.ctxShowPm)
        }

        // 3. Stopwatch + indented Break + native Stopwatch Category submenu
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.t("ctxStartStopwatch")
            icon: "chronometer"
            visible: fullRoot.appletRoot.ctxShowSw
            onClicked: fullRoot.appletRoot.startStopwatch()
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.stopwatchMenuBreakText
            visible: fullRoot.appletRoot.ctxShowSw && fullRoot.appletRoot.stopwatchBreakEnabled
            enabled: fullRoot.appletRoot.stopwatchMenuBreakSec > 0
            onClicked: fullRoot.appletRoot.triggerStopwatchMenuBreak()
        }

        PlasmaExtras.MenuItem {
            action: winSwCatAction
            visible: fullRoot.appletRoot.ctxShowSw && fullRoot.appletRoot.ctxShowCat
        }

        PlasmaExtras.MenuItem {
            separator: true
            visible: fullRoot.appletRoot.ctxShowSw && (fullRoot.appletRoot.ctxShowTm || fullRoot.appletRoot.ctxShowPm)
        }

        // 4. Timer Category native submenu + Timer presets configured ONLY for that category (up to 12 slots)
        PlasmaExtras.MenuItem {
            action: winTimerCatAction
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.ctxShowCat
        }

        PlasmaExtras.MenuItem {
            text: "      " + fullRoot.appletRoot.t("noCategoryPresets")
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length === 0
            enabled: false
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(0)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 0
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[0])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(1)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 1
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[1])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(2)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 2
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[2])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(3)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 3
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[3])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(4)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 4
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[4])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(5)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 5
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[5])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(6)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 6
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[6])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(7)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 7
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[7])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(8)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 8
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[8])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(9)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 9
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[9])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(10)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 10
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[10])
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.timerPresetText(11)
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.timerPresets.length > 11
            onClicked: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[11])
        }

        PlasmaExtras.MenuItem {
            separator: true
            visible: fullRoot.appletRoot.ctxShowTm && fullRoot.appletRoot.ctxShowPm
        }

        // 5. Pomodoro Category native submenu + Pomodoro presets configured ONLY for that category (up to 12 slots)
        PlasmaExtras.MenuItem {
            action: winPomoCatAction
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.ctxShowCat
        }

        PlasmaExtras.MenuItem {
            text: "      " + fullRoot.appletRoot.t("noCategoryPresets")
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length === 0
            enabled: false
        }

        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(0)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 0
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[0].focus, fullRoot.appletRoot.pomodoroPresets[0].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(1)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 1
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[1].focus, fullRoot.appletRoot.pomodoroPresets[1].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(2)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 2
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[2].focus, fullRoot.appletRoot.pomodoroPresets[2].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(3)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 3
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[3].focus, fullRoot.appletRoot.pomodoroPresets[3].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(4)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 4
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[4].focus, fullRoot.appletRoot.pomodoroPresets[4].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(5)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 5
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[5].focus, fullRoot.appletRoot.pomodoroPresets[5].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(6)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 6
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[6].focus, fullRoot.appletRoot.pomodoroPresets[6].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(7)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 7
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[7].focus, fullRoot.appletRoot.pomodoroPresets[7].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(8)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 8
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[8].focus, fullRoot.appletRoot.pomodoroPresets[8].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(9)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 9
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[9].focus, fullRoot.appletRoot.pomodoroPresets[9].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(10)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 10
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[10].focus, fullRoot.appletRoot.pomodoroPresets[10].brk)
        }
        PlasmaExtras.MenuItem {
            text: fullRoot.appletRoot.pomodoroPresetText(11)
            visible: fullRoot.appletRoot.ctxShowPm && fullRoot.appletRoot.pomodoroPresets.length > 11
            onClicked: fullRoot.appletRoot.startPomodoroPreset(fullRoot.appletRoot.pomodoroPresets[11].focus, fullRoot.appletRoot.pomodoroPresets[11].brk)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: fullRoot.isHub ? Kirigami.Units.smallSpacing : 0
        spacing: fullRoot.isHub ? Kirigami.Units.smallSpacing : 0
        z: 2

        // Top Navigation Bar
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: fullRoot.isHub ? 0 : Kirigami.Units.smallSpacing
            Layout.leftMargin: fullRoot.isHub ? 0 : Kirigami.Units.smallSpacing
            Layout.rightMargin: fullRoot.isHub ? 0 : Kirigami.Units.smallSpacing
            visible: !fullRoot.hideToolbar
            spacing: 4

            PlasmaComponents.ToolButton {
                icon.name: fullRoot.appletRoot.showHubView ? "chronometer" : "go-home"
                checkable: true
                checked: fullRoot.appletRoot.showHubView
                PlasmaComponents.ToolTip.text: fullRoot.appletRoot.t("homeTooltip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: fullRoot.requestHubViewChange(!fullRoot.appletRoot.showHubView)
            }

            PlasmaComponents.ToolButton {
                text: "🔥 " + fullRoot.appletRoot.t("daysUnit", fullRoot.activeModeStats.currentStreak)
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                onClicked: {
                    if (Plasmoid.configuration.hubShowStreaks) {
                        Plasmoid.configuration.lastHubTabId = "streaks";
                    }
                    fullRoot.requestHubViewChange(true);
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
            Layout.leftMargin: fullRoot.isHub ? 0 : Kirigami.Units.smallSpacing
            Layout.rightMargin: fullRoot.isHub ? 0 : Kirigami.Units.smallSpacing
            Layout.topMargin: fullRoot.isHub ? 0 : 4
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

        // Decoupled View Host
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
                    onSwitchToMinimalRequested: fullRoot.requestHubViewChange(false)
                }
            }
        }
    }
}
