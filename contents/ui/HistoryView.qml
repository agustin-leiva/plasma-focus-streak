import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store

// Vertical session history log with mode & category filters, date/duration sorting,
// manual session creation (with category), inline editing, deletion, and Hub font scaling.
ColumnLayout {
    id: histRoot

    required property var appletRoot

    readonly property real fs: Math.max(0.75, Math.min(1.45, (Plasmoid.configuration.hubFontScale || 100) / 100.0))
    readonly property int smallPx: Math.max(9, Math.round(Kirigami.Theme.smallFont.pixelSize * fs))
    readonly property int basePx: Math.max(10, Math.round(Kirigami.Theme.defaultFont.pixelSize * fs))

    spacing: 6

    readonly property var visibleFilters: {
        var arr = [];
        if (Plasmoid.configuration.historyShowAll) arr.push({ id: "all", label: appletRoot.t("filterAll") });
        if (Plasmoid.configuration.historyShowTimer) arr.push({ id: "timer", label: appletRoot.t("modeTimer") });
        if (Plasmoid.configuration.historyShowPomodoro) arr.push({ id: "pomodoro", label: appletRoot.t("modePomodoro") });
        if (Plasmoid.configuration.historyShowStopwatch) arr.push({ id: "stopwatch", label: appletRoot.t("modeStopwatch") });
        if (arr.length === 0) arr.push({ id: "all", label: appletRoot.t("filterAll") });
        return arr;
    }

    readonly property string activeFilter: {
        var saved = Plasmoid.configuration.lastHistoryFilter || "all";
        for (var i = 0; i < visibleFilters.length; i++) {
            if (visibleFilters[i].id === saved) return saved;
        }
        return visibleFilters[0].id;
    }

    readonly property var categoryFilterOptions: {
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

    readonly property string activeCategoryFilter: {
        var saved = Plasmoid.configuration.lastHistoryCategory;
        if (saved === undefined || saved === null) return "__all__";
        for (var i = 0; i < categoryFilterOptions.length; i++) {
            if (categoryFilterOptions[i].value === saved) return saved;
        }
        return "__all__";
    }

    readonly property int activeCategoryFilterIndex: {
        for (var i = 0; i < categoryFilterOptions.length; i++) {
            if (categoryFilterOptions[i].value === activeCategoryFilter) return i;
        }
        return 0;
    }

    readonly property var formCategoryOptions: {
        var opts = [{ value: "", text: appletRoot.t("uncategorized") }];
        var cats = appletRoot.categoriesList;
        for (var i = 0; i < cats.length; i++) {
            opts.push({ value: cats[i].id, text: cats[i].name });
        }
        return opts;
    }

    readonly property string activeSort: Plasmoid.configuration.lastHistorySort || "date_desc"

    readonly property var sessionRows: Store.buildHistoryList(
        appletRoot.historyArr,
        activeFilter,
        activeSort,
        activeCategoryFilter,
        appletRoot.categoriesList
    )

    // Inline Add / Edit form state
    property bool editorOpen: false
    property int editingOrigIndex: -1
    property string formMode: "timer"
    property string formCategory: ""
    property string formDay: ""
    property int formMinutes: 25
    property int formSeconds: 0

    function findFormCatIdx(cid) {
        for (var i = 0; i < formCategoryOptions.length; i++) {
            if (formCategoryOptions[i].value === cid) return i;
        }
        return 0;
    }

    function openAddForm() {
        editingOrigIndex = -1;
        formMode = (activeFilter !== "all") ? activeFilter : (appletRoot.currentMode || "timer");
        formCategory = (activeCategoryFilter !== "__all__") ? activeCategoryFilter : (appletRoot.activeCatId || "");
        formDay = Store.dateToKey(new Date());
        formMinutes = 25;
        formSeconds = 0;
        dayInput.text = formDay;
        formCatCombo.currentIndex = findFormCatIdx(formCategory);
        editorOpen = true;
    }

    function openEditForm(rowObj) {
        editingOrigIndex = rowObj.origIndex;
        formMode = rowObj.mode || "timer";
        formCategory = rowObj.cat || "";
        formDay = rowObj.day || Store.dateToKey(new Date());
        formMinutes = Math.floor((rowObj.sec || 0) / 60);
        formSeconds = (rowObj.sec || 0) % 60;
        dayInput.text = formDay;
        formCatCombo.currentIndex = findFormCatIdx(formCategory);
        editorOpen = true;
    }

    function saveEditorForm() {
        var totalSec = Math.max(10, (minSpin.value * 60) + secSpin.value);
        var chosenMode = modeCombo.currentValue || formMode || "timer";
        var chosenCat = formCatCombo.currentValue !== undefined ? formCatCombo.currentValue : formCategory;
        var chosenDay = Store.normalizeDayKey(dayInput.text);
        var res = null;

        if (editingOrigIndex >= 0) {
            res = Store.updateSessionAt(
                Plasmoid.configuration.sessionsHistoryJson,
                editingOrigIndex,
                chosenMode,
                chosenDay,
                totalSec,
                appletRoot.streakRulesCfg,
                chosenCat,
                appletRoot.categoriesList
            );
        } else {
            res = Store.addManualSession(
                Plasmoid.configuration.sessionsHistoryJson,
                chosenMode,
                chosenDay,
                totalSec,
                appletRoot.streakRulesCfg,
                chosenCat,
                appletRoot.categoriesList
            );
        }

        if (res) {
            histRoot.appletRoot.commitSharedDataPatch({
                sessionsHistoryJson: res.historyJson,
                recordsJson: res.recordsJson
            });
        }
        editorOpen = false;
        editingOrigIndex = -1;
    }

    function removeEntry(origIdx) {
        var res = Store.deleteSessionAt(
            Plasmoid.configuration.sessionsHistoryJson,
            origIdx,
            appletRoot.streakRulesCfg,
            appletRoot.categoriesList
        );
        if (res) {
            histRoot.appletRoot.commitSharedDataPatch({
                sessionsHistoryJson: res.historyJson,
                recordsJson: res.recordsJson
            });
        }
        if (editingOrigIndex === origIdx) {
            editorOpen = false;
            editingOrigIndex = -1;
        }
    }

    function modeIconName(m) {
        if (m === "stopwatch") return "chronometer";
        if (m === "pomodoro") return "appointment-recurring";
        return "alarm-symbolic";
    }

    function modeDisplayName(m) {
        if (m === "stopwatch") return appletRoot.t("modeStopwatch");
        if (m === "pomodoro") return appletRoot.t("modePomodoro");
        return appletRoot.t("modeTimer");
    }

    // Sub-filter pills (All / Timer / Pomodoro / Stopwatch)
    RowLayout {
        Layout.fillWidth: true
        visible: histRoot.visibleFilters.length > 1
        spacing: 4

        Repeater {
            model: histRoot.visibleFilters

            delegate: PlasmaComponents.ToolButton {
                required property var modelData
                Layout.fillWidth: true
                checkable: true
                checked: histRoot.activeFilter === modelData.id
                text: modelData.label
                font.pixelSize: histRoot.smallPx
                onClicked: Plasmoid.configuration.lastHistoryFilter = modelData.id
            }
        }
    }

    // Category Filter + Sort controls + Manual Add button
    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        QQC2.ComboBox {
            Layout.preferredWidth: 135
            font.pixelSize: histRoot.smallPx
            model: histRoot.categoryFilterOptions
            textRole: "text"
            valueRole: "value"
            currentIndex: histRoot.activeCategoryFilterIndex
            onActivated: Plasmoid.configuration.lastHistoryCategory = currentValue
        }

        PlasmaComponents.ToolButton {
            readonly property bool isDateSort: histRoot.activeSort === "date_desc" || histRoot.activeSort === "date_asc"
            checkable: true
            checked: isDateSort
            icon.name: "view-calendar"
            text: histRoot.activeSort === "date_asc"
                ? ("↑ " + histRoot.appletRoot.t("histSortDateAsc"))
                : ("↓ " + histRoot.appletRoot.t("histSortDateDesc"))
            font.pixelSize: histRoot.smallPx
            onClicked: {
                Plasmoid.configuration.lastHistorySort = (histRoot.activeSort === "date_desc")
                    ? "date_asc"
                    : "date_desc";
            }
        }

        PlasmaComponents.ToolButton {
            readonly property bool isDurSort: histRoot.activeSort === "dur_desc" || histRoot.activeSort === "dur_asc"
            checkable: true
            checked: isDurSort
            icon.name: "chronometer"
            text: histRoot.activeSort === "dur_asc"
                ? ("↑ " + histRoot.appletRoot.t("histSortDurAsc"))
                : ("↓ " + histRoot.appletRoot.t("histSortDurDesc"))
            font.pixelSize: histRoot.smallPx
            onClicked: {
                Plasmoid.configuration.lastHistorySort = (histRoot.activeSort === "dur_desc")
                    ? "dur_asc"
                    : "dur_desc";
            }
        }

        Item { Layout.fillWidth: true }

        PlasmaComponents.Button {
            icon.name: histRoot.editorOpen && histRoot.editingOrigIndex === -1 ? "dialog-cancel" : "list-add"
            text: histRoot.editorOpen && histRoot.editingOrigIndex === -1
                ? histRoot.appletRoot.t("histCancelBtn")
                : histRoot.appletRoot.t("histAddBtn")
            font.pixelSize: histRoot.smallPx
            onClicked: {
                if (histRoot.editorOpen && histRoot.editingOrigIndex === -1) {
                    histRoot.editorOpen = false;
                } else {
                    histRoot.openAddForm();
                }
            }
        }
    }

    // Collapsible Manual Add / Edit Session Card
    Rectangle {
        Layout.fillWidth: true
        visible: histRoot.editorOpen
        implicitHeight: editorCol.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.10)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.38)

        ColumnLayout {
            id: editorCol
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: 6

            PlasmaComponents.Label {
                text: histRoot.editingOrigIndex >= 0
                    ? histRoot.appletRoot.t("histEditTitle")
                    : histRoot.appletRoot.t("histAddTitle")
                font.weight: Font.DemiBold
                font.pixelSize: histRoot.smallPx
            }

            // Row 1: Mode + Category + Date
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                QQC2.ComboBox {
                    id: modeCombo
                    Layout.preferredWidth: 106
                    font.pixelSize: histRoot.smallPx
                    model: [
                        { value: "timer", text: histRoot.appletRoot.t("modeTimer") },
                        { value: "pomodoro", text: histRoot.appletRoot.t("modePomodoro") },
                        { value: "stopwatch", text: histRoot.appletRoot.t("modeStopwatch") }
                    ]
                    textRole: "text"
                    valueRole: "value"
                    currentIndex: histRoot.formMode === "pomodoro" ? 1 : (histRoot.formMode === "stopwatch" ? 2 : 0)
                    onActivated: histRoot.formMode = currentValue
                }

                QQC2.ComboBox {
                    id: formCatCombo
                    Layout.preferredWidth: 118
                    font.pixelSize: histRoot.smallPx
                    model: histRoot.formCategoryOptions
                    textRole: "text"
                    valueRole: "value"
                    onActivated: histRoot.formCategory = currentValue
                }

                QQC2.TextField {
                    id: dayInput
                    Layout.fillWidth: true
                    placeholderText: "YYYY-MM-DD"
                    text: histRoot.formDay
                    font.pixelSize: histRoot.smallPx
                    font.features: ({ "tnum": 1 })
                }

                PlasmaComponents.ToolButton {
                    text: "-1d"
                    font.pixelSize: histRoot.smallPx
                    onClicked: dayInput.text = Store.shiftDayKey(dayInput.text, -1)
                }

                PlasmaComponents.ToolButton {
                    text: histRoot.appletRoot.t("histTodayBtn")
                    font.pixelSize: histRoot.smallPx
                    onClicked: dayInput.text = Store.dateToKey(new Date())
                }
            }

            // Row 2: Minutes + Seconds + Cancel / Save
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                PlasmaComponents.SpinBox {
                    id: minSpin
                    from: 0
                    to: 600
                    value: histRoot.formMinutes
                }
                PlasmaComponents.Label {
                    text: histRoot.appletRoot.t("histMinShort")
                    font.pixelSize: histRoot.smallPx
                }

                PlasmaComponents.SpinBox {
                    id: secSpin
                    from: 0
                    to: 59
                    value: histRoot.formSeconds
                }
                PlasmaComponents.Label {
                    text: histRoot.appletRoot.t("histSecShort")
                    font.pixelSize: histRoot.smallPx
                }

                Item { Layout.fillWidth: true }

                PlasmaComponents.ToolButton {
                    icon.name: "dialog-cancel"
                    onClicked: {
                        histRoot.editorOpen = false;
                        histRoot.editingOrigIndex = -1;
                    }
                }

                PlasmaComponents.Button {
                    icon.name: "document-save"
                    text: histRoot.appletRoot.t("histSaveBtn")
                    font.pixelSize: histRoot.smallPx
                    onClicked: histRoot.saveEditorForm()
                }
            }
        }
    }

    // Vertical scrollable list of session records
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        ListView {
            id: historyListView
            anchors.fill: parent
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: histRoot.sessionRows

            QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                policy: QQC2.ScrollBar.AsNeeded
            }

            delegate: Rectangle {
                required property var modelData
                width: historyListView.width - (historyListView.contentHeight > historyListView.height ? 10 : 0)
                height: Math.max(36, Math.round(34 * histRoot.fs))
                radius: Kirigami.Units.cornerRadius
                color: (histRoot.editorOpen && histRoot.editingOrigIndex === modelData.origIndex)
                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                    : Qt.alpha(Kirigami.Theme.textColor, 0.06)
                border.width: 1
                border.color: (histRoot.editorOpen && histRoot.editingOrigIndex === modelData.origIndex)
                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.5)
                    : Qt.alpha(Kirigami.Theme.textColor, 0.10)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 4
                    spacing: 6

                    Kirigami.Icon {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        source: histRoot.modeIconName(modelData.mode)
                    }

                    PlasmaComponents.Label {
                        text: modelData.day
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: histRoot.smallPx
                        opacity: 0.85
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: histRoot.modeDisplayName(modelData.mode) + " · "
                            + Store.getCategoryName(histRoot.appletRoot.categoriesList, modelData.cat, histRoot.appletRoot.t("uncategorized"))
                        elide: Text.ElideRight
                        font.pixelSize: histRoot.smallPx
                        opacity: 0.75
                    }

                    PlasmaComponents.Label {
                        text: Engine.formatDuration(modelData.sec, false)
                        font.features: ({ "tnum": 1 })
                        font.weight: Font.Bold
                        font.pixelSize: histRoot.basePx
                    }

                    PlasmaComponents.ToolButton {
                        icon.name: "document-edit"
                        implicitWidth: 26
                        implicitHeight: 26
                        onClicked: histRoot.openEditForm(modelData)
                    }

                    PlasmaComponents.ToolButton {
                        icon.name: "edit-delete-remove"
                        implicitWidth: 26
                        implicitHeight: 26
                        onClicked: histRoot.removeEntry(modelData.origIndex)
                    }
                }
            }
        }

        PlasmaComponents.Label {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.largeSpacing * 2
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: histRoot.sessionRows.length === 0
            text: histRoot.appletRoot.t("histEmpty")
            opacity: 0.65
            font.pixelSize: histRoot.smallPx
        }
    }
}
