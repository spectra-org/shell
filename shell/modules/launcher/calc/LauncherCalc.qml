import Quickshell
import QtQuick
import "../../../core"
import "../modes.js" as Modes

// The launcher's calculator (095): the daemon evaluates the search; a reply
// counts only for the search it was asked for. Data only.
Scope {
    id: root

    property string query: ""
    property string prefix: ">"
    // The launcher's parsed mode and the rest of the query after it.
    property string mode: "apps"
    property string rest: ""

    property var calc: ({
            expr: "",
            value: null,
            error: null
        })
    readonly property string calcExpr: mode === "calc" ? rest : (mode === "apps" ? query : "")

    // Called from the launcher's onQueryChanged with the new query: parses
    // it itself. The bindings that hang off `query` (parsed, mode, calcExpr)
    // may not have caught up yet in that handler, and reading them asked for
    // the previous search: the result came one keystroke late and never
    // matched (the live bug).
    function ask(query: string, prefix: string): void {
        const p = Modes.parse(query, prefix);
        const expr = (p.mode === "calc" ? p.rest : (p.mode === "apps" ? query : "")).trim();
        if (expr === "" && p.mode !== "calc") {
            calc = {
                expr: "",
                value: null,
                error: null
            };
            return;
        }
        Daemon.send({
            type: "calc",
            expr: expr,
            force: p.mode === "calc"
        });
    }

    Connections {
        target: Daemon
        function onMessage(msg) {
            if (msg.type === "calc" && msg.expr === root.calcExpr.trim())
                root.calc = {
                    expr: msg.expr,
                    value: msg.value ?? null,
                    error: msg.error ?? null
                };
        }
    }

    // The calculator's row, or null.
    readonly property var row: {
        if (calc.expr !== calcExpr.trim())
            return null;
        if (calc.value !== null)
            return {
                kind: "calc",
                id: "calc:" + calc.value,
                name: "= " + calc.value,
                description: calc.expr,
                value: calc.value
            };
        if (mode === "calc")
            return {
                kind: "calc",
                id: "calc:error",
                name: calc.error ?? "Type an expression",
                description: calc.expr,
                value: null
            };
        return null;
    }
}
