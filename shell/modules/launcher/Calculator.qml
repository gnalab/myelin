pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.services

import "CalcRules.js" as CalcRules

// The launcher's calculator: qalc answers each text 150 ms after the last change, one process at a
// time, stopped on new input and after 2 s. An answer that only repeats the text (qalc's "1 / 0" for
// 1/0, "5" for 5) is no result. What counts as a calculation and may go to qalc: CalcRules.js.
Singleton {
    id: root

    // Set by the launcher in its calculator mode and for a calculation in the app search
    property string expression: ""

    readonly property bool qalcUsable: Tools.available("qalc")
    readonly property bool forQalc: qalcUsable && safeForQalc(expression)

    // qalc's last answer, for `qalcFor`
    property string qalcFor: ""
    property string qalcText: ""
    property bool qalcFailed: false

    // "" while there is none
    readonly property string result: forQalc && qalcFor === expression && !qalcFailed ? qalcText : ""
    readonly property bool pending: forQalc && qalcFor !== expression
    // From 150 ms after the last change: the launcher shows "…" only then, so typing doesn't flicker
    readonly property bool waiting: pending && qalc.running
    // "" while there is a result or one is pending
    readonly property string error: result !== "" || pending ? "" : Tools.missing("qalc", "")?.text ?? (forQalc ? "no result" : "not a calculation")

    function looksLikeMath(text: string): bool {
        return CalcRules.looksLikeMath(text);
    }

    // The answer only repeats the text (spaces and its minus sign aside), or still divides by zero
    // (qalc answers 2*(1/0) with "2 / 0")
    function echoes(answer: string, text: string): bool {
        const bare = t => t.replace(/\s+/g, "").replace(/\u2212/g, "-");
        return bare(answer) === bare(text) || /\/\s*0(?![\d.])/.test(answer);
    }

    function safeForQalc(text: string): bool {
        return CalcRules.safeForQalc(text);
    }

    // Quickshell owns the selection and offers it while it runs. Called while the island still has the
    // keyboard: a Wayland compositor takes a new selection only from a client with focus.
    function copy(text: string): void {
        Quickshell.clipboardText = text;
    }

    // forQalc may not have followed the new text yet here: the timer decides
    onExpressionChanged: {
        if (qalc.running)
            qalc.running = false;
        debounce.restart();
    }

    Timer {
        id: debounce

        interval: 150
        onTriggered: {
            // Checked again: the text may have changed since
            if (!root.forQalc)
                return;
            // `--`: a leading minus is no option
            qalc.exec({
                command: ["qalc", "-t", "--", root.expression]
            });
        }
    }

    Process {
        id: qalc

        property string runningFor: ""

        stdout: StdioCollector {
            id: answer
        }

        onRunningChanged: {
            if (running) {
                runningFor = command[command.length - 1];
                deadline.restart();
            } else {
                deadline.stop();
            }
        }
        // Stopped ones (new input, the deadline) end with a signal (exit 1, CrashExit): ignored
        onExited: (code, status) => {
            if (status !== 0)
                return;
            const text = answer.text.trim().split("\n")[0] ?? "";
            root.qalcFor = runningFor;
            root.qalcFailed = code !== 0 || text === "" || root.echoes(text, runningFor);
            // qalc writes a minus as U+2212; an ASCII one pastes anywhere
            root.qalcText = text.replace(/\u2212/g, "-");
        }
    }

    Timer {
        id: deadline

        interval: 2000
        // Too slow: no result for that text
        onTriggered: {
            root.qalcFor = qalc.runningFor;
            root.qalcFailed = true;
            qalc.running = false;
        }
    }
}
