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

    property string cfg_language: "auto"

    function t(key) {
        var lang = cfg_language;
        if (lang === "auto" && typeof Plasmoid !== "undefined" && Plasmoid && Plasmoid.configuration) {
            lang = Plasmoid.configuration.language || "auto";
        }
        return I18n.tr(key, lang);
    }

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: allowPauseCheck
            Kirigami.FormData.label: cfgModes.t("cfgStopwatchPause")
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

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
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
            Kirigami.FormData.label: cfgModes.t("cfgAutoStartBreak")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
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
    }
}
