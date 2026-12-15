import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCMUtils
import org.kde.kirigami as Kirigami

import "../../code/I18n.js" as I18n

KCMUtils.SimpleKCM {
    id: cfgAppear

    property string cfg_language: "auto"

    // Panel Bar appearance
    property alias cfg_panelIconProgressRing: panelRingCheck.checked
    property alias cfg_panelIconSize: panelIconSizeSpin.value
    property string cfg_panelIconSide: "left"
    property string cfg_panelBarPosition: "bottom"
    property alias cfg_panelBarWidthPercent: panelBarLenSpin.value
    property alias cfg_panelBarThickness: panelBarThickSpin.value
    property alias cfg_panelBarOpacity: panelBarOpSpin.value
    property string cfg_panelBarColor: ""
    property alias cfg_panelTimeFontScale: panelTimeScaleSpin.value
    property alias cfg_panelTimeBold: panelTimeBoldCheck.checked
    property string cfg_panelTimeColor: ""

    // Minimal Window appearance
    property string cfg_windowBarPosition: "bottom"
    property alias cfg_windowProgressBarWidthPercent: winBarLenSpin.value
    property alias cfg_windowProgressBarThickness: winBarThickSpin.value
    property alias cfg_windowBarOpacity: winBarOpSpin.value
    property string cfg_windowBarColor: ""
    property alias cfg_windowTimeFontScale: winTimeScaleSpin.value
    property alias cfg_windowTimeBold: winTimeBoldCheck.checked
    property string cfg_windowTimeColor: ""

    // Hub View typography
    property alias cfg_hubFontScale: hubFontScaleSpin.value

    property string activeColorTarget: ""

    function t(key) {
        var lang = cfg_language;
        if (lang === "auto" && typeof Plasmoid !== "undefined" && Plasmoid && Plasmoid.configuration) {
            lang = Plasmoid.configuration.language || "auto";
        }
        return I18n.tr(key, lang);
    }

    function openPickerFor(targetKey, currentHex) {
        activeColorTarget = targetKey;
        colorDialog.selectedColor = (currentHex && currentHex.length > 0) ? currentHex : Kirigami.Theme.highlightColor;
        colorDialog.open();
    }

    ColorDialog {
        id: colorDialog
        onAccepted: {
            var hex = String(selectedColor);
            if (cfgAppear.activeColorTarget === "panelBar") cfgAppear.cfg_panelBarColor = hex;
            else if (cfgAppear.activeColorTarget === "panelTime") cfgAppear.cfg_panelTimeColor = hex;
            else if (cfgAppear.activeColorTarget === "winBar") cfgAppear.cfg_windowBarColor = hex;
            else if (cfgAppear.activeColorTarget === "winTime") cfgAppear.cfg_windowTimeColor = hex;
        }
    }

    component ColorPickerRow: RowLayout {
        id: cpRow
        property string colorHex: ""
        property color fallbackColor: Kirigami.Theme.highlightColor
        signal pickRequested()
        signal resetRequested()

        spacing: 6

        Rectangle {
            width: 24
            height: 24
            radius: 4
            color: (cpRow.colorHex && cpRow.colorHex.length > 0) ? cpRow.colorHex : cpRow.fallbackColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.35)
        }

        QQC2.Button {
            text: (cpRow.colorHex && cpRow.colorHex.length > 0) ? cpRow.colorHex : cfgAppear.t("cfgThemeDefaultColor")
            onClicked: cpRow.pickRequested()
        }

        QQC2.ToolButton {
            visible: cpRow.colorHex && cpRow.colorHex.length > 0
            icon.name: "edit-undo"
            QQC2.ToolTip.text: cfgAppear.t("cfgResetColor")
            QQC2.ToolTip.visible: hovered
            onClicked: cpRow.resetRequested()
        }
    }

    Kirigami.FormLayout {
        // ==================== PANEL BAR STYLE ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgAppear.t("cfgPanelStyleSection")
        }

        QQC2.CheckBox {
            id: panelRingCheck
            Kirigami.FormData.label: cfgAppear.t("cfgItemClockIcon") + ":"
            text: cfgAppear.t("cfgClockRingShort")
        }

        QQC2.SpinBox {
            id: panelIconSizeSpin
            from: 12
            to: 48
            Kirigami.FormData.label: cfgAppear.t("cfgPanelIconSize")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgAppear.t("cfgPanelIconSide")
            model: [
                { value: "left", text: cfgAppear.t("cfgSideLeft") },
                { value: "right", text: cfgAppear.t("cfgSideRight") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgAppear.cfg_panelIconSide === "right" ? 1 : 0
            onActivated: cfgAppear.cfg_panelIconSide = currentValue
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgAppear.t("cfgBarPosition")
            model: [
                { value: "bottom", text: cfgAppear.t("cfgPosBottom") },
                { value: "center", text: cfgAppear.t("cfgPosCenter") },
                { value: "top", text: cfgAppear.t("cfgPosTop") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgAppear.cfg_panelBarPosition === "center" ? 1 : (cfgAppear.cfg_panelBarPosition === "top" ? 2 : 0)
            onActivated: cfgAppear.cfg_panelBarPosition = currentValue
        }

        QQC2.SpinBox {
            id: panelBarLenSpin
            from: 30
            to: 100
            stepSize: 5
            Kirigami.FormData.label: cfgAppear.t("cfgBarLengthPct")
        }

        QQC2.SpinBox {
            id: panelBarThickSpin
            from: 2
            to: 36
            Kirigami.FormData.label: cfgAppear.t("cfgBarThicknessPx")
        }

        QQC2.SpinBox {
            id: panelBarOpSpin
            from: 10
            to: 100
            stepSize: 5
            Kirigami.FormData.label: cfgAppear.t("cfgBarOpacityPct")
        }

        ColorPickerRow {
            Kirigami.FormData.label: cfgAppear.t("cfgBarColor")
            colorHex: cfgAppear.cfg_panelBarColor
            fallbackColor: Kirigami.Theme.highlightColor
            onPickRequested: cfgAppear.openPickerFor("panelBar", cfgAppear.cfg_panelBarColor)
            onResetRequested: cfgAppear.cfg_panelBarColor = ""
        }

        QQC2.SpinBox {
            id: panelTimeScaleSpin
            from: 70
            to: 160
            stepSize: 5
            Kirigami.FormData.label: cfgAppear.t("cfgTimeScalePct")
        }

        QQC2.CheckBox {
            id: panelTimeBoldCheck
            text: cfgAppear.t("cfgBoldShort")
        }

        ColorPickerRow {
            Kirigami.FormData.label: cfgAppear.t("cfgTimeColor")
            colorHex: cfgAppear.cfg_panelTimeColor
            fallbackColor: Kirigami.Theme.textColor
            onPickRequested: cfgAppear.openPickerFor("panelTime", cfgAppear.cfg_panelTimeColor)
            onResetRequested: cfgAppear.cfg_panelTimeColor = ""
        }

        // ==================== MINIMAL WINDOW STYLE ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgAppear.t("cfgWindowStyleSection")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: cfgAppear.t("cfgBarPosition")
            model: [
                { value: "bottom", text: cfgAppear.t("cfgPosBottom") },
                { value: "center", text: cfgAppear.t("cfgPosCenter") },
                { value: "top", text: cfgAppear.t("cfgPosTop") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfgAppear.cfg_windowBarPosition === "center" ? 1 : (cfgAppear.cfg_windowBarPosition === "top" ? 2 : 0)
            onActivated: cfgAppear.cfg_windowBarPosition = currentValue
        }

        QQC2.SpinBox {
            id: winBarLenSpin
            from: 20
            to: 100
            stepSize: 5
            Kirigami.FormData.label: cfgAppear.t("cfgBarLengthPct")
        }

        QQC2.SpinBox {
            id: winBarThickSpin
            from: 2
            to: 60
            Kirigami.FormData.label: cfgAppear.t("cfgBarThicknessPx")
        }

        QQC2.SpinBox {
            id: winBarOpSpin
            from: 10
            to: 100
            stepSize: 5
            Kirigami.FormData.label: cfgAppear.t("cfgBarOpacityPct")
        }

        ColorPickerRow {
            Kirigami.FormData.label: cfgAppear.t("cfgBarColor")
            colorHex: cfgAppear.cfg_windowBarColor
            fallbackColor: Kirigami.Theme.highlightColor
            onPickRequested: cfgAppear.openPickerFor("winBar", cfgAppear.cfg_windowBarColor)
            onResetRequested: cfgAppear.cfg_windowBarColor = ""
        }

        QQC2.SpinBox {
            id: winTimeScaleSpin
            from: 60
            to: 160
            stepSize: 5
            Kirigami.FormData.label: cfgAppear.t("cfgTimeScalePct")
        }

        QQC2.CheckBox {
            id: winTimeBoldCheck
            text: cfgAppear.t("cfgBoldShort")
        }

        ColorPickerRow {
            Kirigami.FormData.label: cfgAppear.t("cfgTimeColor")
            colorHex: cfgAppear.cfg_windowTimeColor
            fallbackColor: Kirigami.Theme.textColor
            onPickRequested: cfgAppear.openPickerFor("winTime", cfgAppear.cfg_windowTimeColor)
            onResetRequested: cfgAppear.cfg_windowTimeColor = ""
        }

        // ==================== HUB TYPOGRAPHY ====================
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: cfgAppear.t("cfgHubStyleSection")
        }

        QQC2.SpinBox {
            id: hubFontScaleSpin
            from: 75
            to: 145
            stepSize: 5
            Kirigami.FormData.label: cfgAppear.t("cfgHubFontScale")
        }
    }
}
