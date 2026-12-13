import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine

// Minimal big-number view with progressive responsive degradation:
// 1. Full size: ring + badge + big digits + subtitle + progress bar + buttons.
// 2. Medium-compact: ring & subtitle disappear first so buttons and digits never collide.
// 3. Small: badge disappears; only digits + progress bar + primary button(s) remain.
// 4. Number-only (< 175w or < 135h): buttons and progress bar disappear too, leaving ONLY
//    the centered time number scaling smoothly down with the window. All disappeared actions
//    remain accessible via right-click anywhere on the window.
Item {
    id: minimalRoot

    required property var appletRoot

    readonly property bool numberOnly: width < 175 || height < 135
    readonly property bool isCompact: width < 245 || height < 225
    readonly property bool showControls: !numberOnly
    readonly property bool showBadge: !numberOnly && height >= 165 && width >= 185
    readonly property bool showSubtitle: !isCompact && width >= 230 && height >= 215
    readonly property bool showRing: Plasmoid.configuration.showClockAnimation && !isCompact && centerStage.dialSize >= 145
    readonly property bool showLinearBar: !numberOnly && height >= 145 && (!showRing || appletRoot.currentMode === "stopwatch")

    readonly property color stateAccent: appletRoot.isNewRecord
        ? Kirigami.Theme.positiveTextColor
        : (appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.highlightColor)

    readonly property string subtitleText: {
        if (appletRoot.currentMode === "pomodoro") {
            var pFocus = Plasmoid.configuration.lastPomodoroFocusMinutes || 30;
            var pBrk = Plasmoid.configuration.lastPomodoroBreakMinutes || 5;
            return Engine.formatPomodoroPreset(pFocus, pBrk) + "  •  #" + appletRoot.pomodoroCycleCount;
        }
        if (appletRoot.currentMode === "stopwatch" && !appletRoot.inBreakPhase) {
            var meta = appletRoot.stopwatchMeta;
            var targetFormatted = Engine.formatDuration(meta.targetSec, false);
            if (meta.isNewRecord) {
                return appletRoot.t("recordBrokenSub", Engine.formatDuration(meta.deltaSec, false));
            }
            if (meta.isGoalReached) {
                return appletRoot.t("goalReachedSub", Engine.formatDuration(meta.deltaSec, false));
            }
            return meta.trackingRecord
                ? appletRoot.t("recordTargetLabel", targetFormatted)
                : appletRoot.t("goalTargetLabel", targetFormatted);
        }
        return appletRoot.t("modeTimer");
    }

    // Pure Number-Only stage: zero layout overhead, fills 100% of available box and scales cleanly
    PlasmaComponents.Label {
        id: soloDigits
        visible: minimalRoot.numberOnly
        anchors.fill: parent
        anchors.margins: 4
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: minimalRoot.appletRoot.displayTimeText
        font.features: ({ "tnum": 1 })
        font.weight: Font.Bold
        fontSizeMode: Text.Fit
        minimumPixelSize: 10
        font.pixelSize: {
            var lenFactor = text.length > 5 ? 0.68 : 1.0;
            return Math.max(12, Math.round(Math.min(width * 0.34, height * 0.72) * lenFactor));
        }
        color: minimalRoot.appletRoot.isNewRecord
            ? Kirigami.Theme.positiveTextColor
            : (minimalRoot.appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor)
        opacity: minimalRoot.appletRoot.paused ? 0.65 : 1.0

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: function(wheel) {
                if (!minimalRoot.appletRoot.running && !minimalRoot.appletRoot.paused && minimalRoot.appletRoot.currentMode === "timer") {
                    minimalRoot.appletRoot.adjustIdleTimerSeconds(wheel.angleDelta.y > 0 ? 60 : -60);
                }
            }
        }
    }

    // Standard / Compact stages
    ColumnLayout {
        visible: !minimalRoot.numberOnly
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        Item {
            id: centerStage
            Layout.fillWidth: true
            Layout.fillHeight: true

            readonly property real dialSize: Math.min(width * 0.88, height * 0.94)

            ClockRing {
                id: animatedRing
                visible: minimalRoot.showRing
                anchors.centerIn: parent
                width: centerStage.dialSize
                height: centerStage.dialSize
                lineWidth: Math.max(5, Math.round(centerStage.dialSize * 0.045))
                progress: minimalRoot.appletRoot.progressFraction
                running: minimalRoot.appletRoot.running
                isBreak: minimalRoot.appletRoot.inBreakPhase
                isNewRecord: minimalRoot.appletRoot.isNewRecord
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: minimalRoot.showRing ? centerStage.dialSize * 0.78 : parent.width * 0.94
                spacing: 2

                PlasmaComponents.Label {
                    visible: minimalRoot.showBadge
                    Layout.alignment: Qt.AlignHCenter
                    text: minimalRoot.appletRoot.statusBadgeText
                    font.weight: Font.Bold
                    font.letterSpacing: 1.1
                    font.pixelSize: Math.max(9, Math.min(14, Math.round(Math.min(centerStage.width, centerStage.height) * 0.068)))
                    color: minimalRoot.stateAccent
                }

                PlasmaComponents.Label {
                    id: bigDigits
                    Layout.fillWidth: true
                    Layout.maximumHeight: Math.max(24, centerStage.height * (minimalRoot.showBadge ? 0.58 : 0.85))
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: minimalRoot.appletRoot.displayTimeText
                    font.features: ({ "tnum": 1 })
                    font.weight: Font.Bold
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 12
                    font.pixelSize: {
                        var base = minimalRoot.showRing
                            ? centerStage.dialSize * 0.24
                            : Math.min(centerStage.width * 0.28, centerStage.height * 0.56);
                        var lenFactor = text.length > 5 ? 0.72 : 1.0;
                        return Math.max(16, Math.round(base * lenFactor));
                    }
                    color: minimalRoot.appletRoot.isNewRecord
                        ? Kirigami.Theme.positiveTextColor
                        : Kirigami.Theme.textColor
                    opacity: minimalRoot.appletRoot.paused ? 0.65 : 1.0

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        onWheel: function(wheel) {
                            if (!minimalRoot.appletRoot.running && !minimalRoot.appletRoot.paused && minimalRoot.appletRoot.currentMode === "timer") {
                                minimalRoot.appletRoot.adjustIdleTimerSeconds(wheel.angleDelta.y > 0 ? 60 : -60);
                            }
                        }
                    }
                }

                PlasmaComponents.Label {
                    visible: minimalRoot.showSubtitle
                    Layout.alignment: Qt.AlignHCenter
                    text: minimalRoot.subtitleText
                    font: Kirigami.Theme.smallFont
                    opacity: 0.75
                    color: minimalRoot.appletRoot.isNewRecord
                        ? Kirigami.Theme.positiveTextColor
                        : Kirigami.Theme.textColor
                }
            }
        }

        // Horizontal progress bar
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            height: 6
            radius: 3
            visible: minimalRoot.showLinearBar
            color: Qt.alpha(Kirigami.Theme.textColor, 0.14)

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * Math.max(0.0, Math.min(1.0, minimalRoot.appletRoot.progressFraction)))
                radius: parent.radius
                color: minimalRoot.stateAccent

                Behavior on width {
                    NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                }
            }
        }

        // Action Controls Row
        RowLayout {
            visible: minimalRoot.showControls
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Button {
                icon.name: minimalRoot.appletRoot.running
                    ? (minimalRoot.appletRoot.canPauseCurrent ? "media-playback-pause" : "document-save")
                    : "media-playback-start"
                text: minimalRoot.width < 220
                    ? ""
                    : (minimalRoot.appletRoot.running
                        ? (minimalRoot.appletRoot.canPauseCurrent ? minimalRoot.appletRoot.t("pause") : minimalRoot.appletRoot.t("stopAndSave"))
                        : (minimalRoot.appletRoot.paused ? minimalRoot.appletRoot.t("resume") : minimalRoot.appletRoot.t("start")))
                onClicked: minimalRoot.appletRoot.togglePlayPauseOrStop()
            }

            PlasmaComponents.Button {
                visible: (minimalRoot.appletRoot.running || minimalRoot.appletRoot.paused)
                         && (minimalRoot.appletRoot.canPauseCurrent || minimalRoot.appletRoot.inBreakPhase)
                icon.name: minimalRoot.appletRoot.inBreakPhase ? "media-skip-forward" : "document-save"
                text: minimalRoot.width < 260
                    ? ""
                    : (minimalRoot.appletRoot.inBreakPhase
                        ? minimalRoot.appletRoot.t("skipBreak")
                        : minimalRoot.appletRoot.t("stopAndSave"))
                onClicked: {
                    if (minimalRoot.appletRoot.inBreakPhase) {
                        minimalRoot.appletRoot.dismissBreak();
                    } else {
                        minimalRoot.appletRoot.stopAndSaveSession();
                    }
                }
            }

            PlasmaComponents.ToolButton {
                visible: (minimalRoot.appletRoot.running || minimalRoot.appletRoot.paused || minimalRoot.appletRoot.currentElapsedSec > 0)
                         && minimalRoot.width >= 195
                icon.name: "edit-reset"
                PlasmaComponents.ToolTip.text: minimalRoot.appletRoot.t("reset")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: minimalRoot.appletRoot.resetSessionWithoutSaving()
            }
        }
    }
}
