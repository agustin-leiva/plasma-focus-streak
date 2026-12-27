import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

import "../../code/I18n.js" as I18n
import "../../code/StreakStore.js" as Store

KCMUtils.SimpleKCM {
    id: cfgModes

    property alias cfg_stopwatchAllowPause: allowPauseCheck.checked
    property string cfg_stopwatchProgressTarget: "record"
    property alias cfg_stopwatchGoalMinutes: goalSpin.value
    property string cfg_breakMode: "proportional"
    property alias cfg_flowRatio: flowRatioSpin.value
    property alias cfg_fixedBreakMinutes: fixedBreakSpin.value
    property alias cfg_autoStartBreak: autoStartBreakCheck.checked
    property alias cfg_pomodoroLongBreakMinutes: pomoLongSpin.value
    property alias cfg_pomodoroCyclesBeforeLong: pomoCyclesSpin.value

    property string cfg_stopwatchSavePolicy: "all"
    property alias cfg_stopwatchMinSaveMinutes: swMinSaveSpin.value
    property string cfg_countdownSavePolicy: "all"
    property alias cfg_countdownMinSaveMinutes: cdMinSaveSpin.value

    property string cfg_categoriesJson: "[]"
    property string cfg_sessionsHistoryJson: "[]"
    readonly property var categoriesModel: Store.parseCategories(cfg_categoriesJson)

    property string cfg_language: "auto"

    function t(key) {
        var lang = cfg_language;
        if (lang === "auto" && typeof Plasmoid !== "undefined" && Plasmoid && Plasmoid.configuration) {
            lang = Plasmoid.configuration.language || "auto";
        }
        return I18n.tr(key, lang);
    }

    Kirigami.FormLayout {
        // ==================== STOPWATCH ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgModes.t("cfgSectionStopwatchMode")
        }

        QQC2.CheckBox {
            id: allowPauseCheck
            text: cfgModes.t("cfgPauseShort")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgModes.t("cfgStopwatchTarget")
            model: [
                { value: "record", text: cfgModes.t("cfgTargetRecord") },
                { value: "goal", text: cfgModes.t("cfgTargetGoal") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgModes.cfg_stopwatchProgressTarget === "goal" ? 1 : 0
            onActivated: cfgModes.cfg_stopwatchProgressTarget = currentValue
        }

        QQC2.SpinBox {
            id: goalSpin
            from: 1
            to: 480
            Kirigami.FormData.label: cfgModes.t("cfgStopwatchGoal")
        }

        // ==================== BREAKS ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgModes.t("cfgSectionBreaksMode")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgModes.t("cfgBreakMode")
            model: [
                { value: "proportional", text: cfgModes.t("cfgBreakProp") },
                { value: "fixed", text: cfgModes.t("cfgBreakFixed") },
                { value: "none", text: cfgModes.t("cfgBreakNone") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgModes.cfg_breakMode === "fixed" ? 1 : (cfgModes.cfg_breakMode === "none" ? 2 : 0)
            onActivated: cfgModes.cfg_breakMode = currentValue
        }

        QQC2.SpinBox {
            id: flowRatioSpin
            from: 2
            to: 12
            enabled: cfgModes.cfg_breakMode === "proportional"
            Kirigami.FormData.label: cfgModes.t("cfgFlowRatio")
        }

        QQC2.SpinBox {
            id: fixedBreakSpin
            from: 1
            to: 90
            enabled: cfgModes.cfg_breakMode === "fixed"
            Kirigami.FormData.label: cfgModes.t("cfgFixedBreakMin")
        }

        QQC2.CheckBox {
            id: autoStartBreakCheck
            enabled: cfgModes.cfg_breakMode !== "none"
            text: cfgModes.t("cfgAutoBreakShort")
        }

        // ==================== POMODORO ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgModes.t("cfgSectionPomodoroMode")
        }

        QQC2.SpinBox {
            id: pomoLongSpin
            from: 5
            to: 90
            Kirigami.FormData.label: cfgModes.t("cfgPomodoroLong")
        }

        QQC2.SpinBox {
            id: pomoCyclesSpin
            from: 2
            to: 10
            Kirigami.FormData.label: cfgModes.t("cfgPomodoroCycles")
        }

        // ==================== SESSION SAVE RULES ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgModes.t("cfgGroupSaveRules")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgModes.t("cfgSwSavePolicy")
            model: [
                { value: "all", text: cfgModes.t("cfgSaveAll") },
                { value: "min_duration", text: cfgModes.t("cfgSaveMinDur") },
                { value: "beat_category_record", text: cfgModes.t("cfgSaveBeatCat") },
                { value: "beat_global_record", text: cfgModes.t("cfgSaveBeatGlobal") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgModes.cfg_stopwatchSavePolicy === "min_duration"
                ? 1
                : (cfgModes.cfg_stopwatchSavePolicy === "beat_category_record"
                    ? 2
                    : (cfgModes.cfg_stopwatchSavePolicy === "beat_global_record" ? 3 : 0))
            onActivated: cfgModes.cfg_stopwatchSavePolicy = currentValue
        }

        QQC2.SpinBox {
            id: swMinSaveSpin
            from: 1
            to: 240
            visible: cfgModes.cfg_stopwatchSavePolicy === "min_duration"
            Kirigami.FormData.label: cfgModes.t("cfgMinSaveMin")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgModes.t("cfgCdSavePolicy")
            model: [
                { value: "all", text: cfgModes.t("cfgSaveAll") },
                { value: "min_duration", text: cfgModes.t("cfgSaveMinDur") },
                { value: "completed_only", text: cfgModes.t("cfgSaveCompletedOnly") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgModes.cfg_countdownSavePolicy === "min_duration"
                ? 1
                : (cfgModes.cfg_countdownSavePolicy === "completed_only" ? 2 : 0)
            onActivated: cfgModes.cfg_countdownSavePolicy = currentValue
        }

        QQC2.SpinBox {
            id: cdMinSaveSpin
            from: 1
            to: 240
            visible: cfgModes.cfg_countdownSavePolicy === "min_duration"
            Kirigami.FormData.label: cfgModes.t("cfgMinSaveMin")
        }

        // ==================== CATEGORIES ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgModes.t("cfgSectionCategories")
        }

        ColumnLayout {
            Layout.fillWidth: true
            Kirigami.FormData.label: cfgModes.t("categoriesHeader") + ":"
            spacing: 6

            QQC2.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.75
                font: Kirigami.Theme.smallFont
                text: cfgModes.t("cfgCategoriesHint")
            }

            QQC2.Label {
                visible: cfgModes.categoriesModel.length === 0
                opacity: 0.65
                font: Kirigami.Theme.smallFont
                text: cfgModes.t("cfgCategoriesEmpty")
            }

            Repeater {
                model: cfgModes.categoriesModel

                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 4

                    QQC2.TextField {
                        id: catEditField
                        Layout.fillWidth: true
                        text: modelData.name
                        placeholderText: cfgModes.t("renameCategoryPlaceholder")
                        onAccepted: {
                            var ren = Store.renameCategory(cfgModes.cfg_categoriesJson, modelData.id, text);
                            if (ren) cfgModes.cfg_categoriesJson = ren;
                        }
                    }

                    QQC2.ToolButton {
                        icon.name: "dialog-ok-apply"
                        enabled: catEditField.text.trim().length > 0 && catEditField.text.trim() !== modelData.name
                        QQC2.ToolTip.text: cfgModes.t("renameBtn")
                        QQC2.ToolTip.visible: hovered
                        onClicked: {
                            var ren = Store.renameCategory(cfgModes.cfg_categoriesJson, modelData.id, catEditField.text);
                            if (ren) cfgModes.cfg_categoriesJson = ren;
                        }
                    }

                    QQC2.ToolButton {
                        icon.name: "edit-delete-remove"
                        QQC2.ToolTip.text: cfgModes.t("deleteCategoryTip")
                        QQC2.ToolTip.visible: hovered
                        onClicked: {
                            var del = Store.deleteCategory(cfgModes.cfg_categoriesJson, cfgModes.cfg_sessionsHistoryJson, modelData.id);
                            if (del) {
                                cfgModes.cfg_categoriesJson = del.categoriesJson;
                                cfgModes.cfg_sessionsHistoryJson = del.historyJson;
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                QQC2.TextField {
                    id: newCatInput
                    Layout.fillWidth: true
                    placeholderText: cfgModes.t("newCategoryPlaceholder")
                    onAccepted: {
                        var added = Store.addCategory(cfgModes.cfg_categoriesJson, text);
                        if (added) {
                            cfgModes.cfg_categoriesJson = added.categoriesJson;
                            newCatInput.text = "";
                        }
                    }
                }

                QQC2.Button {
                    icon.name: "list-add"
                    text: cfgModes.t("addCategoryBtn")
                    enabled: newCatInput.text.trim().length > 0
                    onClicked: {
                        var added = Store.addCategory(cfgModes.cfg_categoriesJson, newCatInput.text);
                        if (added) {
                            cfgModes.cfg_categoriesJson = added.categoriesJson;
                            newCatInput.text = "";
                        }
                    }
                }
            }
        }
    }
}
