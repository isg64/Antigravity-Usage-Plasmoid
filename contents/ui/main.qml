pragma ComponentBehavior: Bound
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "logic.js" as Logic

PlasmoidItem {
    id: root

    // Always display as a clickable icon on panels/taskbars; expand to popup on click
    switchWidth: Kirigami.Units.gridUnit * 16
    switchHeight: Kirigami.Units.gridUnit * 14

    Plasmoid.icon: Plasmoid.configuration.icon || "antigravity"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus

    property var quotaGroups: []
    property string quotaDescription: ""
    property bool hasData: false
    property real lowestFraction: 1.0
    property string lowestLabel: ""
    property var tooltipLines: []
    property bool isFetching: runner.busy
    property string lastError: ""
    property double lastUpdatedMs: 0

    readonly property string iconName: Plasmoid.configuration.icon || "antigravity"
    readonly property bool autoScaleIcon: Plasmoid.configuration.autoScaleIcon
    readonly property int iconScale: Plasmoid.configuration.iconScale
    readonly property int refreshIntervalSec: Math.max(60, Plasmoid.configuration.refreshIntervalSec || 300)
    readonly property int barRenderMode: Plasmoid.configuration.barRenderMode
    readonly property int decimalPlaces: Plasmoid.configuration.decimalPlaces
    readonly property bool iconDrainEffect: Plasmoid.configuration.iconDrainEffect
    readonly property string iconFillSource: Plasmoid.configuration.iconFillSource || "lowest"
    readonly property real iconFillFraction: Logic.resolveQuotaFraction(root.quotaGroups, root.iconFillSource, root.lowestFraction)
    readonly property bool showPanelIndicator: Plasmoid.configuration.showPanelIndicator
    readonly property string panelBarSource: Plasmoid.configuration.panelBarSource || "lowest"
    readonly property real panelBarFraction: Logic.resolveQuotaFraction(root.quotaGroups, root.panelBarSource, root.lowestFraction)
    readonly property bool showPanelPercentage: Plasmoid.configuration.showPanelPercentage
    readonly property string badgeSource: Plasmoid.configuration.badgeSource || "lowest"
    readonly property real badgeFraction: Logic.resolveQuotaFraction(root.quotaGroups, root.badgeSource, root.lowestFraction)
    readonly property bool showDescriptions: Plasmoid.configuration.showDescriptions

    toolTipMainText: i18n("Antigravity Usage")
    toolTipSubText: {
        if (root.hasData && root.tooltipLines.length > 0) {
            return root.tooltipLines.join("\n");
        }
        if (root.isFetching) {
            return i18n("Fetching quota usage...");
        }
        if (root.lastError !== "") {
            return root.lastError;
        }
        return i18n("Click to view Antigravity CLI quota bars");
    }

    function applyParsedResult(result, rawPayload, timestampMs, persistCache) {
        if (!result || !result.ok) {
            root.lastError = (result && result.error) ? result.error : i18n("Failed to parse agy usage output");
            return false;
        }
        root.quotaGroups = result.groups;
        root.quotaDescription = result.description || "";
        const summary = Logic.summarizeGroups(result.groups);
        root.hasData = summary.hasData;
        root.lowestFraction = summary.lowestFraction;
        root.lowestLabel = summary.lowestLabel;
        root.tooltipLines = summary.tooltipLines;
        root.lastError = "";
        root.lastUpdatedMs = timestampMs;

        if (persistCache && rawPayload) {
            Plasmoid.configuration.cachedPayload = rawPayload;
            Plasmoid.configuration.cachedTimestampMs = timestampMs;
        }
        return true;
    }

    function refreshUsage(force) {
        if (runner.busy) {
            return;
        }
        if (!force && root.lastUpdatedMs > 0) {
            const ageMs = Date.now() - root.lastUpdatedMs;
            if (ageMs < 15000) {
                return;
            }
        }
        const cmd = Logic.buildShellCommand("agy");
        runner.run(cmd);
    }

    CommandRunner {
        id: runner
        timeoutMs: 45000

        onFinished: function(exitCode, stdout, stderr, timedOut) {
            if (timedOut) {
                root.lastError = i18n("Timed out running 'agy usage'");
                return;
            }
            if (stdout && stdout.trim() !== "") {
                const parsed = Logic.parseUsageOutput(stdout);
                if (parsed.ok) {
                    root.applyParsedResult(parsed, stdout, Date.now(), true);
                    return;
                }
            }
            const errMsg = Logic.stripAnsiAndSpinner(stderr || stdout || "");
            root.lastError = errMsg !== ""
                ? errMsg.split("\n").slice(-2).join(" ")
                : i18n("'agy usage' exited with code %1", exitCode);
        }
    }

    Timer {
        id: pollTimer
        interval: root.refreshIntervalSec * 1000
        running: true
        repeat: true
        onTriggered: root.refreshUsage(false)
    }

    onExpandedChanged: {
        if (root.expanded) {
            const staleThresholdMs = Math.min(120000, pollTimer.interval);
            if (!root.hasData || (Date.now() - root.lastUpdatedMs) > staleThresholdMs) {
                root.refreshUsage(false);
            }
        }
    }

    PlasmaCore.Action {
        id: refreshAction
        text: i18n("Refresh Usage")
        icon.name: "view-refresh"
        enabled: !root.isFetching
        onTriggered: root.refreshUsage(true)
    }

    Component.onCompleted: {
        // Hydrate last cached snapshot immediately so the popup is instant even while agy cold-starts
        const cached = Plasmoid.configuration.cachedPayload || "";
        const cachedTs = Number(Plasmoid.configuration.cachedTimestampMs || 0);
        if (cached !== "") {
            const res = Logic.parseUsageOutput(cached);
            if (res.ok) {
                root.applyParsedResult(res, cached, cachedTs, false);
            }
        }

        try {
            Plasmoid.contextualActions = [refreshAction];
        } catch (e) {
            // Outside plasmashell (e.g. qmlscene/tests), contextualActions may be read-only
        }

        root.refreshUsage(true);
    }

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
    }

    fullRepresentation: FullRepresentation {
        plasmoidItem: root
    }
}
