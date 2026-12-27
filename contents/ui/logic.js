.pragma library

// Exact threshold constants matching agy CLI's UsageModel.renderQuotaGroup:
//   >= 0.50 -> green (healthy)
//   >= 0.20 -> amber/orange (caution)
//   <  0.20 -> red (low / exhausted)
var GOOD_THRESHOLD = 0.50;
var WARN_THRESHOLD = 0.20;

var CLI_GREEN = "#2ecc71";
var CLI_AMBER = "#f39c12";
var CLI_RED   = "#e74c3c";

function clamp01(v) {
    var n = Number(v);
    if (isNaN(n)) return 0;
    if (n < 0) return 0;
    if (n > 1) return 1;
    return n;
}

function quotaTier(fraction, disabled) {
    if (disabled) return "disabled";
    var f = clamp01(fraction);
    if (f >= GOOD_THRESHOLD) return "good";
    if (f >= WARN_THRESHOLD) return "warning";
    return "critical";
}

function quotaColor(fraction, disabled) {
    if (disabled) return "#7f8c8d";
    var tier = quotaTier(fraction, false);
    if (tier === "good") return CLI_GREEN;
    if (tier === "warning") return CLI_AMBER;
    return CLI_RED;
}

function formatPercentage(fraction, decimalPlaces) {
    var pct = clamp01(fraction) * 100.0;
    var places = 2;
    if (typeof decimalPlaces === "boolean") {
        places = decimalPlaces ? 2 : 0;
    } else if (decimalPlaces !== undefined && decimalPlaces !== null) {
        var n = Number(decimalPlaces);
        places = isNaN(n) ? 2 : Math.max(0, Math.min(3, Math.round(n)));
    }
    if (places === 0) {
        return Math.round(pct) + "%";
    }
    return pct.toFixed(places) + "%";
}

function buildAsciiBar(fraction, width) {
    var w = Math.max(10, Math.min(50, Math.round(width || 24)));
    var filled = Math.round(clamp01(fraction) * w);
    if (filled < 0) filled = 0;
    if (filled > w) filled = w;
    var empty = w - filled;
    return "[" + "\u2588".repeat(filled) + "\u2591".repeat(empty) + "]";
}

function stripAnsiAndSpinner(raw) {
    if (!raw) return "";
    // Normalize \r spinner overwrites by keeping only text after the last \r on each line
    var lines = String(raw).split("\n");
    var cleaned = [];
    for (var i = 0; i < lines.length; i++) {
        var parts = lines[i].split("\r");
        var last = parts[parts.length - 1];
        // Strip ANSI CSI sequences
        last = last.replace(/\x1b\[[0-9;?]*[a-zA-Z]/g, "");
        cleaned.push(last);
    }
    return cleaned.join("\n").trim();
}

function parseResetTimeMs(resetTimeStr) {
    if (!resetTimeStr) return 0;
    var s = String(resetTimeStr).trim();
    if (!s) return 0;
    // Detect Unix epoch zero (1970-01-01T00:00:00Z or 1969-12-31 local equivalents)
    if (s.indexOf("1970-01-01") === 0 || s.indexOf("1969-12-31") === 0 || s.indexOf("0001-01-01") === 0) {
        return 0;
    }
    var ms = Date.parse(s);
    if (isNaN(ms)) {
        // Fallback for "2026-12-08 14:49 CST" plain-text format (strip trailing TZ abbrev if Date.parse rejects it)
        var m = s.match(/^(\d{4}-\d{2}-\d{2})\s+(\d{2}:\d{2})(?::(\d{2}))?/);
        if (m) {
            var isoLocal = m[1] + "T" + m[2] + ":" + (m[3] || "00");
            ms = Date.parse(isoLocal);
        }
    }
    if (isNaN(ms) || ms <= 86400000) {
        return 0;
    }
    return ms;
}

function formatCountdown(resetMs, nowMs) {
    if (!resetMs || resetMs <= 0) return "";
    var now = nowMs || Date.now();
    var diffSec = Math.max(0, Math.floor((resetMs - now) / 1000));
    if (diffSec <= 0) return "Refreshing soon";

    var days = Math.floor(diffSec / 86400);
    var hours = Math.floor((diffSec % 86400) / 3600);
    var mins = Math.floor((diffSec % 3600) / 60);

    if (days > 0) {
        return "Resets in " + days + "d " + hours + "h";
    }
    if (hours > 0) {
        return "Resets in " + hours + "h " + mins + "m";
    }
    return "Resets in " + Math.max(1, mins) + "m";
}

function formatRelativeAge(tsMs, nowMs) {
    if (!tsMs || tsMs <= 0) return "Never";
    var now = nowMs || Date.now();
    var diffSec = Math.max(0, Math.floor((now - tsMs) / 1000));
    if (diffSec < 15) return "Just now";
    if (diffSec < 60) return diffSec + "s ago";
    var mins = Math.floor(diffSec / 60);
    if (mins < 60) return mins + "m ago";
    var hours = Math.floor(mins / 60);
    if (hours < 48) return hours + "h " + (mins % 60) + "m ago";
    var days = Math.floor(hours / 24);
    return days + "d " + (hours % 24) + "h ago";
}

function formatLastUpdated(tsMs, nowMs) {
    if (!tsMs || tsMs <= 0) return "Never";
    var now = nowMs || Date.now();
    var d = new Date(tsMs);
    var n = new Date(now);
    var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    var h = d.getHours();
    var ampm = h >= 12 ? "PM" : "AM";
    var h12 = h % 12;
    if (h12 === 0) h12 = 12;
    var mm = d.getMinutes() < 10 ? ("0" + d.getMinutes()) : String(d.getMinutes());
    var timeStr = h12 + ":" + mm + " " + ampm;
    var sameDay = d.getFullYear() === n.getFullYear()
        && d.getMonth() === n.getMonth()
        && d.getDate() === n.getDate();
    var stamp = sameDay ? timeStr : (months[d.getMonth()] + " " + d.getDate() + ", " + timeStr);
    return stamp + " (" + formatRelativeAge(tsMs, now) + ")";
}

function isNetworkError(errText, timedOut) {
    if (timedOut) return true;
    var s = String(errText || "").toLowerCase();
    if (!s) return false;
    var patterns = [
        "no such host",
        "network is unreachable",
        "host is unreachable",
        "temporary failure in name resolution",
        "name or service not known",
        "dial tcp",
        "connection refused",
        "connection reset",
        "no route to host",
        "i/o timeout",
        "context deadline exceeded",
        "dns",
        "offline",
        "unavailable",
        "could not resolve",
        "tls handshake timeout"
    ];
    for (var i = 0; i < patterns.length; i++) {
        if (s.indexOf(patterns[i]) >= 0) return true;
    }
    return false;
}

function buildConnectivityCheckCommand(token) {
    var tag = String(token || Date.now()).replace(/[^a-zA-Z0-9_-]/g, "");
    var lines = [
        "if command -v nmcli >/dev/null 2>&1; then",
        "  st=\"$(nmcli -t -f STATE,CONNECTIVITY general status 2>/dev/null || true)\"",
        "  case \"$st\" in",
        "    *\":full\") echo \"online\"; exit 0 ;;",
        "    \"disconnected:\"*|*\":none\"|*\":portal\"|*\":limited\")",
        "      if command -v curl >/dev/null 2>&1 && curl -fsI --connect-timeout 3 --max-time 4 https://antigravity.google >/dev/null 2>&1; then",
        "        echo \"online\"; exit 0",
        "      fi",
        "      echo \"offline\"; exit 0",
        "      ;;",
        "  esac",
        "fi",
        "if command -v curl >/dev/null 2>&1 && curl -fsI --connect-timeout 3 --max-time 4 https://antigravity.google >/dev/null 2>&1; then",
        "  echo \"online\"",
        "elif command -v getent >/dev/null 2>&1 && getent ahosts antigravity.google >/dev/null 2>&1; then",
        "  echo \"online\"",
        "else",
        "  echo \"offline\"",
        "fi # agy-net-" + tag
    ];
    return lines.join("\n");
}

function formatInterval(intervalSec) {
    var totalMins = Math.max(1, Math.round((Number(intervalSec) || 300) / 60));
    if (totalMins < 60) {
        return totalMins + "m";
    }
    var hours = Math.floor(totalMins / 60);
    var remMins = totalMins % 60;
    if (remMins === 0) {
        return hours + "h";
    }
    return hours + "h " + remMins + "m";
}

function normalizeModelsHint(desc) {
    if (!desc) return "";
    var s = String(desc).trim();
    return s.replace(/^Models within this group:\s*/i, "");
}

function parsePlainTextGroups(text) {
    var cleaned = stripAnsiAndSpinner(text);
    if (!cleaned) return [];

    var lines = cleaned.split("\n");
    var groupMap = {};
    var groupOrder = [];

    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim();
        if (!line || line === "Quota:" || line.indexOf("Fetching usage") >= 0) continue;

        // Match either tab-separated ("response" field) or 2+-space-separated ("agy usage" stdout)
        var cols = line.indexOf("\t") >= 0 ? line.split("\t") : line.split(/\s{2,}/);
        if (cols.length < 3) continue;

        var groupName = cols[0].trim();
        var bucketName = cols[1].trim();
        var pctMatch = cols[2].trim().match(/([0-9]+(?:\.[0-9]+)?)\s*%/);
        if (!pctMatch) continue;

        var frac = clamp01(parseFloat(pctMatch[1]) / 100.0);
        var resetRaw = cols.length >= 4 ? cols.slice(3).join(" ").trim() : "";
        var resetMs = parseResetTimeMs(resetRaw);

        if (!groupMap[groupName]) {
            groupMap[groupName] = {
                name: groupName,
                description: "",
                modelsHint: "",
                buckets: []
            };
            groupOrder.push(groupName);
        }

        var win = bucketName.toLowerCase().indexOf("week") >= 0 ? "weekly"
                : (bucketName.toLowerCase().indexOf("hour") >= 0 || bucketName.indexOf("5h") >= 0 ? "5h" : "");

        groupMap[groupName].buckets.push({
            id: groupName.toLowerCase().replace(/\s+/g, "-") + "-" + groupMap[groupName].buckets.length,
            name: bucketName,
            description: "",
            window: win,
            remainingFraction: frac,
            disabled: false,
            resetTimeRaw: resetRaw,
            resetTimeMs: resetMs,
            exactPrecision: pctMatch[1].indexOf(".") >= 0
        });
    }

    var groups = [];
    for (var g = 0; g < groupOrder.length; g++) {
        groups.push(groupMap[groupOrder[g]]);
    }
    return groups;
}

function parseUsageOutput(rawStdout) {
    if (!rawStdout) {
        return { ok: false, error: "Empty output from agy usage" };
    }

    var text = String(rawStdout).trim();
    // Locate JSON object if stdout had any prefix noise
    var jsonStart = text.indexOf("{");
    var jsonEnd = text.lastIndexOf("}");
    if (jsonStart >= 0 && jsonEnd > jsonStart) {
        try {
            var parsed = JSON.parse(text.slice(jsonStart, jsonEnd + 1));
            if (parsed && parsed.status && parsed.status !== "SUCCESS" && parsed.error) {
                return { ok: false, error: String(parsed.error.message || parsed.error) };
            }
            var cmdData = parsed && parsed.command && parsed.command.data ? parsed.command.data : null;
            if (cmdData && Array.isArray(cmdData.groups) && cmdData.groups.length > 0) {
                var groups = [];
                for (var i = 0; i < cmdData.groups.length; i++) {
                    var g = cmdData.groups[i] || {};
                    var rawBuckets = Array.isArray(g.buckets) ? g.buckets : [];
                    var buckets = [];
                    for (var j = 0; j < rawBuckets.length; j++) {
                        var b = rawBuckets[j] || {};
                        var frac = clamp01(b.remaining_fraction !== undefined ? b.remaining_fraction : b.remainingFraction);
                        var resetStr = b.reset_time || b.resetTime || "";
                        buckets.push({
                            id: b.id || ("bucket-" + i + "-" + j),
                            name: b.name || b.display_name || "Quota Remaining",
                            description: b.description || "",
                            window: b.window || "",
                            remainingFraction: frac,
                            disabled: !!b.disabled,
                            resetTimeRaw: resetStr,
                            resetTimeMs: parseResetTimeMs(resetStr),
                            exactPrecision: true
                        });
                    }
                    groups.push({
                        name: g.name || g.display_name || ("Group " + (i + 1)),
                        description: g.description || "",
                        modelsHint: normalizeModelsHint(g.description || ""),
                        buckets: buckets
                    });
                }
                return {
                    ok: true,
                    description: cmdData.description || "",
                    groups: groups,
                    credits: cmdData.credits || null
                };
            }
            // Fallback to response TSV inside JSON if groups missing
            if (parsed && parsed.response) {
                var respGroups = parsePlainTextGroups(parsed.response);
                if (respGroups.length > 0) {
                    return {
                        ok: true,
                        description: cmdData ? (cmdData.description || "") : "",
                        groups: respGroups,
                        credits: null
                    };
                }
            }
        } catch (e) {
            // Fall through to plain text parser
        }
    }

    var fallbackGroups = parsePlainTextGroups(text);
    if (fallbackGroups.length > 0) {
        return {
            ok: true,
            description: "",
            groups: fallbackGroups,
            credits: null
        };
    }

    var cleanErr = stripAnsiAndSpinner(text);
    return {
        ok: false,
        error: cleanErr ? cleanErr.split("\n").slice(-2).join(" ") : "Unable to parse agy usage output"
    };
}

function summarizeGroups(groups) {
    if (!Array.isArray(groups) || groups.length === 0) {
        return {
            hasData: false,
            lowestFraction: 1.0,
            lowestLabel: "",
            tooltipLines: []
        };
    }

    var lowest = 1.0;
    var lowestLabel = "";
    var foundActive = false;
    var tooltipLines = [];

    for (var i = 0; i < groups.length; i++) {
        var g = groups[i];
        var parts = [];
        for (var j = 0; j < g.buckets.length; j++) {
            var b = g.buckets[j];
            if (!b.disabled) {
                if (!foundActive || b.remainingFraction < lowest) {
                    lowest = b.remainingFraction;
                    lowestLabel = g.name + " · " + b.name;
                    foundActive = true;
                }
            }
            var shortWin = b.window === "weekly" ? "wk"
                         : (b.window === "5h" ? "5h" : b.name);
            parts.push(Math.round(b.remainingFraction * 100) + "% " + shortWin);
        }
        if (parts.length > 0) {
            tooltipLines.push(g.name + ": " + parts.join(" · "));
        }
    }

    return {
        hasData: foundActive || tooltipLines.length > 0,
        lowestFraction: foundActive ? lowest : 1.0,
        lowestLabel: lowestLabel,
        tooltipLines: tooltipLines
    };
}

// Precomputed 64-column cumulative horizontal ink-area distribution for icons/antigravity.svg
// Maps normalized x in [0, 1] -> fraction of visible icon alpha area to the left of x.
var ANTIGRAVITY_INK_CDF = [
    0, 0, 0, 0, 0.0015, 0.005, 0.0096, 0.0151,
    0.0214, 0.0286, 0.0366, 0.0456, 0.0559, 0.0676, 0.081, 0.0962,
    0.1132, 0.1321, 0.1527, 0.1746, 0.1978, 0.2219, 0.2465, 0.2714,
    0.2964, 0.3215, 0.3466, 0.3717, 0.3969, 0.4222, 0.4475, 0.4728,
    0.4981, 0.5235, 0.5488, 0.5741, 0.5993, 0.6246, 0.6497, 0.6748,
    0.6999, 0.725, 0.7499, 0.7745, 0.7987, 0.8221, 0.8442, 0.8651,
    0.8843, 0.9017, 0.9171, 0.9308, 0.9428, 0.9533, 0.9626, 0.9708,
    0.9781, 0.9845, 0.9902, 0.9949, 0.9985, 1, 1, 1, 1
];

function computeInkCdfFromRgba(rgba, width, height) {
    if (!rgba || width <= 0 || height <= 0) return null;
    var colInk = new Array(width);
    var total = 0;
    for (var x = 0; x < width; x++) {
        var sum = 0;
        for (var y = 0; y < height; y++) {
            sum += rgba[(y * width + x) * 4 + 3];
        }
        colInk[x] = sum;
        total += sum;
    }
    if (total <= 0) return null;

    var cdf = new Array(width + 1);
    cdf[0] = 0;
    var acc = 0;
    for (var i = 0; i < width; i++) {
        acc += colInk[i];
        cdf[i + 1] = acc / total;
    }
    cdf[width] = 1.0;
    return cdf;
}

function mapFractionByInkCdf(fraction, cdf) {
    var f = clamp01(fraction);
    if (f <= 0) return 0;
    if (f >= 1) return 1;
    if (!cdf || cdf.length < 2) {
        return 0.04 + f * 0.92;
    }
    var cols = cdf.length - 1;
    for (var i = 1; i <= cols; i++) {
        if (cdf[i] >= f) {
            var prev = cdf[i - 1];
            var span = cdf[i] - prev;
            var sub = span > 0 ? (f - prev) / span : 0;
            return clamp01((i - 1 + sub) / cols);
        }
    }
    return 1;
}

function snapIconSize(shortSide, steps) {
    var s = Math.floor(shortSide || 22);
    if (!Array.isArray(steps) || steps.length === 0) return Math.max(16, s);
    var chosen = steps[0];
    for (var i = 0; i < steps.length; i++) {
        if (steps[i] <= s) {
            chosen = steps[i];
        }
    }
    return Math.max(16, chosen);
}

function listQuotaTargets(rawPayload) {
    var targets = [
        { id: "lowest", label: "Lowest percentage" }
    ];
    var parsed = rawPayload ? parseUsageOutput(rawPayload) : null;
    if (parsed && parsed.ok && Array.isArray(parsed.groups) && parsed.groups.length > 0) {
        for (var i = 0; i < parsed.groups.length; i++) {
            var g = parsed.groups[i];
            var buckets = Array.isArray(g.buckets) ? g.buckets : [];
            for (var j = 0; j < buckets.length; j++) {
                var b = buckets[j];
                targets.push({
                    id: b.id,
                    label: g.name + " \u2014 " + b.name
                });
            }
        }
        if (targets.length > 1) {
            return targets;
        }
    }
    // Fallback list before the first agy usage fetch has cached live buckets
    return targets.concat([
        { id: "gemini-weekly", label: "Gemini Models \u2014 Weekly Limit Remaining" },
        { id: "gemini-5h", label: "Gemini Models \u2014 Five Hour Limit Remaining" },
        { id: "3p-weekly", label: "Claude and GPT models \u2014 Weekly Limit Remaining" },
        { id: "3p-5h", label: "Claude and GPT models \u2014 Five Hour Limit Remaining" }
    ]);
}

function resolveQuotaFraction(groups, sourceId, fallbackLowest) {
    if (!sourceId || sourceId === "lowest" || !Array.isArray(groups)) {
        return clamp01(fallbackLowest);
    }
    for (var i = 0; i < groups.length; i++) {
        var g = groups[i];
        var buckets = Array.isArray(g.buckets) ? g.buckets : [];
        for (var j = 0; j < buckets.length; j++) {
            var b = buckets[j];
            if (b.id === sourceId) {
                return clamp01(b.remainingFraction);
            }
        }
    }
    return clamp01(fallbackLowest);
}

function buildShellCommand(agyCommand) {
    var cmd = String(agyCommand || "agy").trim();
    if (!cmd) cmd = "agy";
    // Quote single quotes safely and ensure ~/.local/bin is in PATH for GUI session environments
    var escaped = "'" + cmd.replace(/'/g, "'\\''") + "'";
    return "PATH=\"$HOME/.local/bin:$HOME/bin:/usr/local/bin:/usr/bin:/bin:$PATH\" " + escaped + " usage --json";
}

function buildOpenTerminalCommand(token) {
    var tag = String(token || Date.now()).replace(/[^a-zA-Z0-9_-]/g, "");
    var lines = [
        "export PATH=\"$HOME/.local/bin:$HOME/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"",
        "cd \"$HOME\" 2>/dev/null || true",
        "SHELL_BIN=\"$(command -v bash || command -v sh)\"",
        "AGY_RUN='export PATH=\"$HOME/.local/bin:$HOME/bin:/usr/local/bin:/usr/bin:/bin:$PATH\"; agy; rc=$?; if [ \"$rc\" -ne 0 ]; then echo; printf \"agy exited with status %s. Press Enter to close... \" \"$rc\"; read -r _; fi'",
        "launch() { if command -v setsid >/dev/null 2>&1; then setsid -f \"$@\" >/dev/null 2>&1 </dev/null; else nohup \"$@\" >/dev/null 2>&1 </dev/null & fi; }",
        "TERM_APP=\"$(kreadconfig6 --file kdeglobals --group General --key TerminalApplication 2>/dev/null || true)\"",
        "TERM_APP=\"${TERM_APP%% *}\"",
        "if [ -n \"$TERM_APP\" ] && command -v \"$TERM_APP\" >/dev/null 2>&1; then",
        "  case \"$TERM_APP\" in",
        "    konsole) launch konsole --workdir \"$HOME\" -e \"$SHELL_BIN\" -lc \"$AGY_RUN\" ;;",
        "    wezterm) launch wezterm start --cwd \"$HOME\" -- \"$SHELL_BIN\" -lc \"$AGY_RUN\" ;;",
        "    gnome-terminal|ptyxis) launch \"$TERM_APP\" -- \"$SHELL_BIN\" -lc \"$AGY_RUN\" ;;",
        "    kitty) launch kitty --directory \"$HOME\" \"$SHELL_BIN\" -lc \"$AGY_RUN\" ;;",
        "    alacritty) launch alacritty --working-directory \"$HOME\" -e \"$SHELL_BIN\" -lc \"$AGY_RUN\" ;;",
        "    *) launch \"$TERM_APP\" -e \"$SHELL_BIN\" -lc \"$AGY_RUN\" ;;",
        "  esac",
        "elif command -v konsole >/dev/null 2>&1; then",
        "  launch konsole --workdir \"$HOME\" -e \"$SHELL_BIN\" -lc \"$AGY_RUN\"",
        "elif command -v xdg-terminal-exec >/dev/null 2>&1; then",
        "  launch xdg-terminal-exec \"$SHELL_BIN\" -lc \"$AGY_RUN\"",
        "elif command -v kitty >/dev/null 2>&1; then",
        "  launch kitty --directory \"$HOME\" \"$SHELL_BIN\" -lc \"$AGY_RUN\"",
        "elif command -v alacritty >/dev/null 2>&1; then",
        "  launch alacritty --working-directory \"$HOME\" -e \"$SHELL_BIN\" -lc \"$AGY_RUN\"",
        "elif command -v ghostty >/dev/null 2>&1; then",
        "  launch ghostty -e \"$SHELL_BIN\" -lc \"$AGY_RUN\"",
        "elif command -v ptyxis >/dev/null 2>&1; then",
        "  launch ptyxis -- \"$SHELL_BIN\" -lc \"$AGY_RUN\"",
        "elif command -v xterm >/dev/null 2>&1; then",
        "  launch xterm -e \"$SHELL_BIN\" -lc \"$AGY_RUN\"",
        "else",
        "  exit 127",
        "fi # agy-term-" + tag
    ];
    return lines.join("\n");
}
