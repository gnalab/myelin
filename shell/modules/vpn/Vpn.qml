pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "VpnModel.js" as VpnModel

// VPN panel state: one source per backend (VpnNm, VpnTailscale, VpnCommand) in vpn.sources order,
// or each one found when it is empty. A source is a backend's plain `source` object (see
// VpnCommand.source for the fields); the view reads rows through row(kind, id) so lists keyed by
// id keep their rows. Unshown backends probe when the panel opens (at most every 30 s), never on a
// timer. Typed secrets go straight through answer() to the backend; none is kept here.
Singleton {
    id: root

    readonly property bool live: Settings.moduleOn("vpn")
    // Bound by VpnView
    property bool viewing: false
    readonly property var listed: Settings.values.vpn.sources
    readonly property bool auto: listed.length === 0

    // In the order shown without vpn.sources
    readonly property var backends: [nm, tailscale, command]
    readonly property var sources: {
        const order = auto ? backends : listed.map(k => backends.find(b => b.kind === k)).filter(b => b !== undefined);
        return order.filter(b => b.shown).map(b => b.source);
    }
    readonly property bool connected: VpnModel.connected(sources)
    readonly property bool connecting: VpnModel.connecting(sources)
    readonly property string title: VpnModel.title(sources)
    readonly property string subtitle: VpnModel.subtitle(sources)
    readonly property string findable: VpnModel.findable

    function backend(kind: string): var {
        return backends.find(b => b.kind === kind) ?? null;
    }

    function source(kind: string): var {
        return sources.find(s => s.kind === kind) ?? null;
    }

    function row(kind: string, id: string): var {
        return VpnModel.row(sources, kind, id);
    }

    function toggle(kind: string, on: bool): void {
        backend(kind)?.toggle(on);
    }

    // The header switch with several sources
    function toggleAll(on: bool): void {
        for (const s of VpnModel.switched(sources, on))
            toggle(s.kind, on);
    }

    function pick(kind: string, id: string): void {
        backend(kind)?.pick(id);
    }

    // Calls backend function `name` if that backend has it
    function call(kind: string, name: string, args: var): void {
        const b = backend(kind);
        if (b !== null && typeof b[name] === "function")
            b[name](...args);
    }

    function drop(kind: string, id: string): void {
        call(kind, "drop", [id]);
    }

    function cancel(kind: string, id: string): void {
        call(kind, "cancel", [id]);
    }

    // Typed values for a row's asks ({ <entry id>: text }), used once
    function answer(kind: string, id: string, values: var): void {
        call(kind, "answer", [id, values]);
    }

    function cancelAsk(kind: string): void {
        call(kind, "cancelAsk", []);
    }

    function cancelAsks(): void {
        for (const b of backends)
            call(b.kind, "cancelAsk", []);
    }

    function setKillSwitch(kind: string, on: bool): void {
        call(kind, "setKillSwitch", [on]);
    }

    function login(kind: string): void {
        call(kind, "login", []);
    }

    function refresh(): void {
        for (const b of backends)
            b.refresh();
    }

    onViewingChanged: if (viewing)
        refresh()

    VpnNm {
        id: nm

        live: root.live
        viewing: root.viewing
        listed: root.listed.includes(kind)
        auto: root.auto
    }

    VpnTailscale {
        id: tailscale

        live: root.live
        viewing: root.viewing
        listed: root.listed.includes(kind)
        auto: root.auto
    }

    VpnCommand {
        id: command

        live: root.live
        listed: root.listed.includes(kind)
        auto: root.auto
    }
}
