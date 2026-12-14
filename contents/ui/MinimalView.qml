import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine

// Minimal big-number & progress-bar view with user-configurable shrink rules, bar dimensions, and margins:
// - windowEdgeMargin: exact margin (px) between window borders and the time / progress bar.
// - windowTimeBarSpacing: exact vertical gap (px) between the time digits and the progress bar.
// - windowProgressBarWidthPercent & windowProgressBarThickness: length (%) and thickness (px) of the bar,
//   allocated with explicit Layout heights and clipped pill Canvas rendering so thick bars never cut off.
Item {
    id: minimalRoot

    required property var appletRoot

    readonly property int edgeMargin: Math.max(0, Math.min(48,
        Plasmoid.configuration.windowEdgeMargin !== undefined ? Plasmoid.configuration.windowEdgeMargin : 6))
    readonly property int timeBarSpacing: Math.max(0, Math.min(48,
        Plasmoid.configuration.windowTimeBarSpacing !== undefined ? Plasmoid.configuration.windowTimeBarSpacing : 6))

    readonly property int innerW: Math.max(16, width - edgeMargin * 2)
    readonly property int innerH: Math.max(12, height - edgeMargin * 2)

    readonly property bool isShrunkSmall: width < 175 || height < 135
    readonly property bool isShrunkMedium: width < 245 || height < 225

    readonly property bool showRing: Plasmoid.configuration.showClockAnimation && (
        (!isShrunkMedium && Math.min(innerW, innerH) >= 145)
        || (Plasmoid.configuration.keepRingOnShrink && Math.min(innerW, innerH) >= 56)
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
    readonly property int barConfiguredThickness: Math.max(2, Math.min(60, Plasmoid.configuration.windowProgressBarThickness || 6))

    // Reserve enough vertical space for digits/controls when visible, while allowing genuinely thick bars without clipping
    readonly property int controlsReserveH: wantControls ? 40 : 0
    readonly property int effectiveTimeBarGap: (wantLinearBar && (showTime || showRing || wantBadge))
        ? Math.min(timeBarSpacing, Math.max(0, innerH - controlsReserveH - 18))
        : 0
    readonly property int minTimeReserveH: barOnlyStage ? 0 : (showRing ? 70 : (showTime ? 16 : 0))
    readonly property int barEffectiveHeight: !wantLinearBar
        ? 0
        : (barOnlyStage
            ? Math.max(2, Math.min(barConfiguredThickness, innerH))
            : Math.max(2, Math.min(barConfiguredThickness, Math.max(2, innerH - controlsReserveH - effectiveTimeBarGap - minTimeReserveH))))

    readonly property int barEffectiveWidth: Math.max(16, Math.round(innerW * (barWidthPercent / 100.0)))

    readonly property int availableCenterH: Math.max(
        14,
        innerH - (wantLinearBar ? (barEffectiveHeight + effectiveTimeBarGap) : 0)
               - (wantControls ? (controlsRow.implicitHeight + 6) : 0)
    )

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

    Item {
        id: paddedBox
        anchors.fill: parent
        anchors.margins: minimalRoot.edgeMargin

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Top elastic spacer centers [Time + Gap + Bar] vertically while keeping exact timeBarSpacing between Time and Bar
            Item {
                visible: !minimalRoot.showRing
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            // Center clock / digits stage
            Item {
                id: centerStage
                visible: !minimalRoot.barOnlyStage && (minimalRoot.showTime || minimalRoot.showRing || minimalRoot.wantBadge)
                Layout.fillWidth: true
                Layout.fillHeight: minimalRoot.showRing
                Layout.preferredHeight: minimalRoot.showRing
                    ? minimalRoot.availableCenterH
                    : Math.min(minimalRoot.availableCenterH, digitsStack.implicitHeight)
                Layout.maximumHeight: minimalRoot.availableCenterH

                readonly property real dialSize: Math.min(width * 0.90, height * 0.96)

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
                    id: digitsStack
                    anchors.centerIn: parent
                    width: minimalRoot.showRing ? centerStage.dialSize * 0.78 : parent.width
                    spacing: minimalRoot.isShrunkSmall ? 0 : 2

                    PlasmaComponents.Label {
                        id: badgeLabel
                        visible: minimalRoot.wantBadge
                        Layout.alignment: Qt.AlignHCenter
                        text: minimalRoot.appletRoot.statusBadgeText
                        font.weight: Font.Bold
                        font.letterSpacing: 1.1
                        font.pixelSize: Math.max(9, Math.min(14, Math.round(Math.min(minimalRoot.innerW, minimalRoot.availableCenterH) * 0.08)))
                        color: minimalRoot.stateAccent
                    }

                    PlasmaComponents.Label {
                        id: bigDigits
                        visible: minimalRoot.showTime
                        Layout.fillWidth: true
                        readonly property int maxDigitsBoxH: Math.max(
                            14,
                            minimalRoot.availableCenterH
                                - (badgeLabel.visible ? badgeLabel.implicitHeight + 2 : 0)
                                - (subLabel.visible ? subLabel.implicitHeight + 2 : 0)
                        )
                        Layout.maximumHeight: maxDigitsBoxH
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
                                : Math.min(minimalRoot.innerW * (minimalRoot.isShrunkSmall ? 0.34 : 0.29),
                                           maxDigitsBoxH * 0.84);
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
                        id: subLabel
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

            // Exact user-configurable gap between Time and Progress Bar
            Item {
                visible: minimalRoot.effectiveTimeBarGap > 0
                Layout.fillWidth: true
                Layout.preferredHeight: minimalRoot.effectiveTimeBarGap
                Layout.minimumHeight: minimalRoot.effectiveTimeBarGap
                Layout.maximumHeight: minimalRoot.effectiveTimeBarGap
            }

            // Configurable Window Progress Bar rendered via clipped stadium/pill Canvas so thick bars never cut or distort
            Item {
                id: windowProgressItem
                visible: minimalRoot.wantLinearBar
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: minimalRoot.barEffectiveWidth
                Layout.minimumWidth: minimalRoot.barEffectiveWidth
                Layout.maximumWidth: minimalRoot.barEffectiveWidth
                Layout.preferredHeight: minimalRoot.barEffectiveHeight
                Layout.minimumHeight: minimalRoot.barEffectiveHeight
                Layout.maximumHeight: minimalRoot.barEffectiveHeight

                property real animProgress: Math.max(0.0, Math.min(1.0, minimalRoot.appletRoot.progressFraction))
                Behavior on animProgress {
                    NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                }

                onAnimProgressChanged: barCanvas.requestPaint()
                onWidthChanged: barCanvas.requestPaint()
                onHeightChanged: barCanvas.requestPaint()

                Connections {
                    target: minimalRoot
                    function onStateAccentChanged() { barCanvas.requestPaint(); }
                }

                Canvas {
                    id: barCanvas
                    anchors.fill: parent
                    antialiasing: true

                    readonly property color trackCol: Qt.alpha(Kirigami.Theme.textColor, 0.16)
                    onTrackColChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        var w = width;
                        var h = height;
                        if (w <= 0 || h <= 0) return;

                        var r = Math.min(h / 2, w / 2);

                        function pillPath(pw) {
                            var pr = Math.min(h / 2, pw / 2);
                            ctx.beginPath();
                            ctx.moveTo(pr, 0);
                            ctx.lineTo(pw - pr, 0);
                            ctx.arc(pw - pr, pr, pr, -Math.PI / 2, Math.PI / 2, false);
                            ctx.lineTo(pr, h);
                            ctx.arc(pr, pr, pr, Math.PI / 2, -Math.PI / 2, false);
                            ctx.closePath();
                        }

                        // Clip everything strictly inside outer pill contour
                        ctx.save();
                        pillPath(w);
                        ctx.fillStyle = trackCol;
                        ctx.fill();
                        ctx.clip();

                        var fillW = w * windowProgressItem.animProgress;
                        if (fillW > 0.5) {
                            ctx.fillStyle = minimalRoot.stateAccent;
                            if (fillW >= h) {
                                pillPath(fillW);
                                ctx.fill();
                            } else {
                                ctx.fillRect(0, 0, fillW, h);
                            }
                        }
                        ctx.restore();
                    }
                }
            }

            // Bottom elastic spacer
            Item {
                visible: !minimalRoot.showRing
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            // Small gap before action controls when controls are visible
            Item {
                visible: minimalRoot.wantControls
                Layout.fillWidth: true
                Layout.preferredHeight: 6
            }

            // Action Controls Row
            RowLayout {
                id: controlsRow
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
}
