import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store

// Hub view with user-configurable tabs, Hub font scaling, full Category management + per-category presets,
// mode usage analytics (total time, most used category & preset), clickable Stopwatch category breakdown,
// and Streaks chart supporting both Daily points and Per-Session points.
ColumnLayout {
    id: hubRoot

    required property var appletRoot
    signal switchToMinimalRequested()

    readonly property real fs: Math.max(0.75, Math.min(1.45, (Plasmoid.configuration.hubFontScale || 100) / 100.0))
    readonly property int smallPx: Math.max(9, Math.round(Kirigami.Theme.smallFont.pixelSize * fs))
    readonly property int basePx: Math.max(10, Math.round(Kirigami.Theme.defaultFont.pixelSize * fs))

    spacing: 6

    // Category management inline bar state
    property string catEditState: "" // "" | "add" | "rename"
    property string catEditTargetId: ""

    readonly property var activeCategoryChoices: {
        var opts = [{ value: "", text: appletRoot.t("uncategorized") }];
        var cats = appletRoot.categoriesList;
        for (var i = 0; i < cats.length; i++) {
            opts.push({ value: cats[i].id, text: cats[i].name });
        }
        return opts;
    }

    readonly property string currentHubMode: (activeTabId === "timer" || activeTabId === "pomodoro" || activeTabId === "stopwatch")
        ? activeTabId
        : appletRoot.currentMode

    readonly property string tabModeCatId: currentHubMode === "timer"
        ? appletRoot.timerCatId
        : (currentHubMode === "pomodoro" ? appletRoot.pomodoroCatId : appletRoot.stopwatchCatId)

    readonly property string tabModeCatName: currentHubMode === "timer"
        ? appletRoot.timerCatName
        : (currentHubMode === "pomodoro" ? appletRoot.pomodoroCatName : appletRoot.stopwatchCatName)

    readonly property int activeCategoryChoiceIdx: {
        var cur = tabModeCatId;
        for (var i = 0; i < activeCategoryChoices.length; i++) {
            if (activeCategoryChoices[i].value === cur) return i;
        }
        return 0;
    }

    readonly property var streakCategoryChoices: {
        var opts = [
            { value: "__all__", text: appletRoot.t("allCategories") },
            { value: "", text: appletRoot.t("uncategorized") }
        ];
        var cats = appletRoot.categoriesList;
        for (var i = 0; i < cats.length; i++) {
            opts.push({ value: cats[i].id, text: cats[i].name });
        }
        return opts;
    }

    readonly property string activeStreaksCategory: {
        var saved = Plasmoid.configuration.lastStreaksCategory;
        if (saved === undefined || saved === null) return "__all__";
        for (var i = 0; i < streakCategoryChoices.length; i++) {
            if (streakCategoryChoices[i].value === saved) return saved;
        }
        return "__all__";
    }

    readonly property int activeStreaksCategoryIdx: {
        for (var i = 0; i < streakCategoryChoices.length; i++) {
            if (streakCategoryChoices[i].value === activeStreaksCategory) return i;
        }
        return 0;
    }

    // Dynamic Hub tabs
    readonly property var visibleHubTabs: {
        var tabs = [];
        if (Plasmoid.configuration.hubShowTimer) tabs.push({ id: "timer", label: appletRoot.t("modeTimer") });
        if (Plasmoid.configuration.hubShowPomodoro) tabs.push({ id: "pomodoro", label: appletRoot.t("modePomodoro") });
        if (Plasmoid.configuration.hubShowStopwatch) tabs.push({ id: "stopwatch", label: appletRoot.t("modeStopwatch") });
        if (Plasmoid.configuration.hubShowStreaks) tabs.push({ id: "streaks", label: appletRoot.t("tabStreaks") });
        if (Plasmoid.configuration.hubShowHistory) tabs.push({ id: "history", label: appletRoot.t("tabHistory") });
        if (tabs.length === 0) tabs.push({ id: "timer", label: appletRoot.t("modeTimer") });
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

    // Dynamic Streak sub-filters
    readonly property var visibleStreakFilters: {
        var arr = [];
        if (Plasmoid.configuration.streaksShowAll) arr.push({ id: "all", label: appletRoot.t("filterAll") });
        if (Plasmoid.configuration.streaksShowTimer) arr.push({ id: "timer", label: appletRoot.t("modeTimer") });
        if (Plasmoid.configuration.streaksShowPomodoro) arr.push({ id: "pomodoro", label: appletRoot.t("modePomodoro") });
        if (Plasmoid.configuration.streaksShowStopwatch) arr.push({ id: "stopwatch", label: appletRoot.t("modeStopwatch") });
        if (arr.length === 0) arr.push({ id: "all", label: appletRoot.t("filterAll") });
        return arr;
    }

    readonly property string activeStreakFilter: {
        var saved = Plasmoid.configuration.lastStreaksFilter || "all";
        for (var i = 0; i < visibleStreakFilters.length; i++) {
            if (visibleStreakFilters[i].id === saved) return saved;
        }
        return visibleStreakFilters[0].id;
    }

    readonly property string timerCatKey: appletRoot.timerCatId !== "" ? appletRoot.timerCatId : "__all__"
    readonly property string pomodoroCatKey: appletRoot.pomodoroCatId !== "" ? appletRoot.pomodoroCatId : "__all__"
    readonly property string stopwatchCatKey: appletRoot.stopwatchCatId !== "" ? appletRoot.stopwatchCatId : "__all__"

    readonly property var currentFilterStats: Store.computeModeStats(
        appletRoot.historyArr,
        appletRoot.recordsObj,
        activeStreakFilter,
        appletRoot.streakRulesCfg,
        activeStreaksCategory,
        appletRoot.categoriesList
    )

    readonly property var timerStats: Store.computeModeStats(appletRoot.historyArr, appletRoot.recordsObj, "timer", appletRoot.streakRulesCfg, timerCatKey, appletRoot.categoriesList)
    readonly property var pomodoroStats: Store.computeModeStats(appletRoot.historyArr, appletRoot.recordsObj, "pomodoro", appletRoot.streakRulesCfg, pomodoroCatKey, appletRoot.categoriesList)
    readonly property var stopwatchStats: Store.computeModeStats(appletRoot.historyArr, appletRoot.recordsObj, "stopwatch", appletRoot.streakRulesCfg, stopwatchCatKey, appletRoot.categoriesList)

    readonly property var timerUsage: Store.computeModeUsageSummary(appletRoot.historyArr, appletRoot.categoriesList, "timer", appletRoot.timerCatId, appletRoot.t("uncategorized"), Engine.formatDuration)
    readonly property var pomodoroUsage: Store.computeModeUsageSummary(appletRoot.historyArr, appletRoot.categoriesList, "pomodoro", appletRoot.pomodoroCatId, appletRoot.t("uncategorized"), Engine.formatDuration)
    readonly property var stopwatchUsage: Store.computeModeUsageSummary(appletRoot.historyArr, appletRoot.categoriesList, "stopwatch", appletRoot.stopwatchCatId, appletRoot.t("uncategorized"), Engine.formatDuration)
    readonly property var stopwatchCatBreakdown: Store.computeCategoryBreakdown(appletRoot.historyArr, appletRoot.categoriesList, "stopwatch", appletRoot.t("uncategorized"))

    // Save Timer / Pomodoro presets to that mode's selected category (or global when Unspecified)
    function updateActiveTimerPresets(nextArr) {
        if (appletRoot.timerCatId !== "") {
            var nextCats = Store.saveCategoryTimerPresets(
                Plasmoid.configuration.categoriesJson,
                appletRoot.timerCatId,
                nextArr
            );
            appletRoot.commitSharedDataPatch({ categoriesJson: nextCats });
        } else {
            appletRoot.commitSharedDataPatch({ timerPresetsJson: JSON.stringify(nextArr) });
        }
    }

    function updateActivePomodoroPresets(nextArr) {
        if (appletRoot.pomodoroCatId !== "") {
            var nextCats = Store.saveCategoryPomodoroPresets(
                Plasmoid.configuration.categoriesJson,
                appletRoot.pomodoroCatId,
                nextArr
            );
            appletRoot.commitSharedDataPatch({ categoriesJson: nextCats });
        } else {
            appletRoot.commitSharedDataPatch({ pomodoroPresetsJson: JSON.stringify(nextArr) });
        }
    }

    function openAddCategory() {
        catEditTargetId = "";
        if (catEditState === "add") {
            catEditState = "";
            return;
        }
        catEditState = "add";
        categorySelectorBar.focusField("");
    }

    function openRenameCategory(catId, catName) {
        if (!catId) return;
        if (catEditState === "rename" && catEditTargetId === catId) {
            catEditState = "";
            catEditTargetId = "";
            return;
        }
        catEditTargetId = catId;
        catEditState = "rename";
        categorySelectorBar.focusField(catName || "");
    }

    function submitCategoryEdit(textVal) {
        var trimmed = String(textVal || "").trim();
        if (!trimmed) {
            catEditState = "";
            catEditTargetId = "";
            return;
        }
        if (catEditState === "add") {
            var res = Store.addCategory(Plasmoid.configuration.categoriesJson, trimmed);
            if (res) {
                appletRoot.commitSharedDataPatch({ categoriesJson: res.categoriesJson });
                appletRoot.selectModeCategory(currentHubMode, res.newId);
            }
        } else if (catEditState === "rename" && catEditTargetId !== "") {
            var ren = Store.renameCategory(Plasmoid.configuration.categoriesJson, catEditTargetId, trimmed);
            if (ren) {
                appletRoot.commitSharedDataPatch({ categoriesJson: ren });
            }
        }
        catEditState = "";
        catEditTargetId = "";
    }

    function deleteActiveCategory() {
        var targetId = tabModeCatId;
        if (targetId === "") return;
        var del = Store.deleteCategory(
            Plasmoid.configuration.categoriesJson,
            Plasmoid.configuration.sessionsHistoryJson,
            targetId
        );
        if (del) {
            appletRoot.commitSharedDataPatch({
                categoriesJson: del.categoriesJson,
                sessionsHistoryJson: del.historyJson
            });
            appletRoot.clearCategoryRefs(targetId);
        }
        catEditState = "";
        catEditTargetId = "";
    }

    // Reusable Category Selector + Inline Add/Rename/Delete bar for Timer, Pomodoro & Stopwatch
    component CategorySelectorBar: ColumnLayout {
        spacing: 4
        Layout.fillWidth: true

        function focusField(initialText) {
            catNameField.text = initialText;
            Qt.callLater(function() {
                catNameField.forceActiveFocus();
                catNameField.selectAll();
            });
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Kirigami.Icon {
                Layout.preferredWidth: 15
                Layout.preferredHeight: 15
                source: "tag"
            }

            QQC2.ComboBox {
                Layout.fillWidth: true
                font.pixelSize: hubRoot.smallPx
                model: hubRoot.activeCategoryChoices
                textRole: "text"
                valueRole: "value"
                currentIndex: hubRoot.activeCategoryChoiceIdx
                onActivated: hubRoot.appletRoot.selectModeCategory(hubRoot.currentHubMode, currentValue)
            }

            PlasmaComponents.ToolButton {
                icon.name: "list-add"
                implicitWidth: 26
                implicitHeight: 26
                PlasmaComponents.ToolTip.text: hubRoot.appletRoot.t("newCategoryPlaceholder")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: hubRoot.openAddCategory()
            }

            PlasmaComponents.ToolButton {
                visible: hubRoot.tabModeCatId !== ""
                icon.name: "edit-rename"
                implicitWidth: 26
                implicitHeight: 26
                PlasmaComponents.ToolTip.text: hubRoot.appletRoot.t("editCategoryTip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: hubRoot.openRenameCategory(hubRoot.tabModeCatId, hubRoot.tabModeCatName)
            }

            PlasmaComponents.ToolButton {
                visible: hubRoot.tabModeCatId !== ""
                icon.name: "edit-delete-remove"
                implicitWidth: 26
                implicitHeight: 26
                PlasmaComponents.ToolTip.text: hubRoot.appletRoot.t("deleteCategoryTip")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: hubRoot.deleteActiveCategory()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: hubRoot.catEditState !== ""
            spacing: 4

            QQC2.TextField {
                id: catNameField
                Layout.fillWidth: true
                font.pixelSize: hubRoot.smallPx
                placeholderText: hubRoot.catEditState === "rename"
                    ? hubRoot.appletRoot.t("renameCategoryPlaceholder")
                    : hubRoot.appletRoot.t("newCategoryPlaceholder")
                onAccepted: hubRoot.submitCategoryEdit(text)
            }

            PlasmaComponents.Button {
                icon.name: "dialog-ok-apply"
                text: hubRoot.catEditState === "rename"
                    ? hubRoot.appletRoot.t("renameBtn")
                    : hubRoot.appletRoot.t("addCategoryBtn")
                font.pixelSize: hubRoot.smallPx
                onClicked: hubRoot.submitCategoryEdit(catNameField.text)
            }

            PlasmaComponents.ToolButton {
                icon.name: "dialog-cancel"
                onClicked: {
                    hubRoot.catEditState = "";
                    hubRoot.catEditTargetId = "";
                }
            }
        }
    }

    // Segmented Mode Navigation Bar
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
                font.pixelSize: hubRoot.visibleHubTabs.length >= 5 ? hubRoot.smallPx : hubRoot.basePx
                onClicked: {
                    hubRoot.catEditState = "";
                    hubRoot.catEditTargetId = "";
                    Plasmoid.configuration.lastHubTabId = modelData.id;
                }
            }
        }
    }

    // Shared Category Selector across Timer, Pomodoro, and Stopwatch tabs
    CategorySelectorBar {
        id: categorySelectorBar
        visible: hubRoot.activeTabId === "timer" || hubRoot.activeTabId === "pomodoro" || hubRoot.activeTabId === "stopwatch"
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // ==================== TAB: TIMER ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "timer"
            spacing: 6

            // Streak + Usage Totals & Most Used Summary Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: timerInfoCol.implicitHeight + 10
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.11)

                ColumnLayout {
                    id: timerInfoCol
                    anchors.fill: parent
                    anchors.margins: 5
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            text: "🔥 " + hubRoot.appletRoot.t("currentStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.timerStats.currentStreak)
                            font.weight: Font.DemiBold
                            font.pixelSize: hubRoot.smallPx
                        }
                        Item { Layout.fillWidth: true }
                        PlasmaComponents.Label {
                            text: hubRoot.appletRoot.t("catTotalLabel", Engine.formatTotalTime(hubRoot.timerUsage.activeCatSec))
                                + " • " + hubRoot.appletRoot.t("totalTimeLabel", Engine.formatTotalTime(hubRoot.timerUsage.totalModeSec))
                            font.pixelSize: hubRoot.smallPx
                            opacity: 0.88
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: hubRoot.appletRoot.t("topCatLabel", hubRoot.timerUsage.topCategoryName || hubRoot.appletRoot.t("noneYet"))
                                + " • " + hubRoot.appletRoot.t("topPresetLabel", hubRoot.timerUsage.topPresetLabel || hubRoot.appletRoot.t("noneYet"))
                            font.pixelSize: Math.max(8, hubRoot.smallPx - 1)
                            opacity: 0.75
                        }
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

                    PlasmaComponents.Label {
                        visible: hubRoot.appletRoot.timerPresets.length === 0
                        width: timerScroll.availableWidth
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 14
                        text: hubRoot.appletRoot.t("noCategoryPresets")
                        font.pixelSize: hubRoot.smallPx
                        opacity: 0.65
                    }

                    Repeater {
                        model: hubRoot.appletRoot.timerPresets

                        delegate: Rectangle {
                            required property int index
                            required property int modelData

                            width: Math.max(96, Math.floor((parent.width - Kirigami.Units.smallSpacing) / 2))
                            height: Math.max(36, Math.round(36 * hubRoot.fs))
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
                                    font.pixelSize: hubRoot.basePx
                                }

                                PlasmaComponents.ToolButton {
                                    visible: hubRoot.appletRoot.timerCatId !== "" || hubRoot.appletRoot.timerPresets.length > 1
                                    icon.name: "edit-delete-remove"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: {
                                        var next = hubRoot.appletRoot.timerPresets.slice();
                                        next.splice(index, 1);
                                        hubRoot.updateActiveTimerPresets(next);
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
                                    hubRoot.switchToMinimalRequested();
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
                    font.pixelSize: hubRoot.smallPx
                }

                Item { Layout.fillWidth: true }

                PlasmaComponents.Button {
                    icon.name: "list-add"
                    onClicked: {
                        var sec = customTimerSpin.value * 60;
                        var arr = hubRoot.appletRoot.timerPresets.slice();
                        if (arr.indexOf(sec) === -1 && arr.length < 12) {
                            arr.push(sec);
                            arr.sort(function(a, b) { return a - b; });
                            hubRoot.updateActiveTimerPresets(arr);
                        }
                    }
                }

                PlasmaComponents.Button {
                    icon.name: "media-playback-start"
                    text: hubRoot.appletRoot.t("startCustom")
                    font.pixelSize: hubRoot.smallPx
                    onClicked: {
                        hubRoot.appletRoot.startTimerPreset(customTimerSpin.value * 60);
                        hubRoot.switchToMinimalRequested();
                    }
                }
            }
        }

        // ==================== TAB: POMODORO ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "pomodoro"
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: pomoInfoCol.implicitHeight + 10
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.11)

                ColumnLayout {
                    id: pomoInfoCol
                    anchors.fill: parent
                    anchors.margins: 5
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            text: "🍅 " + hubRoot.appletRoot.t("currentStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.pomodoroStats.currentStreak)
                            font.weight: Font.DemiBold
                            font.pixelSize: hubRoot.smallPx
                        }
                        Item { Layout.fillWidth: true }
                        PlasmaComponents.Label {
                            text: hubRoot.appletRoot.t("catTotalLabel", Engine.formatTotalTime(hubRoot.pomodoroUsage.activeCatSec))
                                + " • " + hubRoot.appletRoot.t("totalTimeLabel", Engine.formatTotalTime(hubRoot.pomodoroUsage.totalModeSec))
                            font.pixelSize: hubRoot.smallPx
                            opacity: 0.88
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: hubRoot.appletRoot.t("topCatLabel", hubRoot.pomodoroUsage.topCategoryName || hubRoot.appletRoot.t("noneYet"))
                                + " • " + hubRoot.appletRoot.t("topPresetLabel", hubRoot.pomodoroUsage.topPresetLabel || hubRoot.appletRoot.t("noneYet"))
                            font.pixelSize: Math.max(8, hubRoot.smallPx - 1)
                            opacity: 0.75
                        }
                    }
                }
            }

            QQC2.ScrollView {
                id: pomoScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ColumnLayout {
                    width: pomoScroll.availableWidth
                    spacing: 6

                    PlasmaComponents.Label {
                        visible: hubRoot.appletRoot.pomodoroPresets.length === 0
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 14
                        text: hubRoot.appletRoot.t("noCategoryPresets")
                        font.pixelSize: hubRoot.smallPx
                        opacity: 0.65
                    }

                    Repeater {
                        model: hubRoot.appletRoot.pomodoroPresets

                        delegate: Rectangle {
                            required property int index
                            required property var modelData

                            Layout.fillWidth: true
                            height: Math.max(34, Math.round(35 * hubRoot.fs))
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
                                    font.pixelSize: hubRoot.basePx
                                }

                                Item { Layout.fillWidth: true }

                                PlasmaComponents.ToolButton {
                                    visible: hubRoot.appletRoot.pomodoroCatId !== "" || hubRoot.appletRoot.pomodoroPresets.length > 1
                                    icon.name: "edit-delete-remove"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: {
                                        var next = hubRoot.appletRoot.pomodoroPresets.slice();
                                        next.splice(index, 1);
                                        hubRoot.updateActivePomodoroPresets(next);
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
                                    hubRoot.switchToMinimalRequested();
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
                    onClicked: {
                        var arr = hubRoot.appletRoot.pomodoroPresets.slice();
                        if (arr.length < 12) {
                            arr.push({ focus: pomoFocusSpin.value, brk: pomoBreakSpin.value });
                            hubRoot.updateActivePomodoroPresets(arr);
                        }
                    }
                }

                PlasmaComponents.Button {
                    icon.name: "media-playback-start"
                    text: hubRoot.appletRoot.t("start")
                    font.pixelSize: hubRoot.smallPx
                    onClicked: {
                        hubRoot.appletRoot.startPomodoroPreset(pomoFocusSpin.value, pomoBreakSpin.value);
                        hubRoot.switchToMinimalRequested();
                    }
                }
            }
        }

        // ==================== TAB: STOPWATCH (WITH CLICKABLE CATEGORY BREAKDOWN!) ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "stopwatch"
            spacing: 6

            // Global & Active Category Stopwatch Summary Banner
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: swSummaryCol.implicitHeight + 10
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.12)

                ColumnLayout {
                    id: swSummaryCol
                    anchors.fill: parent
                    anchors.margins: 5
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true

                        PlasmaComponents.Label {
                            text: "⏱ " + hubRoot.appletRoot.t("currentStreak") + ": " + hubRoot.appletRoot.t("daysUnit", hubRoot.stopwatchStats.currentStreak)
                            font.weight: Font.DemiBold
                            font.pixelSize: hubRoot.smallPx
                        }

                        Item { Layout.fillWidth: true }

                        PlasmaComponents.Label {
                            text: hubRoot.appletRoot.t("totalTimeLabel", Engine.formatTotalTime(hubRoot.stopwatchCatBreakdown.globalTotalSec))
                                + " • " + hubRoot.appletRoot.t("globalMaxLabel",
                                    hubRoot.stopwatchCatBreakdown.globalMaxSec > 0
                                        ? Engine.formatDuration(hubRoot.stopwatchCatBreakdown.globalMaxSec, false)
                                        : hubRoot.appletRoot.t("noneYet"))
                            font.features: ({ "tnum": 1 })
                            font.weight: Font.DemiBold
                            font.pixelSize: hubRoot.smallPx
                            color: Kirigami.Theme.positiveTextColor
                        }
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: hubRoot.appletRoot.t("topCatLabel", hubRoot.stopwatchUsage.topCategoryName || hubRoot.appletRoot.t("noneYet"))
                        font.pixelSize: Math.max(8, hubRoot.smallPx - 1)
                        opacity: 0.78
                    }
                }
            }

            // Scrollable Per-Category Breakdown List (click any category to inspect/add/edit its History!)
            ListView {
                id: swCatListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: hubRoot.stopwatchCatBreakdown.rows

                QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                    policy: QQC2.ScrollBar.AsNeeded
                }

                delegate: Rectangle {
                    required property var modelData
                    width: swCatListView.width - (swCatListView.contentHeight > swCatListView.height ? 10 : 0)
                    height: Math.max(36, Math.round(36 * hubRoot.fs))
                    radius: Kirigami.Units.cornerRadius
                    readonly property bool isSelectedCat: modelData.id === hubRoot.appletRoot.stopwatchCatId
                    readonly property bool isEditingCat: hubRoot.catEditState === "rename" && modelData.id !== "" && hubRoot.catEditTargetId === modelData.id
                    color: isSelectedCat
                        ? Qt.alpha(Kirigami.Theme.highlightColor, catRowMouse.containsMouse ? 0.22 : 0.14)
                        : Qt.alpha(Kirigami.Theme.textColor, catRowMouse.containsMouse ? 0.12 : 0.06)
                    border.width: 1
                    border.color: (isSelectedCat || isEditingCat)
                        ? Qt.alpha(Kirigami.Theme.highlightColor, isEditingCat ? 0.85 : 0.55)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.12)

                    MouseArea {
                        id: catRowMouse
                        anchors.fill: parent
                        z: 0
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            hubRoot.appletRoot.selectModeCategory("stopwatch", modelData.id);
                            hubRoot.appletRoot.jumpToCategoryHistory(modelData.id, "stopwatch");
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        spacing: 6
                        z: 1

                        Kirigami.Icon {
                            Layout.preferredWidth: 15
                            Layout.preferredHeight: 15
                            source: modelData.id === "" ? "chronometer" : "tag"
                        }

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: modelData.name
                            elide: Text.ElideRight
                            font.weight: parent.parent.isSelectedCat ? Font.Bold : Font.Normal
                            font.pixelSize: hubRoot.basePx
                        }

                        PlasmaComponents.Label {
                            text: Engine.formatTotalTime(modelData.totalSec)
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: hubRoot.smallPx
                            opacity: 0.85
                        }

                        PlasmaComponents.Label {
                            text: hubRoot.appletRoot.t(
                                "maxLabel",
                                modelData.maxSec > 0 ? Engine.formatDuration(modelData.maxSec, false) : hubRoot.appletRoot.t("noneYet")
                            )
                            font.features: ({ "tnum": 1 })
                            font.weight: Font.DemiBold
                            font.pixelSize: hubRoot.smallPx
                            color: modelData.maxSec > 0 ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor
                        }

                        PlasmaComponents.ToolButton {
                            visible: modelData.id !== ""
                            icon.name: "edit-rename"
                            implicitWidth: 24
                            implicitHeight: 24
                            PlasmaComponents.ToolTip.text: hubRoot.appletRoot.t("editCategoryTip")
                            PlasmaComponents.ToolTip.visible: hovered
                            onClicked: hubRoot.openRenameCategory(modelData.id, modelData.name)
                        }

                        Kirigami.Icon {
                            Layout.preferredWidth: 14
                            Layout.preferredHeight: 14
                            source: "go-next"
                            opacity: 0.55
                        }
                    }

                    PlasmaComponents.ToolTip.text: hubRoot.appletRoot.t("viewCatHistoryTip")
                    PlasmaComponents.ToolTip.visible: catRowMouse.containsMouse
                }
            }

            // Bottom quick action bar: Target toggle + Start Stopwatch
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                PlasmaComponents.ToolButton {
                    checkable: true
                    checked: (Plasmoid.configuration.stopwatchProgressTarget || "record") === "record"
                    text: hubRoot.appletRoot.t("stopwatchRecord")
                    font.pixelSize: hubRoot.smallPx
                    onClicked: Plasmoid.configuration.stopwatchProgressTarget = "record"
                }

                PlasmaComponents.ToolButton {
                    checkable: true
                    checked: Plasmoid.configuration.stopwatchProgressTarget === "goal"
                    text: hubRoot.appletRoot.t("goalTargetLabel", (Plasmoid.configuration.stopwatchGoalMinutes || 30) + "m")
                    font.pixelSize: hubRoot.smallPx
                    onClicked: Plasmoid.configuration.stopwatchProgressTarget = "goal"
                }

                PlasmaComponents.Button {
                    Layout.fillWidth: true
                    icon.name: "chronometer"
                    text: hubRoot.appletRoot.t("start") + " · " + hubRoot.appletRoot.activeCatName
                    font.pixelSize: hubRoot.smallPx
                    onClicked: {
                        hubRoot.appletRoot.startStopwatch();
                        hubRoot.switchToMinimalRequested();
                    }
                }
            }
        }

        // ==================== TAB: STREAKS & FORECAST ====================
        ColumnLayout {
            anchors.fill: parent
            visible: hubRoot.activeTabId === "streaks"
            spacing: 5

            // Mode filter pills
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
                        font.pixelSize: hubRoot.smallPx
                        onClicked: Plasmoid.configuration.lastStreaksFilter = modelData.id
                    }
                }
            }

            // 4 KPI Summary Cards (category-aware!)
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
                            val: hubRoot.currentFilterStats.maxSessionSec > 0
                                ? Engine.formatDuration(hubRoot.currentFilterStats.maxSessionSec, false)
                                : hubRoot.appletRoot.t("noneYet")
                        }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: Math.max(42, Math.round(42 * hubRoot.fs))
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
                                font.pixelSize: hubRoot.smallPx + 1
                            }
                            PlasmaComponents.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.title
                                font.pixelSize: Math.max(8, hubRoot.smallPx - 2)
                                opacity: 0.72
                            }
                        }
                    }
                }
            }

            // Category Filter + Granularity (Auto / Daily / Per-Session) + Metric + Fit Mode + Window
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                QQC2.ComboBox {
                    Layout.preferredWidth: 118
                    font.pixelSize: hubRoot.smallPx
                    model: hubRoot.streakCategoryChoices
                    textRole: "text"
                    valueRole: "value"
                    currentIndex: hubRoot.activeStreaksCategoryIdx
                    onActivated: Plasmoid.configuration.lastStreaksCategory = currentValue
                }

                // Granularity: Auto (Per-Session in Stopwatch, Daily otherwise) / Daily / Per-Session
                PlasmaComponents.ToolButton {
                    text: {
                        var g = Plasmoid.configuration.chartGranularity || "auto";
                        if (g === "session") return "• " + hubRoot.appletRoot.t("granSession");
                        if (g === "daily") return "• " + hubRoot.appletRoot.t("granDaily");
                        return "• " + hubRoot.appletRoot.t("granAuto");
                    }
                    font.pixelSize: hubRoot.smallPx
                    onClicked: {
                        var cur = Plasmoid.configuration.chartGranularity || "auto";
                        Plasmoid.configuration.chartGranularity = (cur === "auto")
                            ? "session"
                            : (cur === "session" ? "daily" : "auto");
                    }
                }

                PlasmaComponents.ToolButton {
                    visible: !streakChart.effectivePerSession
                    text: {
                        var m = Plasmoid.configuration.chartMetric || "minutes";
                        if (m === "sessions") return hubRoot.appletRoot.t("metricSessions");
                        if (m === "maxSession") return hubRoot.appletRoot.t("metricMaxSession");
                        return hubRoot.appletRoot.t("metricMinutes");
                    }
                    font.pixelSize: hubRoot.smallPx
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
                        if (f === "linear") return hubRoot.appletRoot.t("fitLinear");
                        if (f === "curve") return hubRoot.appletRoot.t("fitCurve");
                        return hubRoot.appletRoot.t("fitAuto");
                    }
                    font.pixelSize: hubRoot.smallPx
                    onClicked: {
                        var cur = Plasmoid.configuration.chartFitMode || "auto";
                        Plasmoid.configuration.chartFitMode = (cur === "auto")
                            ? "linear"
                            : (cur === "linear" ? "curve" : "auto");
                    }
                }

                Item { Layout.fillWidth: true }

                PlasmaComponents.ToolButton {
                    text: (Plasmoid.configuration.chartWindowDays || 14)
                        + (streakChart.effectivePerSession ? "s" : "d")
                        + " / +" + (Plasmoid.configuration.chartProjectionDays || 5)
                    font.pixelSize: hubRoot.smallPx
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
                Layout.minimumHeight: 110
                appletRoot: hubRoot.appletRoot

                readonly property bool effectivePerSession: {
                    var g = Plasmoid.configuration.chartGranularity || "auto";
                    if (g === "session") return true;
                    if (g === "daily") return false;
                    // "auto": Stopwatch plots individual sessions; Timer/Pomodoro/All plot daily totals
                    return hubRoot.activeStreakFilter === "stopwatch";
                }

                readonly property var seriesObj: effectivePerSession
                    ? Store.buildSessionSeries(
                        hubRoot.appletRoot.historyArr,
                        hubRoot.activeStreakFilter,
                        Plasmoid.configuration.chartWindowDays || 14,
                        hubRoot.appletRoot.streakRulesCfg,
                        hubRoot.activeStreaksCategory,
                        hubRoot.appletRoot.categoriesList
                    )
                    : Store.buildDailySeries(
                        hubRoot.appletRoot.historyArr,
                        hubRoot.activeStreakFilter,
                        Plasmoid.configuration.chartWindowDays || 14,
                        Plasmoid.configuration.chartMetric || "minutes",
                        hubRoot.appletRoot.streakRulesCfg,
                        hubRoot.activeStreaksCategory,
                        hubRoot.appletRoot.categoriesList
                    )

                isPerSession: effectivePerSession
                historyPoints: seriesObj.points
                nonZeroCount: seriesObj.nonZeroCount
                projectionDays: Plasmoid.configuration.chartProjectionDays || 5
                fitMode: Plasmoid.configuration.chartFitMode || "auto"
                unitSuffix: (!effectivePerSession && Plasmoid.configuration.chartMetric === "sessions") ? "ses" : "min"
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Math.max(8, hubRoot.smallPx - 1)
                opacity: 0.8
                elide: Text.ElideRight
                text: {
                    var fc = streakChart.forecastData;
                    var slope = fc.slope || 0;
                    var trendLabel = slope > 0.35
                        ? hubRoot.appletRoot.t("trendUp")
                        : (slope < -0.35 ? hubRoot.appletRoot.t("trendDown") : hubRoot.appletRoot.t("trendStable"));
                    if (streakChart.effectivePerSession) {
                        return hubRoot.appletRoot.t(
                            "forecastSessionsSummary",
                            Plasmoid.configuration.chartProjectionDays || 5,
                            fc.forecastAvg + " min",
                            trendLabel
                        );
                    }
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
