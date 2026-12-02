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
    return hours + "h " + (mins % 60) + "m ago";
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
