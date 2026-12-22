//@ pragma StateDir $BASE/myelin
// The launcher's Calculator on its own (the real singleton) over the
// package's qalc: an answer, qalc's minus sign made ASCII, an answer that
// only repeats the text (1/0) as no result, text that never goes to qalc,
// and the "auto" gate (looksLikeMath).
import QtQuick
import Quickshell

import qs.modules.launcher
import qs.services
import qs.testlib

ShellRoot {
    Runner {
        id: t

        prefix: "calc: "

        // Calculator.expression = text, then until qalc answered (or the
        // text never goes to it)
        function ask(text: string): var {
            Calculator.expression = text;
            return waitFor(() => !Calculator.pending, 5000, `qalc answered ${text}`);
        }

        steps: [() => t.waitFor(() => Tools.checked, 10000, "the tool look-up"), () => {
                t.ok("qalc found on the package's PATH", Calculator.qalcUsable);
                t.check("auto: a calculation", ["12*7", "3-2", " 2*(3+4)^2 ", "-5+1"].map(s => Calculator.looksLikeMath(s)), [true, true, true, true]);
                t.check("auto: no calculation", ["5", "-5", "steam", "5 km to mi", "sqrt(2)+1", "x-1"].map(s => Calculator.looksLikeMath(s)), [false, false, false, false, false, false]);
                return t.ask("2*(3+4)^2");
            }, () => {
                t.check("answer", [Calculator.result, Calculator.error], ["98", ""]);
                return t.ask("-2^2");
            }, () => {
                t.check("answer: an ASCII minus", Calculator.result, "-4");
                return t.ask("1/0");
            }, () => {
                t.check("an answer repeating the text: no result", [Calculator.result, Calculator.error], ["", "no result"]);
                return t.ask("2*(1/0)");
            }, () => {
                t.check("an answer still dividing by zero: no result", [Calculator.result, Calculator.error], ["", "no result"]);
                return t.ask("5");
            }, () => {
                t.check("a plain number: no result", [Calculator.result, Calculator.error], ["", "no result"]);
                Calculator.expression = "2 export(1)";
                t.check("never to qalc: nothing pending", [Calculator.forQalc, Calculator.pending, Calculator.result, Calculator.error], [false, false, "", "not a calculation"]);
            }]
    }
}
