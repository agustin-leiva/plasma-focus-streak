import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine

// Minimal big-number & progress-bar view:
// - Automatically hides the linear progress bar whenever the Clock Ring is visible (ring IS the progress bar).
// - Supports bar position (below / centered behind time / above), length (%), thickness (px), opacity (%),
//   custom bar/time colors, time font scale (%), bold toggle, edge margin, and time-to-bar spacing.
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

    // When the Clock Ring is active, never show the redundant linear bar
    readonly property bool wantLinearBar: !showRing && (
        isShrunkSmall ? Plasmoid.configuration.keepProgressBarOnShrink : true
    )
    readonly property bool wantTime: !isShrunkSmall || Plasmoid.configuration.keepTimeOnShrink

    // Safety fallback: never leave the window 100% blank if user unchecked every keep-* option
    readonly property bool showTime: wantTime || (!wantLinearBar && !showRing && !wantControls && !wantBadge)
    readonly property bool barOnlyStage: !showTime && wantLinearBar && !showRing && !wantControls && !wantBadge

    readonly property string barPos: Plasmoid.configuration.windowBarPosition || "bottom" // "bottom" | "center" | "top"
    readonly property bool barBehindTime: wantLinearBar && !barOnlyStage && barPos === "center"
    readonly property bool barAboveTime: wantLinearBar && !barOnlyStage && barPos === "top"
    readonly property bool barBelowTime: wantLinearBar && (barOnlyStage || barPos === "bottom")

    readonly property int barWidthPercent: Math.max(20, Math.min(100, Plasmoid.configuration.windowProgressBarWidthPercent || 88))
    readonly property int barConfiguredThickness: Math.max(2, Math.min(60, Plasmoid.configuration.windowProgressBarThickness || 6))
    readonly property real barOpacityVal: Math.max(0.10, Math.min(1.0, (Plasmoid.configuration.windowBarOpacity || 100) / 100.0))
    readonly property int timeScalePct: Math.max(60, Math.min(160, Plasmoid.configuration.windowTimeFontScale || 100))
    readonly property bool timeBoldCfg: Plasmoid.configuration.windowTimeBold !== undefined ? Plasmoid.configuration.windowTimeBold : true

    readonly property int controlsReserveH: wantControls ? 40 : 0
    readonly property int effectiveTimeBarGap: (wantLinearBar && !barBehindTime && !barOnlyStage && (showTime || wantBadge))
        ? Math.min(timeBarSpacing, Math.max(0, innerH - controlsReserveH - 18))
        : 0
    readonly property int minTimeReserveH: (barOnlyStage || barBehindTime) ? 0 : (showTime ? 16 : 0)
    readonly property int barEffectiveHeight: !wantLinearBar
        ? 0
        : ((barOnlyStage || barBehindTime)
            ? Math.max(2, Math.min(barConfiguredThickness, Math.max(2, innerH - controlsReserveH)))
            : Math.max(2, Math.min(barConfiguredThickness, Math.max(2, innerH - controlsReserveH - effectiveTimeBarGap - minTimeReserveH))))

    readonly property int barEffectiveWidth: Math.max(16, Math.round(innerW * (barWidthPercent / 100.0)))

    readonly property int availableCenterH: Math.max(
        14,
        innerH - ((wantLinearBar && !barBehindTime) ? (barEffectiveHeight + effectiveTimeBarGap) : 0)
               - (wantControls ? (controlsRow.implicitHeight + 6) : 0)
    )

    readonly property color themeAccent: appletRoot.isNewRecord
        ? Kirigami.Theme.positiveTextColor
        : (appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.highlightColor)

    readonly property color barFillColor: (Plasmoid.configuration.windowBarColor && Plasmoid.configuration.windowBarColor.length > 0 && !appletRoot.isNewRecord && !appletRoot.inBreakPhase)
        ? Plasmoid.configuration.windowBarColor
        : themeAccent

    readonly property color timeDisplayColor: (Plasmoid.configuration.windowTimeColor && Plasmoid.configuration.windowTimeColor.length > 0 && !appletRoot.isNewRecord)
        ? Plasmoid.configuration.windowTimeColor
        : (appletRoot.isNewRecord
            ? Kirigami.Theme.positiveTextColor
            : (appletRoot.inBreakPhase ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor))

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

    component PillBarCanvas: Item {
        id: pillItem
        property real animProgress: Math.max(0.0, Math.min(1.0, minimalRoot.appletRoot.progressFraction))
        Behavior on animProgress {
            NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
        }
        opacity: minimalRoot.barOpacityVal

        onAnimProgressChanged: pCanvas.requestPaint()
        onWidthChanged: pCanvas.requestPaint()
        onHeightChanged: pCanvas.requestPaint()

        Connections {
            target: minimalRoot
            function onBarFillColorChanged() { pCanvas.requestPaint(); }
        }

        Canvas {
            id: pCanvas
            anchors.fill: parent
            antialiasing: true
            readonly property color trackCol: Qt.alpha(Kirigami.Theme.textColor, 0.18)
            onTrackColChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var w = width;
                var h = height;
                if (w <= 0 || h <= 0) return;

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

                ctx.save();
                pillPath(w);
                ctx.fillStyle = trackCol;
                ctx.fill();
                ctx.clip();

                var fillW = w * pillItem.animProgress;
                if (fillW > 0.5) {
                    ctx.fillStyle = minimalRoot.barFillColor;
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

    Item {
        id: paddedBox
        anchors.fill: parent
        anchors.margins: minimalRoot.edgeMargin

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Top elastic spacer
            Item {
                visible: !minimalRoot.showRing
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            // Progress bar ABOVE time (when windowBarPosition === "top")
            PillBarCanvas {
                visible: minimalRoot.barAboveTime
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: minimalRoot.barEffectiveWidth
                Layout.minimumWidth: minimalRoot.barEffectiveWidth
                Layout.maximumWidth: minimalRoot.barEffectiveWidth
                Layout.preferredHeight: minimalRoot.barEffectiveHeight
                Layout.minimumHeight: minimalRoot.barEffectiveHeight
                Layout.maximumHeight: minimalRoot.barEffectiveHeight
            }

            Item {
                visible: minimalRoot.barAboveTime && minimalRoot.effectiveTimeBarGap > 0
                Layout.fillWidth: true
                Layout.preferredHeight: minimalRoot.effectiveTimeBarGap
                Layout.minimumHeight: minimalRoot.effectiveTimeBarGap
                Layout.maximumHeight: minimalRoot.effectiveTimeBarGap
            }

            // Center clock / digits stage (also hosts the centered-behind bar when windowBarPosition === "center")
            Item {
                id: centerStage
                visible: !minimalRoot.barOnlyStage && (minimalRoot.showTime || minimalRoot.showRing || minimalRoot.wantBadge)
                Layout.fillWidth: true
                Layout.fillHeight: minimalRoot.showRing
                Layout.preferredHeight: minimalRoot.showRing
                    ? minimalRoot.availableCenterH
                    : Math.min(minimalRoot.availableCenterH, Math.max(digitsStack.implicitHeight, minimalRoot.barBehindTime ? minimalRoot.barEffectiveHeight : 0))
                Layout.maximumHeight: minimalRoot.availableCenterH

                readonly property real dialSize: Math.min(width * 0.90, height * 0.96)

                // Centered progress bar BEHIND time digits
                PillBarCanvas {
                    visible: minimalRoot.barBehindTime
                    z: 0
                    anchors.centerIn: parent
                    width: minimalRoot.barEffectiveWidth
                    height: minimalRoot.barEffectiveHeight
                }

                ClockRing {
                    id: animatedRing
                    visible: minimalRoot.showRing
                    z: 1
                    anchors.centerIn: parent
                    width: centerStage.dialSize
                    height: centerStage.dialSize
                    lineWidth: Math.max(4, Math.round(centerStage.dialSize * 0.045))
                    progress: minimalRoot.appletRoot.progressFraction
                    running: minimalRoot.appletRoot.running
                    isBreak: minimalRoot.appletRoot.inBreakPhase
                    isNewRecord: minimalRoot.appletRoot.isNewRecord
                    accentColor: minimalRoot.barFillColor
                }

                ColumnLayout {
                    id: digitsStack
                    z: 2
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
                        color: minimalRoot.barFillColor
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
                        font.weight: minimalRoot.timeBoldCfg ? Font.Bold : Font.Normal
                        fontSizeMode: Text.Fit
                        minimumPixelSize: 10
                        font.pixelSize: {
                            var base = minimalRoot.showRing
                                ? centerStage.dialSize * 0.24
                                : Math.min(minimalRoot.innerW * (minimalRoot.isShrunkSmall ? 0.34 : 0.29),
                                           maxDigitsBoxH * 0.84);
                            var lenFactor = text.length > 5 ? 0.70 : 1.0;
                            var scaled = base * lenFactor * (minimalRoot.timeScalePct / 100.0);
                            return Math.max(12, Math.round(scaled));
                        }
                        color: minimalRoot.timeDisplayColor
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

            // Gap before bottom bar
            Item {
                visible: minimalRoot.barBelowTime && !minimalRoot.barOnlyStage && minimalRoot.effectiveTimeBarGap > 0
                Layout.fillWidth: true
                Layout.preferredHeight: minimalRoot.effectiveTimeBarGap
                Layout.minimumHeight: minimalRoot.effectiveTimeBarGap
                Layout.maximumHeight: minimalRoot.effectiveTimeBarGap
            }

            // Progress bar BELOW time (default, or sole item in barOnlyStage)
            PillBarCanvas {
                visible: minimalRoot.barBelowTime
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: minimalRoot.barEffectiveWidth
                Layout.minimumWidth: minimalRoot.barEffectiveWidth
                Layout.maximumWidth: minimalRoot.barEffectiveWidth
                Layout.preferredHeight: minimalRoot.barEffectiveHeight
                Layout.minimumHeight: minimalRoot.barEffectiveHeight
                Layout.maximumHeight: minimalRoot.barEffectiveHeight
            }

            // Bottom elastic spacer
            Item {
                visible: !minimalRoot.showRing
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            // Gap before action controls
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
