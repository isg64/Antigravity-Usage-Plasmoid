pragma ComponentBehavior: Bound
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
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
    property bool isOnline: true
    property bool connectivityChecking: false
    property var networkStatusObj: null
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

    toolTipMainText: root.isOnline ? i18n("Antigravity Usage") : i18n("Antigravity Usage (Offline)")
    toolTipSubText: {
        if (!root.isOnline) {
            const header = root.lastUpdatedMs > 0
                ? i18n("No internet — outdated (Last updated: %1)", Logic.formatLastUpdated(root.lastUpdatedMs, Date.now()))
                : i18n("No internet connection — waiting to reconnect");
            if (root.hasData && root.tooltipLines.length > 0) {
                return header + "\n" + root.tooltipLines.join("\n");
            }
            return header;
        }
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

    function setOnlineState(online) {
        const nextOnline = !!online;
        const wasOnline = root.isOnline;
        root.isOnline = nextOnline;
        if (!nextOnline) {
            reconnectRefreshTimer.stop();
        } else if (!wasOnline) {
            root.lastError = "";
            reconnectRefreshTimer.restart();
        }
    }

    function handleNetworkManagerUpdate() {
        if (!root.networkStatusObj) return;
        const conn = Number(root.networkStatusObj.connectivity);
        const active = String(root.networkStatusObj.activeConnections || "").toLowerCase();
        // NetworkManager::Connectivity: 0=Unknown, 1=NoConnectivity, 2=Portal, 3=Limited, 4=Full
        if (conn === 4) {
            root.setOnlineState(true);
        } else if (conn === 1 || conn === 2 || conn === 3) {
            root.setOnlineState(false);
        } else if (active.indexOf("not running") < 0
                && (active === "" || active.indexOf("disconnected") >= 0 || active.indexOf("no active") >= 0)) {
            root.setOnlineState(false);
        } else {
            root.checkConnectivity();
        }
    }

    function initNetworkMonitor() {
        try {
            const obj = Qt.createQmlObject(
                "import QtQuick; import org.kde.plasma.networkmanagement as PlasmaNM; PlasmaNM.NetworkStatus {}",
                root,
                "NetworkStatusMonitor"
            );
            if (obj) {
                root.networkStatusObj = obj;
                root.handleNetworkManagerUpdate();
            }
        } catch (e) {
            // plasma-nm QML module not installed; fall back to lightweight shell connectivity probes
            root.checkConnectivity();
        }
    }

    Connections {
        target: root.networkStatusObj
        ignoreUnknownSignals: true
        function onConnectivityChanged() {
            root.handleNetworkManagerUpdate();
        }
        function onActiveConnectionsChanged() {
            root.handleNetworkManagerUpdate();
        }
    }

    function checkConnectivity() {
        if (root.connectivityChecking) return;
        root.connectivityChecking = true;
        connectivityChecker.connectSource(Logic.buildConnectivityCheckCommand(Date.now()));
    }

    function refreshUsage(force) {
        if (!root.isOnline) {
            if (force) {
                root.checkConnectivity();
            }
            return;
        }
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

    function openAgyTerminal() {
        const cmd = Logic.buildOpenTerminalCommand(Date.now());
        terminalLauncher.connectSource(cmd);
        root.expanded = false;
    }

    P5Support.DataSource {
        id: connectivityChecker
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            connectivityChecker.disconnectSource(sourceName);
            root.connectivityChecking = false;
            const out = data["stdout"] ? String(data["stdout"]).trim().toLowerCase() : "";
            if (out === "online") {
                root.setOnlineState(true);
            } else if (out === "offline") {
                root.setOnlineState(false);
            }
        }
    }

    P5Support.DataSource {
        id: terminalLauncher
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            terminalLauncher.disconnectSource(sourceName);
            const code = data["exit code"] !== undefined ? Number(data["exit code"]) : 0;
            if (code !== 0) {
                root.lastError = i18n("Could not open a terminal for 'agy' (exit code %1)", code);
            }
        }
    }

    CommandRunner {
        id: runner
        timeoutMs: 45000

        onFinished: function(exitCode, stdout, stderr, timedOut) {
            if (timedOut) {
                root.lastError = i18n("Timed out running 'agy usage'");
                root.checkConnectivity();
                return;
            }
            if (stdout && stdout.trim() !== "") {
                const parsed = Logic.parseUsageOutput(stdout);
                if (parsed.ok) {
                    root.setOnlineState(true);
                    root.applyParsedResult(parsed, stdout, Date.now(), true);
                    return;
                }
            }
            const errMsg = Logic.stripAnsiAndSpinner(stderr || stdout || "");
            root.lastError = errMsg !== ""
                ? errMsg.split("\n").slice(-2).join(" ")
                : i18n("'agy usage' exited with code %1", exitCode);
            if (Logic.isNetworkError(errMsg, false)) {
                root.checkConnectivity();
            }
        }
    }

    Timer {
        id: pollTimer
        interval: root.refreshIntervalSec * 1000
        running: root.isOnline
        repeat: true
        onTriggered: root.refreshUsage(false)
    }

    // Lightweight connectivity poll ONLY while offline (never spawns agy until online)
    Timer {
        id: offlineWatchTimer
        interval: 12000
        running: !root.isOnline
        repeat: true
        onTriggered: root.checkConnectivity()
    }

    // Brief grace delay after internet reconnects so DNS/VPN routes settle before refreshing agy usage
    Timer {
        id: reconnectRefreshTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.isOnline) {
                root.refreshUsage(true);
            }
        }
    }

    onExpandedChanged: {
        if (root.expanded && root.isOnline) {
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

    PlasmaCore.Action {
        id: openTerminalAction
        text: i18n("Open agy in Terminal")
        icon.name: "utilities-terminal"
        onTriggered: root.openAgyTerminal()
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
            Plasmoid.contextualActions = [refreshAction, openTerminalAction];
        } catch (e) {
            // Outside plasmashell (e.g. qmlscene/tests), contextualActions may be read-only
        }

        root.initNetworkMonitor();
        if (root.isOnline) {
            root.refreshUsage(true);
        }
    }

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
    }

    fullRepresentation: FullRepresentation {
        plasmoidItem: root
    }
}
