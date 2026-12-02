import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: runner

    property int timeoutMs: 45000
    property string activeSource: ""
    readonly property bool busy: activeSource !== ""

    signal finished(int exitCode, string stdout, string stderr, bool timedOut)

    function run(command) {
        if (runner.activeSource !== "") {
            return false;
        }
        runner.activeSource = command;
        watchdog.restart();
        dataSource.connectSource(command);
        return true;
    }

    Timer {
        id: watchdog
        interval: runner.timeoutMs
        repeat: false
        onTriggered: {
            if (runner.activeSource === "") return;
            const src = runner.activeSource;
            runner.activeSource = "";
            dataSource.disconnectSource(src);
            runner.finished(-1, "", "Timed out waiting for agy usage", true);
        }
    }

    P5Support.DataSource {
        id: dataSource
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            dataSource.disconnectSource(sourceName);
            if (sourceName !== runner.activeSource) {
                return;
            }
            watchdog.stop();
            runner.activeSource = "";
            const code = data["exit code"] !== undefined ? Number(data["exit code"]) : -1;
            const out = data["stdout"] ? String(data["stdout"]) : "";
            const err = data["stderr"] ? String(data["stderr"]) : "";
            runner.finished(code, out, err, false);
        }
    }
}
