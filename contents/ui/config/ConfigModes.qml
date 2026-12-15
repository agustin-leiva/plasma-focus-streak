import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

import "../../code/I18n.js" as I18n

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
    }
}
