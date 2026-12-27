pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import "logic.js" as Logic

RowLayout {
    id: barRoot

    property real fraction: 1.0
    property bool disabled: false
    property int renderMode: 0          // 0 = Default CLI bar (smooth), 1 = Segmented CLI blocks, 2 = Unicode glyphs
    property int decimalPlaces: 2

    readonly property int clampedDecimals: Math.max(0, Math.min(3, decimalPlaces))
    readonly property real clampedFraction: Logic.clamp01(fraction)
    readonly property color barColor: Logic.quotaColor(clampedFraction, disabled)
    readonly property string percentText: disabled
        ? i18n("Disabled")
        : Logic.formatPercentage(clampedFraction, clampedDecimals)

    spacing: Math.round(Kirigami.Units.smallSpacing * 1.25)

    // Mode 1: Crisp graphical segmented [█ █ ░ ░] blocks
    RowLayout {
        visible: barRoot.renderMode === 1
        Layout.fillWidth: true
        spacing: 2

        PlasmaComponents.Label {
            text: "["
            font.family: "monospace"
            font.bold: true
            opacity: 0.55
        }

        Item {
            id: blockTrack
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(14, Math.round(Kirigami.Units.gridUnit * 0.82))

            readonly property int cellStep: 8
            readonly property int totalCells: Math.max(12, Math.min(40, Math.floor((width + 2) / cellStep)))
            readonly property int filledCells: Math.round(barRoot.clampedFraction * totalCells)
            readonly property real cellGap: 2
            readonly property real cellWidth: Math.max(2, (width - (totalCells - 1) * cellGap) / totalCells)

            Row {
                anchors.fill: parent
                spacing: blockTrack.cellGap

                Repeater {
                    model: blockTrack.totalCells

                    Rectangle {
                        required property int index
                        readonly property bool isFilled: !barRoot.disabled && index < blockTrack.filledCells

                        width: blockTrack.cellWidth
                        height: blockTrack.height
                        radius: 1.5
                        color: isFilled
                            ? barRoot.barColor
                            : Qt.rgba(Kirigami.Theme.textColor.r,
                                      Kirigami.Theme.textColor.g,
                                      Kirigami.Theme.textColor.b, 0.14)
                        border.width: isFilled ? 0 : 1
                        border.color: Qt.rgba(Kirigami.Theme.textColor.r,
                                              Kirigami.Theme.textColor.g,
                                              Kirigami.Theme.textColor.b, 0.08)
                    }
                }
            }
        }

        PlasmaComponents.Label {
            text: "]"
            font.family: "monospace"
            font.bold: true
            opacity: 0.55
        }
    }

    // Mode 2: Literal Unicode block characters ([██████████░░]) matching terminal TUI output
    PlasmaComponents.Label {
        id: unicodeBarLabel
        visible: barRoot.renderMode === 2
        Layout.fillWidth: true
        font.family: "monospace"
        font.pixelSize: Kirigami.Theme.defaultFont.pixelSize
        textFormat: Text.RichText
        elide: Text.ElideNone

        readonly property int charCells: Math.max(12, Math.min(36, Math.floor(Math.max(120, width) / 9)))
        readonly property int filledCount: barRoot.disabled ? 0 : Math.round(barRoot.clampedFraction * charCells)
        readonly property int emptyCount: Math.max(0, charCells - filledCount)
        readonly property string mutedHex: Qt.rgba(
            Kirigami.Theme.textColor.r,
            Kirigami.Theme.textColor.g,
            Kirigami.Theme.textColor.b, 0.35
        ).toString()

        text: "<span style='opacity:0.6'>[</span>"
            + "<span style='color:" + barRoot.barColor.toString() + "'>"
            + "\u2588".repeat(filledCount)
            + "</span>"
            + "<span style='color:" + mutedHex + "'>"
            + "\u2591".repeat(emptyCount)
            + "</span>"
            + "<span style='opacity:0.6'>]</span>"
    }

    // Mode 0 (Default): Smooth continuous gradual CLI bar inside [ ] matching agy /usage
    RowLayout {
        visible: barRoot.renderMode === 0
        Layout.fillWidth: true
        spacing: 2

        PlasmaComponents.Label {
            text: "["
            font.family: "monospace"
            font.bold: true
            opacity: 0.55
        }

        Rectangle {
            id: smoothTrack
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(14, Math.round(Kirigami.Units.gridUnit * 0.82))
            radius: 2
            clip: true
            color: Qt.rgba(Kirigami.Theme.textColor.r,
                           Kirigami.Theme.textColor.g,
                           Kirigami.Theme.textColor.b, 0.14)
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r,
                                  Kirigami.Theme.textColor.g,
                                  Kirigami.Theme.textColor.b, 0.08)

            Rectangle {
                id: smoothFill
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: barRoot.disabled ? 0 : Math.round(parent.width * barRoot.clampedFraction)
                radius: parent.radius

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: Qt.darker(barRoot.barColor, 1.08)
                    }
                    GradientStop {
                        position: 0.75
                        color: barRoot.barColor
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.lighter(barRoot.barColor, 1.12)
                    }
                }

                Behavior on width {
                    NumberAnimation {
                        duration: Kirigami.Units.longDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        PlasmaComponents.Label {
            text: "]"
            font.family: "monospace"
            font.bold: true
            opacity: 0.55
        }
    }

    TextMetrics {
        id: percentMetrics
        font.family: "monospace"
        font.bold: true
        font.pixelSize: Kirigami.Theme.defaultFont.pixelSize
        text: barRoot.disabled
            ? i18n("Disabled")
            : ("100" + (barRoot.clampedDecimals > 0 ? "." + "0".repeat(barRoot.clampedDecimals) : "") + "%")
    }

    // Right-aligned percentage readout matching agy CLI /usage
    PlasmaComponents.Label {
        Layout.minimumWidth: Math.ceil(percentMetrics.advanceWidth) + 2
        horizontalAlignment: Text.AlignRight
        text: barRoot.percentText
        font: percentMetrics.font
        color: barRoot.barColor
    }
}
