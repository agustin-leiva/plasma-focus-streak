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
    // Hide top toolbar when Minimal view shrinks unless user opted to keep it
    readonly property bool hideToolbar: !isHub && (width < 210 || height < 180) && !Plasmoid.configuration.keepToolbarOnShrink
    readonly property bool numberOnlyStage: !isHub && (width < 175 || height < 135)
    clip: true

    property bool readyForResizeSave: false
    property bool switchingView: false
    property string pinToastIconName: "window-pin"

    function togglePinWithFeedback() {
        var nextPinned = !appletRoot.pinned;
        appletRoot.pinned = nextPinned;
        pinToastIconName = nextPinned ? "window-pin" : "window-unpin";
        pinToastAnim.restart();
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

    // Allow Minimal view to shrink down to a sleek bar-only or number-only strip (~60x26), while keeping Hub readable
    Layout.minimumWidth: isHub ? (Kirigami.Units.gridUnit * 17) : Math.round(Kirigami.Units.gridUnit * 3.5)
    Layout.minimumHeight: isHub ? (Kirigami.Units.gridUnit * 15) : Math.round(Kirigami.Units.gridUnit * 1.5)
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
            if (w < 45 || h < 20) return;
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

    // Momentary Pin / Unpin icon badge (triggered ONLY when pinning/unpinning via double-click)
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
                if (popupContextMenu.opened || popupContextMenu.visible || (Date.now() - popupContextMenu.lastClosedAtMs) < 180) {
                    popupContextMenu.close();
                    return;
                }
                popupContextMenu.x = mouse.x;
                popupContextMenu.y = mouse.y;
                popupContextMenu.open();
            }
        }
    }

    component PopupMenuRow: QQC2.ItemDelegate {
        id: rowItem
        property string iconName: ""
        property bool checkableRow: false
        property bool checkedRow: false
        signal activated()

        Layout.fillWidth: true
        visible: true
        implicitHeight: visible ? 30 : 0
        height: visible ? 30 : 0
        leftPadding: 8
        rightPadding: 14
        topPadding: 4
        bottomPadding: 4

        contentItem: RowLayout {
            spacing: 8

            Kirigami.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: rowItem.checkableRow
                    ? (rowItem.checkedRow ? "emblem-ok-symbolic" : (rowItem.iconName || ""))
                    : rowItem.iconName
                opacity: (rowItem.checkableRow && !rowItem.checkedRow && !rowItem.iconName) ? 0 : 1
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: rowItem.text
                elide: Text.ElideRight
                font: Kirigami.Theme.defaultFont
                color: Kirigami.Theme.textColor
            }
        }

        background: Rectangle {
            radius: 4
            color: rowItem.hovered
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
                : "transparent"
        }

        onClicked: {
            popupContextMenu.close();
            rowItem.activated();
        }
    }

    component PopupMenuDivider: Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 3
        Layout.bottomMargin: 3
        height: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
    }

    // Independent Wayland popup window with deterministic height cap + mouse-wheel / touchpad / scrollbar scrolling
    QQC2.Popup {
        id: popupContextMenu
        popupType: QQC2.Popup.Window
        modal: false
        focus: true
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
        padding: 6

        property double lastClosedAtMs: 0

        readonly property int maxMenuHeight: Math.max(220, Math.min(380, (Screen.desktopAvailableHeight || Screen.height || 768) - 140))
        width: Math.max(210, Math.min(320, menuColumn.implicitWidth + leftPadding + rightPadding + 16))
        height: Math.min(menuColumn.implicitHeight + topPadding + bottomPadding, maxMenuHeight)

        onAboutToShow: {
            menuFlick.contentY = 0;
        }

        onClosed: {
            lastClosedAtMs = Date.now();
        }

        background: Rectangle {
            radius: Kirigami.Units.cornerRadius
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.22)
        }

        contentItem: Flickable {
            id: menuFlick
            clip: true
            contentWidth: width
            contentHeight: menuColumn.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            // Second right-click directly over the open menu closes it cleanly
            MouseArea {
                anchors.fill: parent
                z: 99
                acceptedButtons: Qt.RightButton
                hoverEnabled: false
                onPressed: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        mouse.accepted = true;
                        popupContextMenu.close();
                    }
                }
            }

            QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                id: menuScrollBar
                policy: menuFlick.contentHeight > menuFlick.height
                    ? QQC2.ScrollBar.AlwaysOn
                    : QQC2.ScrollBar.AsNeeded
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                    var maxScroll = Math.max(0, menuFlick.contentHeight - menuFlick.height);
                    if (maxScroll <= 0) return;
                    var dy = event.pixelDelta.y !== 0
                        ? event.pixelDelta.y
                        : (event.angleDelta.y / 120.0) * 42;
                    menuFlick.contentY = Math.max(0, Math.min(maxScroll, menuFlick.contentY - dy));
                    event.accepted = true;
                }
            }

            ColumnLayout {
                id: menuColumn
                width: menuFlick.width - (menuFlick.contentHeight > menuFlick.height ? 10 : 0)
                spacing: 2

                // 1. Session controls (always accessible even when hidden in tiny Minimal mode)
                PopupMenuRow {
                    text: fullRoot.appletRoot.running
                        ? (fullRoot.appletRoot.canPauseCurrent ? fullRoot.appletRoot.t("pause") : fullRoot.appletRoot.t("stopAndSave"))
                        : (fullRoot.appletRoot.paused ? fullRoot.appletRoot.t("resume") : fullRoot.appletRoot.t("start"))
                    iconName: fullRoot.appletRoot.running
                        ? (fullRoot.appletRoot.canPauseCurrent ? "media-playback-pause" : "media-playback-stop")
                        : "media-playback-start"
                    onActivated: fullRoot.appletRoot.togglePlayPauseOrStop()
                }

                PopupMenuRow {
                    text: fullRoot.appletRoot.inBreakPhase ? fullRoot.appletRoot.t("skipBreak") : fullRoot.appletRoot.t("stopAndSave")
                    iconName: fullRoot.appletRoot.inBreakPhase ? "media-skip-forward" : "document-save"
                    visible: (fullRoot.appletRoot.running || fullRoot.appletRoot.paused)
                             && (fullRoot.appletRoot.canPauseCurrent || fullRoot.appletRoot.inBreakPhase)
                    onActivated: fullRoot.appletRoot.inBreakPhase
                        ? fullRoot.appletRoot.dismissBreak()
                        : fullRoot.appletRoot.stopAndSaveSession()
                }

                PopupMenuRow {
                    text: fullRoot.appletRoot.t("reset")
                    iconName: "edit-reset"
                    visible: fullRoot.appletRoot.running || fullRoot.appletRoot.paused || fullRoot.appletRoot.currentElapsedSec > 0
                    onActivated: fullRoot.appletRoot.resetSessionWithoutSaving()
                }

                PopupMenuDivider {}

                // 2. Window & view controls (only inside the popup/window menu, NOT on the panel bar menu)
                PopupMenuRow {
                    text: fullRoot.appletRoot.t("homeTooltip")
                    iconName: fullRoot.appletRoot.showHubView ? "chronometer" : "go-home"
                    onActivated: fullRoot.appletRoot.showHubView = !fullRoot.appletRoot.showHubView
                }

                PopupMenuRow {
                    text: Plasmoid.configuration.showClockAnimation
                        ? fullRoot.appletRoot.t("hideRingTooltip")
                        : fullRoot.appletRoot.t("showRingTooltip")
                    iconName: Plasmoid.configuration.showClockAnimation ? "view-hidden" : "view-visible"
                    checkableRow: true
                    checkedRow: Plasmoid.configuration.showClockAnimation
                    onActivated: Plasmoid.configuration.showClockAnimation = !Plasmoid.configuration.showClockAnimation
                }

                PopupMenuRow {
                    text: fullRoot.appletRoot.t("sizeTooltip", fullRoot.currentPresetName())
                    iconName: "transform-scale"
                    onActivated: fullRoot.cycleSizePreset()
                }

                PopupMenuRow {
                    text: fullRoot.appletRoot.t("pinTooltip")
                    iconName: "window-pin"
                    checkableRow: true
                    checkedRow: fullRoot.appletRoot.pinned
                    onActivated: fullRoot.appletRoot.pinned = !fullRoot.appletRoot.pinned
                }

                PopupMenuRow {
                    text: fullRoot.appletRoot.t("settingsTooltip")
                    iconName: "configure"
                    onActivated: Plasmoid.internalAction("configure").trigger()
                }

                PopupMenuDivider {}

                // 3. Same quick-start mode & preset items shown when right-clicking the panel bar element
                PopupMenuRow {
                    text: fullRoot.appletRoot.t("ctxStartStopwatch")
                    iconName: "chronometer"
                    onActivated: fullRoot.appletRoot.startStopwatch()
                }

                PopupMenuDivider {}

                Repeater {
                    model: fullRoot.appletRoot.timerPresets
                    delegate: PopupMenuRow {
                        required property int index
                        text: fullRoot.appletRoot.timerPresetText(index)
                        onActivated: fullRoot.appletRoot.startTimerPreset(fullRoot.appletRoot.timerPresets[index])
                    }
                }

                PopupMenuDivider {}

                Repeater {
                    model: fullRoot.appletRoot.pomodoroPresets
                    delegate: PopupMenuRow {
                        required property int index
                        text: fullRoot.appletRoot.pomodoroPresetText(index)
                        onActivated: fullRoot.appletRoot.startPomodoroPreset(
                            fullRoot.appletRoot.pomodoroPresets[index].focus,
                            fullRoot.appletRoot.pomodoroPresets[index].brk
                        )
                    }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: fullRoot.isHub ? Kirigami.Units.smallSpacing : 0
        spacing: fullRoot.isHub ? Kirigami.Units.smallSpacing : 0
        z: 2

        // Top Navigation Bar (auto-hides when Minimal window shrinks)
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
