import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store

// Fokus-inspired Hub view with user-configurable tabs (Timer, Pomodoro, Stopwatch, Streaks, History)
// and persistent last-opened sub-tabs in both Streaks and History.
ColumnLayout {
    id: hubRoot

    required property var appletRoot

    spacing: Kirigami.Units.smallSpacing

    // Dynamically built list of visible Hub tabs based on user Settings
    readonly property var visibleHubTabs: {
        var tabs = [];
        if (Plasmoid.configuration.hubShowTimer) {
            tabs.push({ id: "timer", label: appletRoot.t("modeTimer") });
        }
        if (Plasmoid.configuration.hubShowPomodoro) {
            tabs.push({ id: "pomodoro", label: appletRoot.t("modePomodoro") });
        }
        if (Plasmoid.configuration.hubShowStopwatch) {
            tabs.push({ id: "stopwatch", label: appletRoot.t("modeStopwatch") });
        }
        if (Plasmoid.configuration.hubShowStreaks) {
            tabs.push({ id: "streaks", label: appletRoot.t("tabStreaks") });
        }
        if (Plasmoid.configuration.hubShowHistory) {
            tabs.push({ id: "history", label: appletRoot.t("tabHistory") });
        }
        if (tabs.length === 0) {
            tabs.push({ id: "timer", label: appletRoot.t("modeTimer") });
        }
        return tabs;
    }

    readonly property string activeTabId: {
        var saved = Plasmoid.configuration.lastHubTabId || "timer";
        for (var i = 0; i < visibleHubTabs.length; i++) {
            if (visibleHubTabs[i].id === saved) return saved;
        }
        return visibleHubTabs[0].id;
    }

    readonly property int activeTabIndex: {
        for (var i = 0; i < visibleHubTabs.length; i++) {
            if (visibleHubTabs[i].id === activeTabId) return i;
        }
        return 0;
    }

    // Dynamically built list of visible Streak sub-filters based on user Settings
    readonly property var visibleStreakFilters: {
        var arr = [];
        if (Plasmoid.configuration.streaksShowAll) {
            arr.push({ id: "all", label: appletRoot.t("filterAll") });
        }
        if (Plasmoid.configuration.streaksShowTimer) {
            arr.push({ id: "timer", label: appletRoot.t("modeTimer") });
        }
        if (Plasmoid.configuration.streaksShowPomodoro) {
            arr.push({ id: "pomodoro", label: appletRoot.t("modePomodoro") });
        }
        if (Plasmoid.configuration.streaksShowStopwatch) {
            arr.push({ id: "stopwatch", label: appletRoot.t("modeStopwatch") });
        }
        if (arr.length === 0) {
            arr.push({ id: "all", label: appletRoot.t("filterAll") });
        }
        return arr;
    }

    readonly property string activeStreakFilter: {
        var saved = Plasmoid.configuration.lastStreaksFilter || "all";
        for (var i = 0; i < visibleStreakFilters.length; i++) {
            if (visibleStreakFilters[i].id === saved) return saved;
        }
        return visibleStreakFilters[0].id;
    }

    readonly property var currentFilterStats: Store.computeModeStats(
        appletRoot.historyArr,
        appletRoot.recordsObj,
        activeStreakFilter,
        appletRoot.streakRulesCfg
    )

    readonly property var timerStats: Store.computeModeStats(appletRoot.historyArr, appletRoot.recordsObj, "timer", appletRoot.streakRulesCfg)
    readonly property var pomodoroStats: Store.computeModeStats(appletRoot.historyArr, appletRoot.recordsObj, "pomodoro", appletRoot.streakRulesCfg)
    readonly property var stopwatchStats: Store.computeModeStats(appletRoot.historyArr, appletRoot.recordsObj, "stopwatch", appletRoot.streakRulesCfg)

    // Segmented Mode Navigation Bar (hidden cleanly if user only keeps 1 tab enabled)
    PlasmaComponents.TabBar {
        id: navBar
        Layout.fillWidth: true
        visible: hubRoot.visibleHubTabs.length > 1
        currentIndex: hubRoot.activeTabIndex

        Repeater {
            model: hubRoot.visibleHubTabs

            delegate: PlasmaComponents.TabButton {
                required property var modelData
                text: modelData.label
                width: Math.max(implicitWidth, Math.floor(navBar.width / Math.max(1, hubRoot.visibleHubTabs.length)))
                font.pixelSize: hubRoot.visibleHubTabs.length >= 5
                    ? Kirigami.Theme.smallFont.pixelSize
                    : Kirigami.Theme.defaultFont.pixelSize
                onClicked: Plasmoid.configuration.lastHubTabId = modelData.id
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // ==================== TAB: TIMER ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "timer"
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.12)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing * 1.5
                    anchors.rightMargin: Kirigami.Units.smallSpacing * 1.5

                    PlasmaComponents.Label {
                        text: "🔥 " + hubRoot.appletRoot.t("currentStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.timerStats.currentStreak)
                        font.weight: Font.DemiBold
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents.Label {
                        text: hubRoot.appletRoot.t("bestStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.timerStats.bestStreak)
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                    }
                }
            }

            QQC2.ScrollView {
                id: timerScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                Flow {
                    width: timerScroll.availableWidth
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: hubRoot.appletRoot.timerPresets

                        delegate: Rectangle {
                            required property int index
                            required property int modelData

                            width: Math.max(96, Math.floor((parent.width - Kirigami.Units.smallSpacing) / 2))
                            height: 38
                            radius: Kirigami.Units.cornerRadius
                            color: Qt.alpha(Kirigami.Theme.textColor, presetHover.containsMouse ? 0.14 : 0.07)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.highlightColor, presetHover.containsMouse ? 0.6 : 0.2)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 4
                                spacing: 4

                                PlasmaComponents.Label {
                                    Layout.fillWidth: true
                                    text: "⏱ " + Engine.formatDuration(modelData, false)
                                    font.features: ({ "tnum": 1 })
                                    font.weight: Font.DemiBold
                                }

                                PlasmaComponents.ToolButton {
                                    visible: hubRoot.appletRoot.timerPresets.length > 1
                                    icon.name: "edit-delete-remove"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: {
                                        var next = hubRoot.appletRoot.timerPresets.slice();
                                        next.splice(index, 1);
                                        Plasmoid.configuration.timerPresetsJson = JSON.stringify(next);
                                    }
                                }
                            }

                            MouseArea {
                                id: presetHover
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: parent.width - 28
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hubRoot.appletRoot.startTimerPreset(modelData);
                                    hubRoot.appletRoot.showHubView = false;
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents.SpinBox {
                    id: customTimerSpin
                    from: 1
                    to: 360
                    value: Math.max(1, Math.round((Plasmoid.configuration.lastTimerSeconds || 1500) / 60))
                }

                PlasmaComponents.Label {
                    text: "min"
                    font: Kirigami.Theme.smallFont
                }

                Item { Layout.fillWidth: true }

                PlasmaComponents.Button {
                    icon.name: "list-add"
                    PlasmaComponents.ToolTip.text: hubRoot.appletRoot.t("addPreset")
                    PlasmaComponents.ToolTip.visible: hovered
                    onClicked: {
                        var sec = customTimerSpin.value * 60;
                        var arr = hubRoot.appletRoot.timerPresets.slice();
                        if (arr.indexOf(sec) === -1 && arr.length < 8) {
                            arr.push(sec);
                            arr.sort(function(a, b) { return a - b; });
                            Plasmoid.configuration.timerPresetsJson = JSON.stringify(arr);
                        }
                    }
                }

                PlasmaComponents.Button {
                    icon.name: "media-playback-start"
                    text: hubRoot.appletRoot.t("startCustom")
                    onClicked: {
                        hubRoot.appletRoot.startTimerPreset(customTimerSpin.value * 60);
                        hubRoot.appletRoot.showHubView = false;
                    }
                }
            }
        }

        // ==================== TAB: POMODORO ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "pomodoro"
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.12)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing * 1.5
                    anchors.rightMargin: Kirigami.Units.smallSpacing * 1.5

                    PlasmaComponents.Label {
                        text: "🍅 " + hubRoot.appletRoot.t("currentStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.pomodoroStats.currentStreak)
                        font.weight: Font.DemiBold
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents.Label {
                        text: hubRoot.appletRoot.t("bestStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.pomodoroStats.bestStreak)
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                    }
                }
            }

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ColumnLayout {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: hubRoot.appletRoot.pomodoroPresets

                        delegate: Rectangle {
                            required property int index
                            required property var modelData

                            Layout.fillWidth: true
                            height: 36
                            radius: Kirigami.Units.cornerRadius
                            color: Qt.alpha(Kirigami.Theme.textColor, pomoHover.containsMouse ? 0.14 : 0.07)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.highlightColor, pomoHover.containsMouse ? 0.6 : 0.2)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 4

                                PlasmaComponents.Label {
                                    text: "🍅  " + Engine.formatPomodoroPreset(modelData.focus, modelData.brk)
                                    font.features: ({ "tnum": 1 })
                                    font.weight: Font.DemiBold
                                }

                                Item { Layout.fillWidth: true }

                                PlasmaComponents.ToolButton {
                                    visible: hubRoot.appletRoot.pomodoroPresets.length > 1
                                    icon.name: "edit-delete-remove"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: {
                                        var next = hubRoot.appletRoot.pomodoroPresets.slice();
                                        next.splice(index, 1);
                                        Plasmoid.configuration.pomodoroPresetsJson = JSON.stringify(next);
                                    }
                                }
                            }

                            MouseArea {
                                id: pomoHover
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: parent.width - 28
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hubRoot.appletRoot.startPomodoroPreset(modelData.focus, modelData.brk);
                                    hubRoot.appletRoot.showHubView = false;
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                PlasmaComponents.SpinBox {
                    id: pomoFocusSpin
                    from: 5
                    to: 180
                    value: Plasmoid.configuration.lastPomodoroFocusMinutes || 30
                }
                PlasmaComponents.Label { text: "|" }
                PlasmaComponents.SpinBox {
                    id: pomoBreakSpin
                    from: 1
                    to: 60
                    value: Plasmoid.configuration.lastPomodoroBreakMinutes || 5
                }

                Item { Layout.fillWidth: true }

                PlasmaComponents.Button {
                    icon.name: "list-add"
                    PlasmaComponents.ToolTip.text: hubRoot.appletRoot.t("addPreset")
                    PlasmaComponents.ToolTip.visible: hovered
                    onClicked: {
                        var arr = hubRoot.appletRoot.pomodoroPresets.slice();
                        if (arr.length < 8) {
                            arr.push({ focus: pomoFocusSpin.value, brk: pomoBreakSpin.value });
                            Plasmoid.configuration.pomodoroPresetsJson = JSON.stringify(arr);
                        }
                    }
                }

                PlasmaComponents.Button {
                    icon.name: "media-playback-start"
                    text: hubRoot.appletRoot.t("start")
                    onClicked: {
                        hubRoot.appletRoot.startPomodoroPreset(pomoFocusSpin.value, pomoBreakSpin.value);
                        hubRoot.appletRoot.showHubView = false;
                    }
                }
            }
        }

        // ==================== TAB: STOPWATCH ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "stopwatch"
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.12)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing * 1.5
                    anchors.rightMargin: Kirigami.Units.smallSpacing * 1.5

                    PlasmaComponents.Label {
                        text: "⏱ " + hubRoot.appletRoot.t("currentStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.stopwatchStats.currentStreak)
                        font.weight: Font.DemiBold
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    }
                    Item { Layout.fillWidth: true }
                    PlasmaComponents.Label {
                        text: hubRoot.appletRoot.t("stopwatchRecord") + ": " + Engine.formatDuration(hubRoot.stopwatchStats.stopwatchRecordSec, false)
                        font.features: ({ "tnum": 1 })
                        font.weight: Font.DemiBold
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        color: Kirigami.Theme.positiveTextColor
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.mediumSpacing
                    spacing: Kirigami.Units.smallSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            text: hubRoot.appletRoot.t("cfgStopwatchTarget")
                            font: Kirigami.Theme.smallFont
                        }
                        Item { Layout.fillWidth: true }
                        PlasmaComponents.Button {
                            checkable: true
                            checked: (Plasmoid.configuration.stopwatchProgressTarget || "record") === "record"
                            text: hubRoot.appletRoot.t("stopwatchRecord")
                            onClicked: Plasmoid.configuration.stopwatchProgressTarget = "record"
                        }
                        PlasmaComponents.Button {
                            checkable: true
                            checked: Plasmoid.configuration.stopwatchProgressTarget === "goal"
                            text: hubRoot.appletRoot.t("goalTargetLabel", (Plasmoid.configuration.stopwatchGoalMinutes || 30) + "m")
                            onClicked: Plasmoid.configuration.stopwatchProgressTarget = "goal"
                        }
                    }

                    PlasmaComponents.CheckBox {
                        checked: Plasmoid.configuration.stopwatchAllowPause
                        text: hubRoot.appletRoot.t("cfgStopwatchPause")
                        onToggled: Plasmoid.configuration.stopwatchAllowPause = checked
                    }

                    PlasmaComponents.Label {
                        font: Kirigami.Theme.smallFont
                        opacity: 0.78
                        text: {
                            var bm = Plasmoid.configuration.breakMode || "proportional";
                            if (bm === "proportional") {
                                return hubRoot.appletRoot.t("breakRuleProportional", Plasmoid.configuration.flowRatio || 5);
                            }
                            if (bm === "fixed") {
                                return hubRoot.appletRoot.t("breakRuleFixed", Plasmoid.configuration.fixedBreakMinutes || 5);
                            }
                            return hubRoot.appletRoot.t("breakRuleNone");
                        }
                    }

                    Item { Layout.fillHeight: true }

                    PlasmaComponents.Button {
                        Layout.fillWidth: true
                        icon.name: "chronometer"
                        text: hubRoot.appletRoot.t("ctxStartStopwatch")
                        onClicked: {
                            hubRoot.appletRoot.startStopwatch();
                            hubRoot.appletRoot.showHubView = false;
                        }
                    }
                }
            }
        }

        // ==================== TAB: STREAKS & FORECAST ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "streaks"
            spacing: 6

            // Sub-filter pills (remembers last opened filter!)
            RowLayout {
                Layout.fillWidth: true
                visible: hubRoot.visibleStreakFilters.length > 1
                spacing: 4

                Repeater {
                    model: hubRoot.visibleStreakFilters

                    delegate: PlasmaComponents.ToolButton {
                        required property var modelData
                        Layout.fillWidth: true
                        checkable: true
                        checked: hubRoot.activeStreakFilter === modelData.id
                        text: modelData.label
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        onClicked: Plasmoid.configuration.lastStreaksFilter = modelData.id
                    }
                }
            }

            // 4 KPI Summary Cards
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        {
                            title: hubRoot.appletRoot.t("currentStreak"),
                            val: "🔥 " + hubRoot.appletRoot.t("daysUnit", hubRoot.currentFilterStats.currentStreak)
                        },
                        {
                            title: hubRoot.appletRoot.t("bestStreak"),
                            val: hubRoot.appletRoot.t("daysUnit", hubRoot.currentFilterStats.bestStreak)
                        },
                        {
                            title: hubRoot.appletRoot.t("todayFocus"),
                            val: hubRoot.currentFilterStats.todayMinutes + "m · " + hubRoot.currentFilterStats.todaySessions
                        },
                        {
                            title: hubRoot.appletRoot.t("stopwatchRecord"),
                            val: Engine.formatDuration(hubRoot.currentFilterStats.stopwatchRecordSec, false)
                        }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: 44
                        radius: Kirigami.Units.cornerRadius
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.06)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1
                            PlasmaComponents.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.val
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize + 1
                            }
                            PlasmaComponents.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.title
                                font.pixelSize: Math.max(9, Kirigami.Theme.smallFont.pixelSize - 2)
                                opacity: 0.7
                            }
                        }
                    }
                }
            }

            // Metric + Fit Mode + Window quick selectors
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                PlasmaComponents.ToolButton {
                    text: {
                        var m = Plasmoid.configuration.chartMetric || "minutes";
                        if (m === "sessions") return "📊 " + hubRoot.appletRoot.t("metricSessions");
                        if (m === "maxSession") return "📊 " + hubRoot.appletRoot.t("metricMaxSession");
                        return "📊 " + hubRoot.appletRoot.t("metricMinutes");
                    }
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    onClicked: {
                        var cur = Plasmoid.configuration.chartMetric || "minutes";
                        Plasmoid.configuration.chartMetric = (cur === "minutes")
                            ? "sessions"
                            : (cur === "sessions" ? "maxSession" : "minutes");
                    }
                }

                PlasmaComponents.ToolButton {
                    text: {
                        var f = Plasmoid.configuration.chartFitMode || "auto";
                        if (f === "linear") return "📈 " + hubRoot.appletRoot.t("fitLinear");
                        if (f === "curve") return "📈 " + hubRoot.appletRoot.t("fitCurve");
                        return "📈 " + hubRoot.appletRoot.t("fitAuto");
                    }
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    onClicked: {
                        var cur = Plasmoid.configuration.chartFitMode || "auto";
                        Plasmoid.configuration.chartFitMode = (cur === "auto")
                            ? "linear"
                            : (cur === "linear" ? "curve" : "auto");
                    }
                }

                Item { Layout.fillWidth: true }

                PlasmaComponents.ToolButton {
                    text: (Plasmoid.configuration.chartWindowDays || 14) + "d / +" + (Plasmoid.configuration.chartProjectionDays || 5) + "d"
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    onClicked: {
                        Plasmoid.configuration.chartWindowDays = (Plasmoid.configuration.chartWindowDays === 30) ? 14 : 30;
                    }
                }
            }

            // Scatter + Regression + Future Projection Canvas Chart
            StreakChart {
                id: streakChart
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 115
                appletRoot: hubRoot.appletRoot

                readonly property var seriesObj: Store.buildDailySeries(
                    hubRoot.appletRoot.historyArr,
                    hubRoot.activeStreakFilter,
                    Plasmoid.configuration.chartWindowDays || 14,
                    Plasmoid.configuration.chartMetric || "minutes",
                    hubRoot.appletRoot.streakRulesCfg
                )

                historyPoints: seriesObj.points
                nonZeroCount: seriesObj.nonZeroCount
                projectionDays: Plasmoid.configuration.chartProjectionDays || 5
                fitMode: Plasmoid.configuration.chartFitMode || "auto"
                unitSuffix: (Plasmoid.configuration.chartMetric === "sessions") ? "ses" : "min"
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Math.max(9, Kirigami.Theme.smallFont.pixelSize - 1)
                opacity: 0.8
                elide: Text.ElideRight
                text: {
                    var fc = streakChart.forecastData;
                    var slope = fc.slope || 0;
                    var trendLabel = slope > 0.35
                        ? hubRoot.appletRoot.t("trendUp")
                        : (slope < -0.35 ? hubRoot.appletRoot.t("trendDown") : hubRoot.appletRoot.t("trendStable"));
                    var unit = (Plasmoid.configuration.chartMetric === "sessions") ? " ses" : " min";
                    return hubRoot.appletRoot.t(
                        "forecastSummary",
                        Plasmoid.configuration.chartProjectionDays || 5,
                        fc.forecastAvg + unit,
                        trendLabel
                    );
                }
            }
        }

        // ==================== TAB: HISTORY ====================
        HistoryView {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "history"
            appletRoot: hubRoot.appletRoot
        }
    }
}
