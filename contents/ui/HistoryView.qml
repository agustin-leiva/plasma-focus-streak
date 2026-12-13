import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/TimerEngine.js" as Engine
import "../code/StreakStore.js" as Store

// Vertical session history log with mode sub-filters, date/duration sorting,
// manual session creation, inline editing, and deletion.
ColumnLayout {
    id: histRoot

    required property var appletRoot

    spacing: 6

    readonly property var visibleFilters: {
        var arr = [];
        if (Plasmoid.configuration.historyShowAll) {
            arr.push({ id: "all", label: appletRoot.t("filterAll") });
        }
        if (Plasmoid.configuration.historyShowTimer) {
            arr.push({ id: "timer", label: appletRoot.t("modeTimer") });
        }
        if (Plasmoid.configuration.historyShowPomodoro) {
            arr.push({ id: "pomodoro", label: appletRoot.t("modePomodoro") });
        }
        if (Plasmoid.configuration.historyShowStopwatch) {
            arr.push({ id: "stopwatch", label: appletRoot.t("modeStopwatch") });
        }
        if (arr.length === 0) {
            arr.push({ id: "all", label: appletRoot.t("filterAll") });
        }
        return arr;
    }

    readonly property string activeFilter: {
        var saved = Plasmoid.configuration.lastHistoryFilter || "all";
        for (var i = 0; i < visibleFilters.length; i++) {
            if (visibleFilters[i].id === saved) return saved;
        }
        return visibleFilters[0].id;
    }

    readonly property string activeSort: Plasmoid.configuration.lastHistorySort || "date_desc"

    readonly property var sessionRows: Store.buildHistoryList(
        appletRoot.historyArr,
        activeFilter,
        activeSort
    )

    // Inline Add / Edit form state
    property bool editorOpen: false
    property int editingOrigIndex: -1   // -1 = adding new manual session, >= 0 = editing existing session
    property string formMode: "timer"
    property string formDay: ""
    property int formMinutes: 25
    property int formSeconds: 0

    function openAddForm() {
        editingOrigIndex = -1;
        formMode = (activeFilter !== "all") ? activeFilter : (appletRoot.currentMode || "timer");
        formDay = Store.dateToKey(new Date());
        formMinutes = 25;
        formSeconds = 0;
        dayInput.text = formDay;
        editorOpen = true;
    }

    function openEditForm(rowObj) {
        editingOrigIndex = rowObj.origIndex;
        formMode = rowObj.mode || "timer";
        formDay = rowObj.day || Store.dateToKey(new Date());
        formMinutes = Math.floor((rowObj.sec || 0) / 60);
        formSeconds = (rowObj.sec || 0) % 60;
        dayInput.text = formDay;
        editorOpen = true;
    }

    function saveEditorForm() {
        var totalSec = Math.max(10, (minSpin.value * 60) + secSpin.value);
        var chosenMode = modeCombo.currentValue || formMode || "timer";
        var chosenDay = Store.normalizeDayKey(dayInput.text);
        var res = null;

        if (editingOrigIndex >= 0) {
            res = Store.updateSessionAt(
                Plasmoid.configuration.sessionsHistoryJson,
                editingOrigIndex,
                chosenMode,
                chosenDay,
                totalSec,
                appletRoot.streakRulesCfg
            );
        } else {
            res = Store.addManualSession(
                Plasmoid.configuration.sessionsHistoryJson,
                chosenMode,
                chosenDay,
                totalSec,
                appletRoot.streakRulesCfg
            );
        }

        if (res) {
            Plasmoid.configuration.sessionsHistoryJson = res.historyJson;
            Plasmoid.configuration.recordsJson = res.recordsJson;
        }
        editorOpen = false;
        editingOrigIndex = -1;
    }

    function removeEntry(origIdx) {
        var res = Store.deleteSessionAt(
            Plasmoid.configuration.sessionsHistoryJson,
            origIdx,
            appletRoot.streakRulesCfg
        );
        if (res) {
            Plasmoid.configuration.sessionsHistoryJson = res.historyJson;
            Plasmoid.configuration.recordsJson = res.recordsJson;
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

    // Sub-filter pills (All / Timer / Pomodoro / Stopwatch — remembers last opened!)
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
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                onClicked: Plasmoid.configuration.lastHistoryFilter = modelData.id
            }
        }
    }

    // Sort controls + Manual Add button
    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        // Sort by Date toggle
        PlasmaComponents.ToolButton {
            readonly property bool isDateSort: histRoot.activeSort === "date_desc" || histRoot.activeSort === "date_asc"
            checkable: true
            checked: isDateSort
            icon.name: "view-calendar"
            text: histRoot.activeSort === "date_asc"
                ? ("↑ " + histRoot.appletRoot.t("histSortDateAsc"))
                : ("↓ " + histRoot.appletRoot.t("histSortDateDesc"))
            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            onClicked: {
                Plasmoid.configuration.lastHistorySort = (histRoot.activeSort === "date_desc")
                    ? "date_asc"
                    : "date_desc";
            }
        }

        // Sort by Duration toggle
        PlasmaComponents.ToolButton {
            readonly property bool isDurSort: histRoot.activeSort === "dur_desc" || histRoot.activeSort === "dur_asc"
            checkable: true
            checked: isDurSort
            icon.name: "chronometer"
            text: histRoot.activeSort === "dur_asc"
                ? ("↑ " + histRoot.appletRoot.t("histSortDurAsc"))
                : ("↓ " + histRoot.appletRoot.t("histSortDurDesc"))
            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            onClicked: {
                Plasmoid.configuration.lastHistorySort = (histRoot.activeSort === "dur_desc")
                    ? "dur_asc"
                    : "dur_desc";
            }
        }

        Item { Layout.fillWidth: true }

        // Add Manual Session button
        PlasmaComponents.Button {
            icon.name: histRoot.editorOpen && histRoot.editingOrigIndex === -1 ? "dialog-cancel" : "list-add"
            text: histRoot.editorOpen && histRoot.editingOrigIndex === -1
                ? histRoot.appletRoot.t("histCancelBtn")
                : histRoot.appletRoot.t("histAddBtn")
            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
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
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }

            // Row 1: Mode selector + Date field with -1d / Today / +1d quick steppers
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                QQC2.ComboBox {
                    id: modeCombo
                    Layout.preferredWidth: 118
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

                QQC2.TextField {
                    id: dayInput
                    Layout.fillWidth: true
                    placeholderText: "YYYY-MM-DD"
                    text: histRoot.formDay
                    font.features: ({ "tnum": 1 })
                }

                PlasmaComponents.ToolButton {
                    text: "-1d"
                    implicitWidth: 30
                    onClicked: dayInput.text = Store.shiftDayKey(dayInput.text, -1)
                }

                PlasmaComponents.ToolButton {
                    text: histRoot.appletRoot.t("histTodayBtn")
                    onClicked: dayInput.text = Store.dateToKey(new Date())
                }

                PlasmaComponents.ToolButton {
                    text: "+1d"
                    implicitWidth: 30
                    onClicked: dayInput.text = Store.shiftDayKey(dayInput.text, 1)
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
                    font: Kirigami.Theme.smallFont
                }

                PlasmaComponents.SpinBox {
                    id: secSpin
                    from: 0
                    to: 59
                    value: histRoot.formSeconds
                }
                PlasmaComponents.Label {
                    text: histRoot.appletRoot.t("histSecShort")
                    font: Kirigami.Theme.smallFont
                }

                Item { Layout.fillWidth: true }

                PlasmaComponents.ToolButton {
                    icon.name: "dialog-cancel"
                    PlasmaComponents.ToolTip.text: histRoot.appletRoot.t("histCancelBtn")
                    PlasmaComponents.ToolTip.visible: hovered
                    onClicked: {
                        histRoot.editorOpen = false;
                        histRoot.editingOrigIndex = -1;
                    }
                }

                PlasmaComponents.Button {
                    icon.name: "document-save"
                    text: histRoot.appletRoot.t("histSaveBtn")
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
                height: 36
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
                    spacing: 8

                    Kirigami.Icon {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        source: histRoot.modeIconName(modelData.mode)
                    }

                    PlasmaComponents.Label {
                        text: modelData.day
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        opacity: 0.82
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: histRoot.modeDisplayName(modelData.mode)
                        elide: Text.ElideRight
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        opacity: 0.72
                    }

                    PlasmaComponents.Label {
                        text: Engine.formatDuration(modelData.sec, false)
                        font.features: ({ "tnum": 1 })
                        font.weight: Font.Bold
                    }

                    PlasmaComponents.ToolButton {
                        icon.name: "document-edit"
                        implicitWidth: 26
                        implicitHeight: 26
                        PlasmaComponents.ToolTip.text: histRoot.appletRoot.t("histEditTitle")
                        PlasmaComponents.ToolTip.visible: hovered
                        onClicked: histRoot.openEditForm(modelData)
                    }

                    PlasmaComponents.ToolButton {
                        icon.name: "edit-delete-remove"
                        implicitWidth: 26
                        implicitHeight: 26
                        PlasmaComponents.ToolTip.text: histRoot.appletRoot.t("removePreset")
                        PlasmaComponents.ToolTip.visible: hovered
                        onClicked: histRoot.removeEntry(modelData.origIndex)
                    }
                }
            }
        }

        // Empty state placeholder
        PlasmaComponents.Label {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.largeSpacing * 2
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: histRoot.sessionRows.length === 0
            text: histRoot.appletRoot.t("histEmpty")
            opacity: 0.65
            font: Kirigami.Theme.smallFont
        }
    }
}
