import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine

// Minimal big-number view (inspired by org.kde.plasma.timer popup + optional Fokus animated clock ring).
// Responsive font sizing so resizing or pinning the popup scales the countdown/stopwatch digits cleanly.
Item {
    id: minimalRoot

    required property var appletRoot

    readonly property bool showRing: Plasmoid.configuration.showClockAnimation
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

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        // Center clock / big digits area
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
                lineWidth: Math.max(6, Math.round(centerStage.dialSize * 0.045))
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
                    Layout.alignment: Qt.AlignHCenter
                    text: minimalRoot.appletRoot.statusBadgeText
                    font.weight: Font.Bold
                    font.letterSpacing: 1.2
                    font.pixelSize: Math.max(10, Math.round(Math.min(centerStage.width, centerStage.height) * 0.068))
                    color: minimalRoot.stateAccent
                }

                // Giant responsive time display (scroll wheel adjusts Timer when idle)
                PlasmaComponents.Label {
                    id: bigDigits
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: minimalRoot.appletRoot.displayTimeText
                    font.features: ({ "tnum": 1 })
                    font.weight: Font.Bold
                    font.pixelSize: {
                        var base = minimalRoot.showRing
                            ? centerStage.dialSize * 0.24
                            : Math.min(centerStage.width * 0.26, centerStage.height * 0.44);
                        var lenFactor = text.length > 5 ? 0.74 : 1.0;
                        return Math.max(24, Math.round(base * lenFactor));
                    }
                    color: minimalRoot.appletRoot.isNewRecord
                        ? Kirigami.Theme.positiveTextColor
                        : Kirigami.Theme.textColor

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

        // Horizontal progress bar (always shown when ring is hidden, or in stopwatch for linear record progress clarity)
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            height: 6
            radius: 3
            visible: !minimalRoot.showRing || minimalRoot.appletRoot.currentMode === "stopwatch"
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
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing

            // Primary Start / Pause / Resume / Finish button
            PlasmaComponents.Button {
                icon.name: minimalRoot.appletRoot.running
                    ? (minimalRoot.appletRoot.canPauseCurrent ? "media-playback-pause" : "document-save")
                    : "media-playback-start"
                text: minimalRoot.appletRoot.running
                    ? (minimalRoot.appletRoot.canPauseCurrent ? minimalRoot.appletRoot.t("pause") : minimalRoot.appletRoot.t("stopAndSave"))
                    : (minimalRoot.appletRoot.paused ? minimalRoot.appletRoot.t("resume") : minimalRoot.appletRoot.t("start"))
                onClicked: minimalRoot.appletRoot.togglePlayPauseOrStop()
            }

            // Finish & Save (or Skip Break) button when paused or running with pause enabled
            PlasmaComponents.Button {
                visible: (minimalRoot.appletRoot.running || minimalRoot.appletRoot.paused)
                         && (minimalRoot.appletRoot.canPauseCurrent || minimalRoot.appletRoot.inBreakPhase)
                icon.name: minimalRoot.appletRoot.inBreakPhase ? "media-skip-forward" : "document-save"
                text: minimalRoot.appletRoot.inBreakPhase
                    ? minimalRoot.appletRoot.t("skipBreak")
                    : minimalRoot.appletRoot.t("stopAndSave")
                onClicked: {
                    if (minimalRoot.appletRoot.inBreakPhase) {
                        minimalRoot.appletRoot.dismissBreak();
                    } else {
                        minimalRoot.appletRoot.stopAndSaveSession();
                    }
                }
            }

            // Reset button
            PlasmaComponents.ToolButton {
                visible: minimalRoot.appletRoot.running || minimalRoot.appletRoot.paused || minimalRoot.appletRoot.currentElapsedSec > 0
                icon.name: "edit-reset"
                 PlasmaComponents.ToolTip.text: minimalRoot.appletRoot.t("reset")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: minimalRoot.appletRoot.resetSessionWithoutSaving()
            }
        }
    }
}
