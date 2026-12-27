import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import "logic.js" as Logic

Item {
    id: compactRoot

    required property var plasmoidItem

    readonly property string iconName: (compactRoot.plasmoidItem && compactRoot.plasmoidItem.iconName)
        ? compactRoot.plasmoidItem.iconName : "antigravity"
    readonly property bool autoScaleIcon: (compactRoot.plasmoidItem && compactRoot.plasmoidItem.autoScaleIcon !== undefined)
        ? compactRoot.plasmoidItem.autoScaleIcon : true
    readonly property int iconScalePercent: (compactRoot.plasmoidItem && compactRoot.plasmoidItem.iconScale !== undefined)
        ? compactRoot.plasmoidItem.iconScale : 100

    readonly property real shortSide: Math.min(width, height)
    readonly property int iconSize: {
        const base = Math.max(16, (compactRoot.shortSide > 0 ? compactRoot.shortSide : Kirigami.Units.gridUnit * 2) - Kirigami.Units.smallSpacing * 0.5);
        if (compactRoot.autoScaleIcon) {
            return Logic.snapIconSize(compactRoot.shortSide, [
                Kirigami.Units.iconSizes.small,
                Kirigami.Units.iconSizes.smallMedium,
                Kirigami.Units.iconSizes.medium,
                Kirigami.Units.iconSizes.large,
                Kirigami.Units.iconSizes.huge
            ]);
        }
        return Math.max(12, Math.round(base * (compactRoot.iconScalePercent / 100.0)));
    }

    Layout.minimumWidth: {
        switch (Plasmoid.formFactor) {
        case PlasmaCore.Types.Vertical:   return 0;
        case PlasmaCore.Types.Horizontal: return Math.max(height, iconSize);
        default:                          return Kirigami.Units.gridUnit * 2;
        }
    }
    Layout.minimumHeight: {
        switch (Plasmoid.formFactor) {
        case PlasmaCore.Types.Vertical:   return Math.max(width, iconSize);
        case PlasmaCore.Types.Horizontal: return 0;
        default:                          return Kirigami.Units.gridUnit * 2;
        }
    }

    readonly property bool isOffline: compactRoot.plasmoidItem && compactRoot.plasmoidItem.isOnline === false
    readonly property bool hasData: compactRoot.plasmoidItem.hasData
    readonly property real lowestFraction: compactRoot.plasmoidItem.lowestFraction
    readonly property real iconFillFraction: (compactRoot.plasmoidItem && compactRoot.plasmoidItem.iconFillFraction !== undefined)
        ? compactRoot.plasmoidItem.iconFillFraction : compactRoot.lowestFraction
    readonly property real panelBarFraction: (compactRoot.plasmoidItem && compactRoot.plasmoidItem.panelBarFraction !== undefined)
        ? compactRoot.plasmoidItem.panelBarFraction : compactRoot.lowestFraction
    readonly property real badgeFraction: (compactRoot.plasmoidItem && compactRoot.plasmoidItem.badgeFraction !== undefined)
        ? compactRoot.plasmoidItem.badgeFraction : compactRoot.lowestFraction
    readonly property color statusColor: Logic.quotaColor(lowestFraction, false)
    readonly property color iconFillStatusColor: Logic.quotaColor(iconFillFraction, false)
    readonly property color panelBarStatusColor: Logic.quotaColor(panelBarFraction, false)
    readonly property bool iconDrainEffect: compactRoot.plasmoidItem.iconDrainEffect !== undefined
        ? compactRoot.plasmoidItem.iconDrainEffect : true
    readonly property bool drainActive: iconDrainEffect && hasData && !isOffline
    readonly property bool showBar: compactRoot.plasmoidItem.showPanelIndicator && hasData && compactRoot.shortSide >= 18
    readonly property bool showBadge: compactRoot.plasmoidItem.showPanelPercentage
        && hasData
        && !isOffline
        && compactRoot.iconSize >= Kirigami.Units.iconSizes.smallMedium

    readonly property bool useFallbackSvg: !themeIconProbe.valid && compactRoot.iconName === "antigravity"
    readonly property var resolvedIconSource: useFallbackSvg ? Qt.resolvedUrl("icons/antigravity.svg") : compactRoot.iconName
    readonly property string iconSampleKey: String(compactRoot.resolvedIconSource) + "|" + (compactRoot.useFallbackSvg ? "1" : "0")
    readonly property bool tintLowQuota: compactRoot.iconName === "antigravity"
        && compactRoot.drainActive
        && Logic.clamp01(compactRoot.iconFillFraction) < Logic.GOOD_THRESHOLD

    property var sampledIconCdf: null
    property string sampledIconKey: ""
    property int sampleRetries: 0
    readonly property var activeIconCdf: compactRoot.sampledIconCdf
        ? compactRoot.sampledIconCdf
        : (compactRoot.iconName === "antigravity" ? Logic.ANTIGRAVITY_INK_CDF : null)

    readonly property real drainFillWidth: {
        const w = iconContainer.width;
        if (w <= 0) return 0;
        const f = Logic.clamp01(compactRoot.iconFillFraction);
        if (f <= 0.001) return 0;
        if (f >= 0.999) return w;
        const mapped = Logic.mapFractionByInkCdf(f, compactRoot.activeIconCdf);
        return Math.max(1, Math.min(w - 1, Math.round(w * mapped)));
    }

    function scheduleIconSample() {
        if (!compactRoot.drainActive) return;
        if (compactRoot.sampledIconKey === compactRoot.iconSampleKey && compactRoot.sampledIconCdf) return;
        compactRoot.sampleRetries = 0;
        iconSampleTimer.restart();
    }

    onIconSampleKeyChanged: {
        compactRoot.sampledIconCdf = null;
        compactRoot.sampledIconKey = "";
        compactRoot.scheduleIconSample();
    }
    onDrainActiveChanged: compactRoot.scheduleIconSample()
    Component.onCompleted: compactRoot.scheduleIconSample()

    Timer {
        id: iconSampleTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!compactRoot.drainActive || !baseIcon.valid || baseIcon.width <= 0 || baseIcon.height <= 0) {
                if (compactRoot.sampleRetries < 3) {
                    compactRoot.sampleRetries++;
                    interval = 300;
                    restart();
                }
                return;
            }
            const targetKey = compactRoot.iconSampleKey;
            baseIcon.grabToImage(function(result) {
                if (!result || !result.url || targetKey !== compactRoot.iconSampleKey) {
                    return;
                }
                cdfGrabImage.pendingKey = targetKey;
                cdfGrabImage.source = result.url;
            }, Qt.size(64, 64));
        }
    }

    Image {
        id: cdfGrabImage
        width: 64
        height: 64
        visible: false
        property string pendingKey: ""
        onStatusChanged: {
            if (status === Image.Ready && pendingKey !== "") {
                cdfSampler.requestPaint();
            }
        }
    }

    Canvas {
        id: cdfSampler
        width: 64
        height: 64
        visible: false
        onPaint: {
            if (cdfGrabImage.status !== Image.Ready || cdfGrabImage.pendingKey === "") return;
            const key = cdfGrabImage.pendingKey;
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.drawImage(cdfGrabImage, 0, 0, width, height);
            const imgData = ctx.getImageData(0, 0, width, height).data;
            const cdf = Logic.computeInkCdfFromRgba(imgData, width, height);
            cdfGrabImage.pendingKey = "";
            cdfGrabImage.source = "";
            if (key !== compactRoot.iconSampleKey) return;
            if (cdf) {
                compactRoot.sampledIconCdf = cdf;
                compactRoot.sampledIconKey = key;
            } else if (compactRoot.sampleRetries < 3) {
                compactRoot.sampleRetries++;
                iconSampleTimer.interval = 300;
                iconSampleTimer.restart();
            }
        }
    }

    // Probe whether the configured icon resolves in the current theme; fall back to bundled SVG for "antigravity"
    Kirigami.Icon {
        id: themeIconProbe
        visible: false
        width: 16
        height: 16
        source: compactRoot.iconName
    }

    // Dual-layer icon container: dimmed full silhouette underneath + horizontally clipped filled icon on top
    Item {
        id: iconContainer
        anchors.centerIn: parent
        anchors.verticalCenterOffset: compactRoot.showBar ? -2 : 0
        width: compactRoot.iconSize
        height: compactRoot.iconSize

        // Base layer: grayed-out when offline (matching KDE Wi-Fi icon), dimmed silhouette when drainActive, or full icon
        Kirigami.Icon {
            id: baseIcon
            anchors.fill: parent
            source: compactRoot.resolvedIconSource
            isMask: compactRoot.useFallbackSvg || compactRoot.isOffline
            color: compactRoot.isOffline ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.textColor
            active: !compactRoot.drainActive && !compactRoot.isOffline && mouseArea.containsMouse
            onValidChanged: {
                if (valid) compactRoot.scheduleIconSample();
            }
            opacity: {
                if (compactRoot.isOffline) {
                    return 0.45;
                }
                if (compactRoot.drainActive) {
                    return 0.28;
                }
                return (!compactRoot.hasData && compactRoot.plasmoidItem.isFetching) ? 0.65 : 1.0;
            }
        }

        // Foreground layer: clipped left-to-right to drain from right to left like a battery icon
        Item {
            id: fillClip
            visible: compactRoot.drainActive
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: compactRoot.drainFillWidth
            clip: true

            Behavior on width {
                NumberAnimation {
                    duration: Kirigami.Units.longDuration
                    easing.type: Easing.OutCubic
                }
            }

            Kirigami.Icon {
                id: fillIcon
                x: 0
                y: 0
                width: iconContainer.width
                height: iconContainer.height
                source: compactRoot.resolvedIconSource
                isMask: compactRoot.useFallbackSvg || compactRoot.tintLowQuota
                color: compactRoot.tintLowQuota ? compactRoot.iconFillStatusColor : Kirigami.Theme.textColor
                active: mouseArea.containsMouse
            }
        }
    }

    // Subtle CLI-style mini usage bar under the taskbar icon
    Rectangle {
        id: miniBarTrack
        visible: compactRoot.showBar
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(1, Math.round(compactRoot.shortSide * 0.06))
        width: Math.max(12, Math.round(compactRoot.iconSize * 0.86))
        height: Math.max(2, Math.min(4, Math.round(compactRoot.shortSide * 0.09)))
        radius: height / 2
        color: Qt.rgba(Kirigami.Theme.textColor.r,
                       Kirigami.Theme.textColor.g,
                       Kirigami.Theme.textColor.b, 0.22)

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.round(parent.width * Logic.clamp01(compactRoot.panelBarFraction))
            radius: parent.radius
            color: compactRoot.isOffline ? Kirigami.Theme.disabledTextColor : compactRoot.panelBarStatusColor
            opacity: compactRoot.isOffline ? 0.45 : 1.0
        }
    }

    // Offline "X" emblem in the bottom-right corner matching KDE's default Wi-Fi plasmoid
    Kirigami.Icon {
        id: offlineXEmblem
        visible: compactRoot.isOffline
        source: Qt.resolvedUrl("icons/offline-x.svg")
        isMask: true
        color: Kirigami.Theme.negativeTextColor
        width: Math.max(8, Math.round(compactRoot.iconSize * 0.36))
        height: width
        anchors.right: iconContainer.right
        anchors.bottom: iconContainer.bottom
    }

    // Optional percentage badge at bottom-right (compact scale, system theme colors)
    Rectangle {
        id: pctBadge
        visible: compactRoot.showBadge
        anchors.right: iconContainer.right
        anchors.bottom: iconContainer.bottom
        anchors.rightMargin: -1
        anchors.bottomMargin: -1
        height: Math.max(11, Math.round(compactRoot.iconSize * 0.38))
        width: Math.min(Math.round(compactRoot.iconSize * 0.92),
                        Math.max(height, badgeText.implicitWidth + 5))
        radius: height / 2
        color: Kirigami.Theme.highlightColor
        border.color: Kirigami.Theme.backgroundColor
        border.width: 1

        PlasmaComponents.Label {
            id: badgeText
            anchors.centerIn: parent
            text: Math.round(compactRoot.badgeFraction * 100) + "%"
            color: Kirigami.Theme.highlightedTextColor
            font.bold: true
            font.pixelSize: Math.max(7, Math.round(pctBadge.height * 0.66))
        }
    }

    // Error emblem when online, no cached data is available, and CLI failed
    Kirigami.Icon {
        visible: !compactRoot.isOffline
            && !compactRoot.hasData
            && !compactRoot.plasmoidItem.isFetching
            && compactRoot.plasmoidItem.lastError !== ""
        source: "emblem-warning"
        width: Math.round(compactRoot.iconSize * 0.45)
        height: width
        anchors.right: iconContainer.right
        anchors.bottom: iconContainer.bottom
    }

    // Spinner only when online and cold-loading with no cached bars yet
    PlasmaComponents.BusyIndicator {
        visible: !compactRoot.isOffline && !compactRoot.hasData && compactRoot.plasmoidItem.isFetching
        running: visible
        anchors.centerIn: iconContainer
        width: Math.round(compactRoot.iconSize * 0.8)
        height: width
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onClicked: function(mouse) {
            if (mouse.button === Qt.MiddleButton) {
                compactRoot.plasmoidItem.refreshUsage(true);
            } else {
                compactRoot.plasmoidItem.expanded = !compactRoot.plasmoidItem.expanded;
            }
        }
    }
}
