pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "../../lib/Exit.js" as Exit
import "CalcRules.js" as CalcRules

// Gallery fixture for modules/launcher/Calculator.qml: qalc's answers come
// from the world instead of a process.
//
// world.calculator: { qalc (found), pending (qalc still working: `waiting`
// 150 ms after the text changed, like the real one), answers:
// { <expression>: <qalc's answer> } (missing: qalc found no result) }
Singleton {
    id: root

    property string expression: ""

    readonly property var data: Fixture.world.calculator ?? {}
    readonly property bool qalcUsable: data.qalc ?? true
    readonly property bool forQalc: qalcUsable && safeForQalc(expression)

    readonly property string result: forQalc && !pending ? (data.answers ?? {})[expression] ?? "" : ""
    readonly property bool pending: forQalc && (data.pending ?? false)
    readonly property bool waiting: pending && waited

    property bool waited: false

    onExpressionChanged: {
        waited = false;
        debounce.restart();
    }

    Timer {
        id: debounce

        interval: 150
        onTriggered: root.waited = true
    }
    readonly property string error: result !== "" || pending ? "" : !qalcUsable ? Exit.notFound("qalc", "").text : forQalc ? "no result" : "not a calculation"

    // Copies nothing (the gallery's clipboard is the world's)
    function copy(text: string): void {
    }

    function looksLikeMath(text: string): bool {
        return CalcRules.looksLikeMath(text);
    }

    function safeForQalc(text: string): bool {
        return CalcRules.safeForQalc(text);
    }
}
