import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

import "../../code/I18n.js" as I18n
import "../../code/StreakStore.js" as Store

KCMUtils.SimpleKCM {
    id: cfgStreaks

    property string cfg_timerStreakRule: "minutes"
    property alias cfg_timerStreakMinMinutes: timerMinSpin.value
    property alias cfg_timerStreakMinSessions: timerSessSpin.value

    property string cfg_pomodoroStreakRule: "cycles"
    property alias cfg_pomodoroStreakMinCycles: pomoCyclesSpin.value
    property alias cfg_pomodoroStreakMinMinutes: pomoMinSpin.value

    property string cfg_stopwatchStreakRule: "extended"
    property alias cfg_stopwatchStreakExtendedMin: swExtendedSpin.value
    property alias cfg_stopwatchStreakMinMinutes: swMinSpin.value

    property alias cfg_chartWindowDays: windowSpin.value
    property alias cfg_chartProjectionDays: projSpin.value
    property string cfg_chartFitMode: "auto"
    property string cfg_chartGranularity: "auto"

    property string cfg_sessionsHistoryJson: "[]"
    property string cfg_recordsJson: "{\"stopwatchMaxSec\":0,\"bestStreakTimer\":0,\"bestStreakPomodoro\":0,\"bestStreakStopwatch\":0,\"bestStreakAll\":0}"

    property string cfg_language: "auto"

    function t(key) {
        var lang = cfg_language;
        if (lang === "auto" && typeof Plasmoid !== "undefined" && Plasmoid && Plasmoid.configuration) {
            lang = Plasmoid.configuration.language || "auto";
        }
        return I18n.tr(key, lang);
    }

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgStreaks.t("cfgSectionStreakRules")
        }

        // Timer streak rule
        QQC2.ComboBox {
            Kirigami.FormData.label: cfgStreaks.t("cfgTimerRule")
            model: [
                { value: "minutes", text: cfgStreaks.t("cfgRuleMinutes") },
                { value: "sessions", text: cfgStreaks.t("cfgRuleSessions") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgStreaks.cfg_timerStreakRule === "sessions" ? 1 : 0
            onActivated: cfgStreaks.cfg_timerStreakRule = currentValue
        }

        QQC2.SpinBox {
            id: timerMinSpin
            from: 5
            to: 600
            visible: cfgStreaks.cfg_timerStreakRule === "minutes"
            Kirigami.FormData.label: cfgStreaks.t("cfgMinMinutes")
        }

        QQC2.SpinBox {
            id: timerSessSpin
            from: 1
            to: 30
            visible: cfgStreaks.cfg_timerStreakRule === "sessions"
            Kirigami.FormData.label: cfgStreaks.t("cfgMinSessions")
        }

        // Pomodoro streak rule
        QQC2.ComboBox {
            Kirigami.FormData.label: cfgStreaks.t("cfgPomodoroRule")
            model: [
                { value: "cycles", text: cfgStreaks.t("cfgRuleSessions") },
                { value: "minutes", text: cfgStreaks.t("cfgRuleMinutes") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgStreaks.cfg_pomodoroStreakRule === "minutes" ? 1 : 0
            onActivated: cfgStreaks.cfg_pomodoroStreakRule = currentValue
        }

        QQC2.SpinBox {
            id: pomoCyclesSpin
            from: 1
            to: 30
            visible: cfgStreaks.cfg_pomodoroStreakRule === "cycles"
            Kirigami.FormData.label: cfgStreaks.t("cfgMinSessions")
        }

        QQC2.SpinBox {
            id: pomoMinSpin
            from: 10
            to: 600
            visible: cfgStreaks.cfg_pomodoroStreakRule === "minutes"
            Kirigami.FormData.label: cfgStreaks.t("cfgMinMinutes")
        }

        // Stopwatch streak rule (extended continuous focus vs daily minutes)
        QQC2.ComboBox {
            Kirigami.FormData.label: cfgStreaks.t("cfgStopwatchRule")
            model: [
                { value: "extended", text: cfgStreaks.t("cfgRuleExtended") },
                { value: "minutes", text: cfgStreaks.t("cfgRuleMinutes") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgStreaks.cfg_stopwatchStreakRule === "minutes" ? 1 : 0
            onActivated: cfgStreaks.cfg_stopwatchStreakRule = currentValue
        }

        QQC2.SpinBox {
            id: swExtendedSpin
            from: 5
            to: 360
            visible: cfgStreaks.cfg_stopwatchStreakRule === "extended"
            Kirigami.FormData.label: cfgStreaks.t("cfgExtendedMin")
        }

        QQC2.SpinBox {
            id: swMinSpin
            from: 5
            to: 600
            visible: cfgStreaks.cfg_stopwatchStreakRule === "minutes"
            Kirigami.FormData.label: cfgStreaks.t("cfgMinMinutes")
        }

        // Forecast chart settings
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgStreaks.t("cfgSectionForecastChart")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgStreaks.t("cfgChartGranularity")
            model: [
                { value: "auto", text: cfgStreaks.t("granAuto") },
                { value: "daily", text: cfgStreaks.t("granDaily") },
                { value: "session", text: cfgStreaks.t("granSession") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgStreaks.cfg_chartGranularity === "daily" ? 1 : (cfgStreaks.cfg_chartGranularity === "session" ? 2 : 0)
            onActivated: cfgStreaks.cfg_chartGranularity = currentValue
        }

        QQC2.SpinBox {
            id: windowSpin
            from: 7
            to: 60
            Kirigami.FormData.label: cfgStreaks.t("cfgChartWindow")
        }

        QQC2.SpinBox {
            id: projSpin
            from: 2
            to: 14
            Kirigami.FormData.label: cfgStreaks.t("cfgForecastDays")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgStreaks.t("cfgDefaultFit")
            model: [
                { value: "auto", text: cfgStreaks.t("fitAuto") },
                { value: "linear", text: cfgStreaks.t("fitLinear") },
                { value: "curve", text: cfgStreaks.t("fitCurve") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgStreaks.cfg_chartFitMode === "linear" ? 1 : (cfgStreaks.cfg_chartFitMode === "curve" ? 2 : 0)
            onActivated: cfgStreaks.cfg_chartFitMode = currentValue
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgStreaks.t("cfgSectionHistoryTools")
        }

        QQC2.Button {
            icon.name: "office-chart-line"
            text: cfgStreaks.t("cfgSeedDemo")
            onClicked: {
                var sample = Store.generateSampleHistory();
                cfgStreaks.cfg_sessionsHistoryJson = JSON.stringify(sample);
                cfgStreaks.cfg_recordsJson = JSON.stringify({
                    stopwatchMaxSec: 2820,
                    bestStreakTimer: 4,
                    bestStreakPomodoro: 5,
                    bestStreakStopwatch: 6,
                    bestStreakAll: 11
                });
            }
        }

        QQC2.Button {
            icon.name: "edit-clear-history"
            text: cfgStreaks.t("cfgClearHistory")
            onClicked: {
                cfgStreaks.cfg_sessionsHistoryJson = "[]";
                cfgStreaks.cfg_recordsJson = "{\"stopwatchMaxSec\":0,\"bestStreakTimer\":0,\"bestStreakPomodoro\":0,\"bestStreakStopwatch\":0,\"bestStreakAll\":0}";
            }
        }
    }
}
