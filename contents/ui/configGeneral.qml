import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.ksvg as KSvg
import org.kde.iconthemes as KIconThemes
import "logic.js" as Logic

Kirigami.FormLayout {
    id: page

    readonly property string defaultIconName: "antigravity"

    property string cfg_icon: defaultIconName
    property int cfg_refreshIntervalSec: 300
    property alias cfg_barRenderMode: barModeCombo.currentIndex
    property alias cfg_decimalPlaces: decimalPlacesCombo.currentIndex
    property alias cfg_showDescriptions: descriptionsCheck.checked
    property alias cfg_autoScaleIcon: autoScaleCheckBox.checked
    property alias cfg_iconScale: iconScaleSpinBox.value
    property alias cfg_iconDrainEffect: iconDrainCheck.checked
    property string cfg_iconFillSource: "lowest"
    property alias cfg_showPanelIndicator: panelBarCheck.checked
    property string cfg_panelBarSource: "lowest"
    property alias cfg_showPanelPercentage: panelBadgeCheck.checked
    property string cfg_badgeSource: "lowest"
    property string cfg_cachedPayload: ""
    property double cfg_cachedTimestampMs: 0

    // Interval presets (in minutes), default 5 minutes
    readonly property var presetValues: [1, 5, 10, 15, 30, 60]
    readonly property var presetLabels: [
        i18n("1 minute"),
        i18n("5 minutes"),
        i18n("10 minutes"),
        i18n("15 minutes"),
        i18n("30 minutes"),
        i18n("1 hour (60 minutes)"),
        i18n("Custom")
    ]

    property bool userChoseCustom: false
    property bool updatingFromUi: false
    property var injectedDefaultsButton: null
    property bool defaultsButtonInjected: false
    readonly property var iconFillTargets: Logic.listQuotaTargets(page.cfg_cachedPayload)

    readonly property bool isAtDefaults: page.cfg_icon === page.defaultIconName
        && page.cfg_autoScaleIcon === true
        && page.cfg_iconScale === 100
        && page.cfg_refreshIntervalSec === 300
        && page.cfg_barRenderMode === 0
        && page.cfg_decimalPlaces === 2
        && page.cfg_iconDrainEffect === true
        && page.cfg_iconFillSource === "lowest"
        && page.cfg_showPanelIndicator === false
        && page.cfg_panelBarSource === "lowest"
        && page.cfg_showPanelPercentage === false
        && page.cfg_badgeSource === "lowest"
        && page.cfg_showDescriptions === true

    function restoreDefaults() {
        page.userChoseCustom = false;
        page.updatingFromUi = false;
        page.cfg_icon = page.defaultIconName;
        page.cfg_autoScaleIcon = true;
        page.cfg_iconScale = 100;
        iconScaleSlider.value = 100;
        page.cfg_refreshIntervalSec = 300;
        page.cfg_barRenderMode = 0;
        page.cfg_decimalPlaces = 2;
        page.cfg_iconDrainEffect = true;
        page.cfg_iconFillSource = "lowest";
        page.cfg_showPanelIndicator = false;
        page.cfg_panelBarSource = "lowest";
        page.cfg_showPanelPercentage = false;
        page.cfg_badgeSource = "lowest";
        page.cfg_showDescriptions = true;
        page.syncPresetCombo();
        page.syncIconFillCombo();
        page.syncPanelBarCombo();
        page.syncBadgeCombo();
    }

    function attachDefaultsButton() {
        if (page.defaultsButtonInjected) return;
        let p = page.parent;
        let buttonsRow = null;
        while (p) {
            const ftr = p["footer"];
            if (ftr && ftr["contentItem"] && ftr["contentItem"].children) {
                const candidate = ftr["contentItem"];
                for (let i = 0; i < candidate.children.length; i++) {
                    const ch = candidate.children[i];
                    if (ch && ch.icon && ch.icon.name === "dialog-ok-apply") {
                        buttonsRow = candidate;
                        break;
                    }
                }
                if (buttonsRow) break;
            }
            p = p.parent;
        }
        if (!buttonsRow) return;

        const existing = [];
        for (let i = 0; i < buttonsRow.children.length; i++) {
            existing.push(buttonsRow.children[i]);
        }

        const btn = defaultsButtonComponent.createObject(buttonsRow);
        if (!btn) return;
        page.injectedDefaultsButton = btn;
        page.defaultsButtonInjected = true;

        // Place Defaults to the left of OK (spaced slightly away from OK | Apply | Cancel)
        const reordered = [];
        let inserted = false;
        for (let i = 0; i < existing.length; i++) {
            const ch = existing[i];
            if (!inserted && ch && ch.icon && (ch.icon.name === "dialog-ok" || ch.icon.name === "dialog-ok-apply")) {
                reordered.push(btn);
                inserted = true;
            }
            reordered.push(ch);
        }
        if (!inserted) {
            reordered.push(btn);
        }
        buttonsRow.children = reordered;
    }

    Component {
        id: defaultsButtonComponent
        QQC2.Button {
            icon.name: "edit-undo"
            text: i18n("Defaults")
            visible: page.visible
            enabled: !page.isAtDefaults
            Layout.rightMargin: Kirigami.Units.largeSpacing * 2
            onClicked: page.restoreDefaults()
        }
    }

    Timer {
        id: attachDefaultsTimer
        interval: 0
        repeat: false
        onTriggered: page.attachDefaultsButton()
    }

    function syncQuotaCombo(combo, wanted) {
        const list = page.iconFillTargets || [];
        const target = wanted || "lowest";
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === target) {
                combo.currentIndex = i;
                return;
            }
        }
        combo.currentIndex = 0;
    }

    function syncIconFillCombo() {
        page.syncQuotaCombo(iconFillSourceCombo, page.cfg_iconFillSource);
    }

    function syncPanelBarCombo() {
        page.syncQuotaCombo(panelBarSourceCombo, page.cfg_panelBarSource);
    }

    function syncBadgeCombo() {
        page.syncQuotaCombo(badgeSourceCombo, page.cfg_badgeSource);
    }

    onCfg_iconFillSourceChanged: page.syncIconFillCombo()
    onCfg_panelBarSourceChanged: page.syncPanelBarCombo()
    onCfg_badgeSourceChanged: page.syncBadgeCombo()
    onCfg_cachedPayloadChanged: {
        page.syncIconFillCombo();
        page.syncPanelBarCombo();
        page.syncBadgeCombo();
    }

    function syncPresetCombo() {
        if (!page.presetValues || !page.presetLabels) return;
        const mins = Math.max(1, Math.round((page.cfg_refreshIntervalSec || 300) / 60));
        if (intervalSpinBox.value !== mins) {
            intervalSpinBox.value = mins;
        }
        const idx = page.presetValues.indexOf(mins);
        if (idx !== -1) {
            page.userChoseCustom = false;
            presetCombo.currentIndex = idx;
        } else {
            page.userChoseCustom = true;
            presetCombo.currentIndex = page.presetLabels.length - 1; // "Custom"
        }
    }

    onCfg_refreshIntervalSecChanged: {
        if (!page.updatingFromUi) {
            page.syncPresetCombo();
        }
    }

    onParentChanged: {
        if (!page.defaultsButtonInjected) {
            attachDefaultsTimer.restart();
        }
    }

    onVisibleChanged: {
        if (visible && !page.defaultsButtonInjected) {
            attachDefaultsTimer.restart();
        }
    }

    Component.onCompleted: {
        page.syncPresetCombo();
        page.syncIconFillCombo();
        page.syncPanelBarCombo();
        page.syncBadgeCombo();
        iconScaleSlider.value = iconScaleSpinBox.value;
        attachDefaultsTimer.restart();
    }

    Component.onDestruction: {
        if (page.injectedDefaultsButton) {
            page.injectedDefaultsButton.destroy();
            page.injectedDefaultsButton = null;
        }
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Icon Appearance")
    }

    QQC2.Button {
        id: iconButton

        Kirigami.FormData.label: i18n("Icon:")

        implicitWidth: previewFrame.width + Kirigami.Units.smallSpacing * 2
        implicitHeight: previewFrame.height + Kirigami.Units.smallSpacing * 2
        hoverEnabled: true

        Accessible.name: i18n("Change Antigravity Usage icon")
        Accessible.description: i18n("Current icon is %1. Click to open menu to change the current icon or reset to the default icon.", page.cfg_icon)
        Accessible.role: Accessible.ButtonMenu

        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        QQC2.ToolTip.text: i18n("Icon name is \"%1\"", page.cfg_icon)
        QQC2.ToolTip.visible: iconButton.hovered && page.cfg_icon.length > 0

        KIconThemes.IconDialog {
            id: iconDialog
            onIconNameChanged: {
                if (iconName) {
                    page.cfg_icon = iconName;
                }
            }
        }

        onPressed: iconMenu.opened ? iconMenu.close() : iconMenu.open()

        Kirigami.Icon {
            id: previewThemeProbe
            visible: false
            width: 16
            height: 16
            source: page.cfg_icon || page.defaultIconName
        }

        KSvg.FrameSvgItem {
            id: previewFrame
            anchors.centerIn: parent
            imagePath: (typeof Plasmoid !== "undefined" && (Plasmoid.formFactor === PlasmaCore.Types.Vertical || Plasmoid.formFactor === PlasmaCore.Types.Horizontal))
                ? "widgets/panel-background"
                : "widgets/background"
            width: Kirigami.Units.iconSizes.large + fixedMargins.left + fixedMargins.right
            height: Kirigami.Units.iconSizes.large + fixedMargins.top + fixedMargins.bottom

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.large
                height: width
                readonly property bool useFallbackSvg: (!previewThemeProbe.valid && (!page.cfg_icon || page.cfg_icon === page.defaultIconName))
                source: useFallbackSvg ? Qt.resolvedUrl("icons/antigravity.svg") : (page.cfg_icon || page.defaultIconName)
                isMask: useFallbackSvg
                color: Kirigami.Theme.textColor
            }
        }

        QQC2.Menu {
            id: iconMenu

            y: +parent.height

            QQC2.MenuItem {
                text: i18n("Choose…")
                icon.name: "document-open-folder"
                onClicked: iconDialog.open()
            }
            QQC2.MenuItem {
                text: i18n("Reset to default icon")
                icon.name: "edit-clear"
                enabled: page.cfg_icon !== page.defaultIconName
                onClicked: page.cfg_icon = page.defaultIconName
            }
        }
    }

    QQC2.CheckBox {
        id: autoScaleCheckBox
        Kirigami.FormData.label: i18n("Icon sizing:")
        text: i18n("Auto-scale icon to taskbar")
        checked: true
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Icon scale:")
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        enabled: !autoScaleCheckBox.checked

        QQC2.Slider {
            id: iconScaleSlider
            Layout.fillWidth: true
            from: 50
            to: 200
            stepSize: 1
            onMoved: {
                iconScaleSpinBox.value = Math.round(value);
            }
        }

        QQC2.SpinBox {
            id: iconScaleSpinBox
            from: 50
            to: 200
            stepSize: 1
            value: 100
            editable: true
            onValueChanged: {
                if (!iconScaleSlider.pressed && Math.round(iconScaleSlider.value) !== value) {
                    iconScaleSlider.value = value;
                }
            }
        }

        QQC2.Label {
            text: "%"
            opacity: 0.7
        }
    }

    QQC2.CheckBox {
        id: iconDrainCheck
        Kirigami.FormData.label: i18n("Usage fill:")
        text: i18n("Drain icon from right to left like a battery indicator")
        checked: true
    }

    QQC2.ComboBox {
        id: iconFillSourceCombo
        visible: iconDrainCheck.checked
        Kirigami.FormData.label: i18n("Fill source:")
        Layout.fillWidth: true
        textRole: "label"
        model: page.iconFillTargets

        onActivated: function(index) {
            if (index >= 0 && index < page.iconFillTargets.length) {
                page.cfg_iconFillSource = page.iconFillTargets[index].id;
            }
        }
    }

    QQC2.CheckBox {
        id: panelBarCheck
        Kirigami.FormData.label: i18n("Usage bar:")
        text: i18n("Show mini quota status bar under taskbar icon")
        checked: false
    }

    QQC2.ComboBox {
        id: panelBarSourceCombo
        visible: panelBarCheck.checked
        Kirigami.FormData.label: i18n("Bar source:")
        Layout.fillWidth: true
        textRole: "label"
        model: page.iconFillTargets

        onActivated: function(index) {
            if (index >= 0 && index < page.iconFillTargets.length) {
                page.cfg_panelBarSource = page.iconFillTargets[index].id;
            }
        }
    }

    QQC2.CheckBox {
        id: panelBadgeCheck
        Kirigami.FormData.label: i18n("Usage badge:")
        text: i18n("Show remaining % badge on taskbar icon")
        checked: false
    }

    QQC2.ComboBox {
        id: badgeSourceCombo
        visible: panelBadgeCheck.checked
        Kirigami.FormData.label: i18n("Badge source:")
        Layout.fillWidth: true
        textRole: "label"
        model: page.iconFillTargets

        onActivated: function(index) {
            if (index >= 0 && index < page.iconFillTargets.length) {
                page.cfg_badgeSource = page.iconFillTargets[index].id;
            }
        }
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Popup Appearance")
    }

    QQC2.ComboBox {
        id: barModeCombo
        Kirigami.FormData.label: i18n("Bar style:")
        Layout.fillWidth: true
        model: [
            i18n("Default CLI bar ([████░░])"),
            i18n("Segmented CLI blocks ([█ █ ░ ░])"),
            i18n("Unicode terminal glyphs (█ / ░)")
        ]
    }

    QQC2.ComboBox {
        id: decimalPlacesCombo
        Kirigami.FormData.label: i18n("Decimal places:")
        Layout.fillWidth: true
        currentIndex: 2
        model: [
            i18n("0 decimal places (e.g. 91%)"),
            i18n("1 decimal place (e.g. 90.7%)"),
            i18n("2 decimal places (e.g. 90.70%)"),
            i18n("3 decimal places (e.g. 90.700%)")
        ]
    }

    QQC2.CheckBox {
        id: descriptionsCheck
        Kirigami.FormData.label: i18n("Descriptions:")
        text: i18n("Show model group and reset descriptions")
        checked: true
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Update Interval")
    }

    QQC2.ComboBox {
        id: presetCombo
        Kirigami.FormData.label: i18n("Update check interval:")
        model: page.presetLabels
        Layout.fillWidth: true

        onActivated: function(index) {
            if (index >= 0 && index < page.presetValues.length) {
                page.userChoseCustom = false;
                page.updatingFromUi = true;
                intervalSpinBox.value = page.presetValues[index];
                page.cfg_refreshIntervalSec = page.presetValues[index] * 60;
                page.updatingFromUi = false;
            } else {
                page.userChoseCustom = true;
                intervalSpinBox.forceActiveFocus();
            }
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Custom interval:")
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: presetCombo.currentIndex === (page.presetLabels.length - 1)

        QQC2.SpinBox {
            id: intervalSpinBox
            from: 1
            to: 1440
            stepSize: 1
            editable: true

            onValueModified: {
                page.updatingFromUi = true;
                page.cfg_refreshIntervalSec = value * 60;
                page.updatingFromUi = false;
            }
        }

        QQC2.Label {
            text: i18n("minutes")
            opacity: 0.7
        }
    }

    // Fallback inside the form only if Plasma's dialog footer row wasn't available
    QQC2.Button {
        visible: !page.defaultsButtonInjected
        Kirigami.FormData.label: i18n("Defaults:")
        icon.name: "edit-undo"
        text: i18n("Defaults")
        enabled: !page.isAtDefaults
        onClicked: page.restoreDefaults()
    }
}
