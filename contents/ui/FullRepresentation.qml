pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "logic.js" as Logic

PlasmaExtras.Representation {
    id: popupRoot

    required property var plasmoidItem

    readonly property bool isOffline: popupRoot.plasmoidItem && popupRoot.plasmoidItem.isOnline === false
    readonly property real headerHeight: popupHeader.visible ? popupHeader.implicitHeight : 0
    readonly property real bannerHeight: (offlineBanner.visible ? (offlineBanner.implicitHeight + Kirigami.Units.largeSpacing) : 0)
        + (errorBanner.visible ? (errorBanner.implicitHeight + Kirigami.Units.largeSpacing) : 0)
    readonly property var firstGroupCard: groupRepeater.count > 0 ? groupRepeater.itemAt(0) : null
    readonly property real desiredScrollHeight: {
        if (!popupRoot.plasmoidItem.hasData) {
            return Kirigami.Units.gridUnit * 12;
        }
        if (popupRoot.plasmoidItem.showDescriptions) {
            if (firstGroupCard && firstGroupCard.implicitHeight > 0) {
                // Encase header + first group card (first two bars + descriptions) with symmetric top/bottom padding
                return firstGroupCard.implicitHeight + Kirigami.Units.largeSpacing * 2;
            }
            return Kirigami.Units.gridUnit * 16;
        }
        // Fit tightly around all bars with no dead space when descriptions are turned off
        return Math.min(Kirigami.Units.gridUnit * 36, Math.max(Kirigami.Units.gridUnit * 6, scrollContainer.implicitHeight));
    }
    readonly property int targetPopupHeight: Math.ceil(
        popupRoot.topPadding + popupRoot.bottomPadding
        + popupRoot.headerHeight
        + popupRoot.bannerHeight
        + popupRoot.desiredScrollHeight
    )

    Layout.minimumWidth: Kirigami.Units.gridUnit * 21
    Layout.preferredWidth: Kirigami.Units.gridUnit * 25
    Layout.minimumHeight: popupRoot.targetPopupHeight
    Layout.preferredHeight: popupRoot.targetPopupHeight
    Layout.maximumHeight: popupRoot.targetPopupHeight

    collapseMarginsHint: true

    property double nowMs: Date.now()
    property int spinnerFrame: 0
    readonly property var spinnerGlyphs: ["\u280b", "\u2819", "\u2839", "\u2838", "\u283c", "\u2834", "\u2826", "\u2827", "\u2807", "\u280f"]

    // Animate CLI braille spinner only while popup is open and fetching
    Timer {
        interval: 90
        running: popupRoot.visible && popupRoot.plasmoidItem.isFetching
        repeat: true
        onTriggered: popupRoot.spinnerFrame = (popupRoot.spinnerFrame + 1) % popupRoot.spinnerGlyphs.length
    }

    // Refresh live countdowns / relative "Updated Xm ago" while popup is visible
    Timer {
        interval: 15000
        running: popupRoot.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: popupRoot.nowMs = Date.now()
    }

    header: PlasmaExtras.PlasmoidHeading {
        id: popupHeader

        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                RowLayout {
                    spacing: 6
                    PlasmaComponents.Label {
                        text: "\u2514"
                        font.family: "monospace"
                        font.bold: true
                        opacity: 0.55
                    }
                    PlasmaExtras.Heading {
                        level: 4
                        text: i18n("Models & Quota")
                        font.family: "monospace"
                        font.bold: true
                    }
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    font.family: "monospace"
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    color: popupRoot.isOffline ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                    opacity: popupRoot.isOffline ? 1.0 : 0.72
                    text: {
                        if (popupRoot.isOffline) {
                            if (popupRoot.plasmoidItem.lastUpdatedMs > 0) {
                                return i18n("Offline · Last updated: <b>%1</b>",
                                    Logic.formatLastUpdated(popupRoot.plasmoidItem.lastUpdatedMs, popupRoot.nowMs));
                            }
                            return i18n("Offline · <b>Not yet updated</b>");
                        }
                        if (popupRoot.plasmoidItem.isFetching) {
                            return popupRoot.spinnerGlyphs[popupRoot.spinnerFrame] + " " + i18n("Fetching usage...");
                        }
                        const intervalText = Logic.formatInterval(popupRoot.plasmoidItem.refreshIntervalSec);
                        if (popupRoot.plasmoidItem.lastUpdatedMs > 0) {
                            return i18n("Updated %1 · checks every %2",
                                Logic.formatRelativeAge(popupRoot.plasmoidItem.lastUpdatedMs, popupRoot.nowMs),
                                intervalText);
                        }
                        return i18n("Not yet updated · checks every %1", intervalText);
                    }
                }
            }

            PlasmaComponents.ToolButton {
                id: refreshButton
                icon.name: "view-refresh"
                enabled: !popupRoot.plasmoidItem.isFetching
                display: PlasmaComponents.AbstractButton.IconOnly
                text: i18n("Refresh Usage")
                onClicked: popupRoot.plasmoidItem.refreshUsage(true)

                PlasmaComponents.ToolTip {
                    text: popupRoot.isOffline
                        ? i18n("Check internet connection and refresh")
                        : i18n("Run 'agy usage' now")
                }
            }

            PlasmaComponents.ToolButton {
                id: openAgyButton
                display: PlasmaComponents.AbstractButton.IconOnly
                text: i18n("Open agy in Terminal")
                implicitWidth: refreshButton.implicitWidth
                implicitHeight: refreshButton.implicitHeight
                onClicked: popupRoot.plasmoidItem.openAgyTerminal()

                contentItem: Item {
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.smallMedium
                        height: Kirigami.Units.iconSizes.smallMedium
                        source: Qt.resolvedUrl("icons/antigravity.svg")
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }
                }

                PlasmaComponents.ToolTip {
                    text: i18n("Open agy in Terminal")
                }
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: 0

        // Prominent offline & outdated statistics banner when no internet is available
        Rectangle {
            id: offlineBanner
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            Layout.bottomMargin: 0
            visible: popupRoot.isOffline && popupRoot.plasmoidItem.hasData
            implicitHeight: offlineRow.implicitHeight + Kirigami.Units.smallSpacing * 2.5
            radius: 6
            color: Qt.rgba(Kirigami.Theme.neutralTextColor.r,
                           Kirigami.Theme.neutralTextColor.g,
                           Kirigami.Theme.neutralTextColor.b, 0.16)
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.neutralTextColor.r,
                                  Kirigami.Theme.neutralTextColor.g,
                                  Kirigami.Theme.neutralTextColor.b, 0.55)

            RowLayout {
                id: offlineRow
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing * 1.25
                spacing: Kirigami.Units.smallSpacing * 1.5

                Kirigami.Icon {
                    source: "network-offline"
                    Layout.alignment: Qt.AlignTop
                    implicitWidth: Kirigami.Units.iconSizes.smallMedium
                    implicitHeight: Kirigami.Units.iconSizes.smallMedium
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.bold: true
                        color: Kirigami.Theme.neutralTextColor
                        text: i18n("No internet connection — usage stats outdated")
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        textFormat: Text.StyledText
                        font: Kirigami.Theme.smallFont
                        text: i18n("Last updated: <b>%1</b>",
                            Logic.formatLastUpdated(popupRoot.plasmoidItem.lastUpdatedMs, popupRoot.nowMs))
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font: Kirigami.Theme.smallFont
                        opacity: 0.72
                        text: i18n("Auto-refresh paused until internet access is available.")
                    }
                }
            }
        }

        // Non-blocking error banner when online and showing cached data
        Rectangle {
            id: errorBanner
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            Layout.bottomMargin: 0
            visible: !popupRoot.isOffline && popupRoot.plasmoidItem.hasData && popupRoot.plasmoidItem.lastError !== ""
            implicitHeight: errRow.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: 6
            color: Qt.rgba(0.91, 0.30, 0.24, 0.16)
            border.width: 1
            border.color: Qt.rgba(0.91, 0.30, 0.24, 0.45)

            RowLayout {
                id: errRow
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: "data-warning"
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font: Kirigami.Theme.smallFont
                    text: popupRoot.plasmoidItem.lastError
                }
            }
        }

        // Scrollable CLI-style quota groups (vertical scrolling only; horizontal scrollbar permanently disabled)
        PlasmaComponents.ScrollView {
            id: quotaScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: popupRoot.plasmoidItem.hasData
            clip: true
            contentWidth: availableWidth
            contentHeight: scrollContainer.implicitHeight
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
            QQC2.ScrollBar.horizontal.interactive: false
            QQC2.ScrollBar.vertical.policy: QQC2.ScrollBar.AsNeeded

            Item {
                id: scrollContainer
                width: quotaScroll.availableWidth
                implicitHeight: scrollContent.implicitHeight + Kirigami.Units.largeSpacing * 2

                ColumnLayout {
                    id: scrollContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: Kirigami.Units.largeSpacing
                    anchors.leftMargin: Kirigami.Units.largeSpacing
                    anchors.rightMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.largeSpacing

                    Repeater {
                        id: groupRepeater
                        model: popupRoot.plasmoidItem.quotaGroups

                        Rectangle {
                            id: groupCard
                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: groupCol.implicitHeight + Kirigami.Units.largeSpacing * 2
                            radius: 8
                            opacity: popupRoot.isOffline ? 0.72 : 1.0
                            color: Qt.rgba(Kirigami.Theme.alternateBackgroundColor.r,
                                           Kirigami.Theme.alternateBackgroundColor.g,
                                           Kirigami.Theme.alternateBackgroundColor.b, 0.75)
                            border.width: 1
                            border.color: Qt.rgba(Kirigami.Theme.textColor.r,
                                                  Kirigami.Theme.textColor.g,
                                                  Kirigami.Theme.textColor.b, 0.12)

                            ColumnLayout {
                                id: groupCol
                                anchors.fill: parent
                                anchors.margins: Kirigami.Units.largeSpacing
                                spacing: Kirigami.Units.smallSpacing * 1.5

                                // Group title & included models (matches UsageModel.renderQuotaGroup)
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        text: String(groupCard.modelData.name || "").toUpperCase()
                                        font.family: "monospace"
                                        font.bold: true
                                        font.letterSpacing: 0.6
                                        elide: Text.ElideRight
                                    }

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        visible: popupRoot.plasmoidItem.showDescriptions
                                            && String(groupCard.modelData.modelsHint || "") !== ""
                                        text: String(groupCard.modelData.modelsHint || "")
                                        wrapMode: Text.WordWrap
                                        font: Kirigami.Theme.smallFont
                                        opacity: 0.62
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: Qt.rgba(Kirigami.Theme.textColor.r,
                                                   Kirigami.Theme.textColor.g,
                                                   Kirigami.Theme.textColor.b, 0.1)
                                }

                                // Quota buckets in this group
                                Repeater {
                                    model: groupCard.modelData.buckets || []

                                    ColumnLayout {
                                        id: bucketCol
                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        spacing: 4

                                        readonly property real frac: Number(bucketCol.modelData.remainingFraction !== undefined
                                            ? bucketCol.modelData.remainingFraction : 1.0)
                                        readonly property bool isDisabled: !!bucketCol.modelData.disabled
                                        readonly property double resetMs: Number(bucketCol.modelData.resetTimeMs || 0)
                                        readonly property string countdownLabel: {
                                            if (isDisabled) return i18n("Disabled");
                                            if (frac <= 0) return i18n("Quota exhausted");
                                            if (resetMs > 0) return Logic.formatCountdown(resetMs, popupRoot.nowMs);
                                            return i18n("Full quota");
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: Kirigami.Units.smallSpacing

                                            PlasmaComponents.Label {
                                                Layout.fillWidth: true
                                                text: String(bucketCol.modelData.name || "")
                                                font.family: "monospace"
                                                elide: Text.ElideRight
                                            }

                                            PlasmaComponents.Label {
                                                text: bucketCol.countdownLabel
                                                font.family: "monospace"
                                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                                color: bucketCol.frac <= 0
                                                    ? Logic.CLI_RED
                                                    : Kirigami.Theme.textColor
                                                opacity: bucketCol.frac <= 0 ? 1.0 : 0.65
                                            }
                                        }

                                        CliQuotaBar {
                                            Layout.fillWidth: true
                                            fraction: bucketCol.frac
                                            disabled: bucketCol.isDisabled
                                            renderMode: popupRoot.plasmoidItem.barRenderMode
                                            decimalPlaces: popupRoot.plasmoidItem.decimalPlaces
                                        }

                                        PlasmaComponents.Label {
                                            Layout.fillWidth: true
                                            visible: popupRoot.plasmoidItem.showDescriptions
                                                && String(bucketCol.modelData.description || "") !== ""
                                            text: String(bucketCol.modelData.description || "")
                                            wrapMode: Text.WordWrap
                                            font: Kirigami.Theme.smallFont
                                            opacity: 0.6
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Quota footer explanation from agy usage --json
                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        visible: popupRoot.plasmoidItem.showDescriptions
                            && popupRoot.plasmoidItem.quotaDescription !== ""
                        text: popupRoot.plasmoidItem.quotaDescription
                        wrapMode: Text.WordWrap
                        font: Kirigami.Theme.smallFont
                        opacity: 0.55
                    }
                }
            }
        }

        // Initial loading / error empty state when no data has been cached yet
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !popupRoot.plasmoidItem.hasData

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing * 2
                iconName: popupRoot.isOffline
                    ? "network-offline"
                    : (popupRoot.plasmoidItem.isFetching ? "antigravity" : "dialog-warning")
                text: popupRoot.isOffline
                    ? i18n("No internet connection")
                    : (popupRoot.plasmoidItem.isFetching
                        ? i18n("Loading quota summary...")
                        : i18n("Could not load Antigravity usage"))
                explanation: popupRoot.isOffline
                    ? i18n("Usage statistics will load automatically once internet access is available.")
                    : (popupRoot.plasmoidItem.isFetching
                        ? i18n("Running 'agy usage --json' in the background")
                        : (popupRoot.plasmoidItem.lastError || i18n("Make sure 'agy' is installed and authenticated.")))

                helpfulAction: Kirigami.Action {
                    icon.name: "view-refresh"
                    text: popupRoot.isOffline ? i18n("Check Connection") : i18n("Retry")
                    enabled: !popupRoot.plasmoidItem.isFetching
                    onTriggered: popupRoot.plasmoidItem.refreshUsage(true)
                }
            }
        }
    }
}
