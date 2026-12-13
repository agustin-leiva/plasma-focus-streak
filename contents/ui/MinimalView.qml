import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine

// Minimal big-number & progress-bar view with user-configurable shrink rules:
// By default for general users, shrinking hides everything except the time digits.
// Users can freely choose what stays visible when shrunk (e.g., Time + Progress Bar,
// or ONLY Progress Bar by unchecking Time, or keeping buttons/ring/badge),
// and customize the window progress bar's length (% width) and thickness (px).
Item {
    id: minimalRoot

    required property var appletRoot

    readonly property bool isShrunkSmall: width < 175 || height < 135
    readonly property bool isShrunkMedium: width < 245 || height < 225

    readonly property bool showRing: Plasmoid.configuration.showClockAnimation && (
        (!isShrunkMedium && centerStage.dialSize >= 145)
        || (Plasmoid.configuration.keepRingOnShrink && centerStage.dialSize >= 56)
    )

    readonly property bool wantBadge: (!isShrunkSmall && height >= 165 && width >= 185)
        || Plasmoid.configuration.keepBadgeOnShrink
    readonly property bool wantSubtitle: !isShrunkMedium && width >= 230 && height >= 215
    readonly property bool wantControls: !isShrunkSmall || Plasmoid.configuration.keepButtonsOnShrink
    readonly property bool wantLinearBar: isShrunkSmall
        ? Plasmoid.configuration.keepProgressBarOnShrink
        : (!showRing || appletRoot.currentMode === "stopwatch" || Plasmoid.configuration.keepProgressBarOnShrink)
    readonly property bool wantTime: !isShrunkSmall || Plasmoid.configuration.keepTimeOnShrink

    // Safety fallback: never leave the window 100% blank if user unchecked every keep-* option
    readonly property bool showTime: wantTime || (!wantLinearBar && !showRing && !wantControls && !wantBadge)
    readonly property bool barOnlyStage: !showTime && wantLinearBar && !showRing && !wantControls && !wantBadge

    readonly property int barWidthPercent: Math.max(20, Math.min(100, Plasmoid.configuration.windowProgressBarWidthPercent || 88))
    readonly property int barConfiguredThickness: Math.max(2, Math.min(36, Plasmoid.configuration.windowProgressBarThickness || 6))
    readonly property int barEffectiveHeight: barOnlyStage
        ? Math.max(2, Math.min(barConfiguredThickness, Math.max(4, height - 4)))
        : Math.max(2, Math.min(barConfiguredThickness, Math.max(3, Math.round(height * 0.28))))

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
        spacing: minimalRoot.isShrunkSmall ? 3 : Kirigami.Units.smallSpacing

        // Top spacer when rendering Progress-Bar-Only mode so the bar sits dead-center vertically
        Item {
            visible: minimalRoot.barOnlyStage
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        // Center clock / digits stage (hidden cleanly when user chooses Progress-Bar-Only on shrink!)
        Item {
            id: centerStage
            visible: !minimalRoot.barOnlyStage && (minimalRoot.showTime || minimalRoot.showRing || minimalRoot.wantBadge)
            Layout.fillWidth: true
            Layout.fillHeight: true

            readonly property real dialSize: Math.min(width * 0.88, height * 0.94)

            ClockRing {
                id: animatedRing
                visible: minimalRoot.showRing
                anchors.centerIn: parent
                width: centerStage.dialSize
                height: centerStage.dialSize
                lineWidth: Math.max(4, Math.round(centerStage.dialSize * 0.045))
                progress: minimalRoot.appletRoot.progressFraction
                running: minimalRoot.appletRoot.running
                isBreak: minimalRoot.appletRoot.inBreakPhase
                isNewRecord: minimalRoot.appletRoot.isNewRecord
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: minimalRoot.showRing ? centerStage.dialSize * 0.78 : parent.width * 0.96
                height: minimalRoot.isShrunkSmall ? parent.height : implicitHeight
                spacing: minimalRoot.isShrunkSmall ? 0 : 2

                PlasmaComponents.Label {
                    visible: minimalRoot.wantBadge
                    Layout.alignment: Qt.AlignHCenter
                    text: minimalRoot.appletRoot.statusBadgeText
                    font.weight: Font.Bold
                    font.letterSpacing: 1.1
                    font.pixelSize: Math.max(9, Math.min(14, Math.round(Math.min(centerStage.width, centerStage.height) * 0.068)))
                    color: minimalRoot.stateAccent
                }

                PlasmaComponents.Label {
                    id: bigDigits
                    visible: minimalRoot.showTime
                    Layout.fillWidth: true
                    Layout.fillHeight: minimalRoot.isShrunkSmall
                    Layout.maximumHeight: minimalRoot.isShrunkSmall
                        ? centerStage.height
                        : Math.max(20, centerStage.height * (minimalRoot.wantBadge ? 0.58 : 0.88))
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: minimalRoot.appletRoot.displayTimeText
                    font.features: ({ "tnum": 1 })
                    font.weight: Font.Bold
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 10
                    font.pixelSize: {
                        var base = minimalRoot.showRing
                            ? centerStage.dialSize * 0.24
                            : Math.min(centerStage.width * (minimalRoot.isShrunkSmall ? 0.33 : 0.28),
                                       centerStage.height * (minimalRoot.isShrunkSmall ? 0.76 : 0.56));
                        var lenFactor = text.length > 5 ? 0.70 : 1.0;
                        return Math.max(12, Math.round(base * lenFactor));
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

                PlasmaComponents.Label {
                    visible: minimalRoot.wantSubtitle && minimalRoot.showTime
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

        // Configurable Window Progress Bar (customizable length % and thickness px!)
        Rectangle {
            id: windowProgressTrack
            visible: minimalRoot.wantLinearBar
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.max(20, Math.round(minimalRoot.width * (minimalRoot.barWidthPercent / 100.0)))
            height: minimalRoot.barEffectiveHeight
            radius: Math.round(height / 2)
            color: Qt.alpha(Kirigami.Theme.textColor, 0.16)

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

        // Bottom spacer when rendering Progress-Bar-Only mode
        Item {
            visible: minimalRoot.barOnlyStage
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        // Action Controls Row
        RowLayout {
            visible: minimalRoot.wantControls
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
