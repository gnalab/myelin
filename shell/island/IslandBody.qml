pragma ComponentBehavior: Bound

import QtQuick

import qs.modulelist
import qs.registry
import qs.theme
import qs.island.views

// The morphing island: the header (rest notch, peek or bar) and, under the
// bar, the dock as a lip whose sunken frame holds the open panel; IslandShape
// draws it as one outline from the animated numbers here. Every number has a
// Behavior whose duration comes from IslandState.motion, which go() sets
// before the mode: a Behavior reads its duration when its target moves, so
// never bind a duration to the mode, the header or the panel. The root is
// the island's focus scope (Escape no field took closes the island).
FocusScope {
    id: root

    required property string output

    // The panel views by registry id; the first of an id wins (the core's)
    readonly property var panels: {
        const map = {};
        for (const list of [panelViews.children, modulePanels.children]) {
            for (const child of list) {
                const view = child as PanelView;
                if (view && !(view.viewId in map))
                    map[view.viewId] = view;
            }
        }
        return map;
    }
    readonly property IslandView header: IslandState.mode === "rest" ? rest : IslandState.mode === "peek" ? (IslandState.peekSlot === 0 ? peekA : peekB) : bar
    readonly property IslandView panel: panels[IslandState.mode] ?? null
    readonly property bool wantsKeyboard: panel ? panel.wantsKeyboard : false
    readonly property bool lendsKeyboard: panel ? panel.lendsKeyboard : false

    // The lip a panel opens in: Theme.panelWidth plus the frame's inset, never so
    // wide the bar's corners lose their curve; kept while a panel is open
    property real panelWidth: 0

    Binding {
        target: root
        property: "panelWidth"
        when: root.panel === null
        value: Math.min(bar.implicitWidth - Theme.lipClearance, Theme.panelWidth + 2 * Theme.frameInset)
        restoreMode: Binding.RestoreNone
    }

    property real cornerRadius: header.radius
    property real lipWidth: panel ? panelWidth : dock.implicitWidth
    property real lipBand: header === bar ? Theme.dockHeight + 2 * Theme.dockMargin : 0
    // A filtering list retargets the running animation on every key; no
    // debounce (it makes the frame bounce)
    property real frameHeight: panels[IslandState.mode]?.implicitHeight ?? 0

    readonly property real lipDepth: lipBand + frameHeight + Math.min(Theme.frameInset, frameHeight)
    // The fillets at the top edge: full while hanging, shrinking as it floats
    readonly property real filletR: Theme.edgeFillet * Math.max(0, 1 - y / Theme.floatGap)

    readonly property real extent: height + lipDepth

    focus: true
    Keys.onEscapePressed: IslandState.close()
    // Ctrl+Shift+Tab arrives as Backtab
    Keys.onPressed: event => {
        const tab = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab;
        if (!tab || !(event.modifiers & Qt.ControlModifier) || !root.panel)
            return;
        IslandState.stepPanel(event.key === Qt.Key_Backtab || event.modifiers & Qt.ShiftModifier ? -1 : 1, true);
        event.accepted = true;
    }

    // A registry entry without a view opens only the bar; a module's panel has
    // no view while its module is off
    Component.onCompleted: {
        for (const id of Views.ids) {
            if (IslandState.enabled(id) && !(id in panels))
                console.warn(`island: ${id} has no view in IslandBody`);
        }
        for (const id of Object.keys(panels)) {
            if (!Views.ids.includes(id))
                console.warn(`island: the view ${id} has no entry in shell/registry/Views.qml`);
        }
        IslandState.body = root;
    }
    opacity: IslandState.hidden ? 0 : 1

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.fadeOutDuration
            easing.type: Easing.OutCubic
        }
    }

    // On a whole px so the glyphs stay sharp (the tab is placed from it)
    readonly property real dockX: Math.round((width - dock.width) / 2)

    readonly property real drawerWidth: outline.lipWidth

    // The hit area: the header or the lip, whichever is wider, from the top of
    // the parent (a floating island's gap included)
    readonly property real hitWidth: Math.max(width, drawerWidth)
    readonly property real hitHeight: y + extent

    // The menu with its submenus, in hit-area coordinates; empty while none
    readonly property MenuLayer menuLayer: menus
    readonly property rect menuBox: menus.box

    // The bar never grows when a panel opens; while a panel stays open over a
    // narrowing bar it keeps the room the latched lip needs
    width: header === bar && panel ? Math.max(header.implicitWidth, lipWidth + Theme.lipClearance) : header.implicitWidth
    height: header.implicitHeight
    y: header.attached ? 0 : Theme.floatGap

    component Morph: NumberAnimation {
        duration: Theme.morph(IslandState.motion)
        easing.type: Theme.morphCurve(IslandState.motion)
    }

    Behavior on width {
        Morph {}
    }
    Behavior on height {
        Morph {}
    }
    Behavior on y {
        Morph {}
    }
    Behavior on cornerRadius {
        Morph {}
    }
    Behavior on lipWidth {
        Morph {}
    }
    Behavior on lipBand {
        Morph {}
    }
    Behavior on frameHeight {
        Morph {}
    }

    IslandShape {
        id: outline

        x: (root.width - width) / 2
        y: -root.y - outline.pad
        headerW: root.width
        headerH: root.height
        headerY: root.y
        cornerR: root.cornerRadius
        filletR: root.filletR
        // Never wider than the header leaves room for, so the header's bottom
        // corners keep their curve
        lipW: Math.max(0, Math.min(root.lipWidth, root.width - Theme.lipClearance))
        lipDepth: root.lipDepth
        frameH: root.frameHeight
        // Centred on the open icon (the last while closing), placed from the glyph
        // as drawn; it slides only on a panel switch
        tabX: root.dockX + dock.openCentre - root.width / 2

        Behavior on tabX {
            enabled: IslandState.motion === "switch"

            NumberAnimation {
                duration: Theme.morphSwitch
                easing.type: Theme.morphEasing
            }
        }
        tabRise: dock.openShown || !root.panel ? Math.min(root.frameHeight, Theme.dockMargin + (Theme.dockHeight + Theme.dockItemSize) / 2 + 1) : 0
    }

    // Cut by the lip while it folds up, faded with the bar
    Item {
        id: dockBand

        x: (root.width - width) / 2
        y: root.height
        width: outline.lipWidth
        height: root.lipBand
        clip: true

        Dock {
            id: dock

            panels: root.panels
            x: root.dockX - dockBand.x
            y: Theme.dockMargin
            opacity: root.header === bar ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: IslandState.motion === "close" ? Theme.dockFadeOut : Theme.dockFadeIn
                    easing.type: Easing.Linear
                }
            }
        }
    }

    Item {
        x: (root.width - width) / 2
        y: root.height + root.lipDepth - Math.min(Theme.frameInset, root.frameHeight) - height
        width: Math.max(0, outline.lipWidth - 2 * Theme.frameInset)
        height: root.frameHeight
        clip: true

        Item {
            id: panelViews

            anchors.horizontalCenter: parent.horizontalCenter
            width: root.panelWidth - 2 * Theme.frameInset
            height: parent.height

            SettingsView {
                id: settingsView
                viewId: "settings"
                active: root.panel === settingsView
            }

            Panels {
                id: modulePanels
                current: root.panel
            }
        }
    }

    // Views keep their size and stay centred: the shape reveals them as it grows
    Item {
        anchors.fill: parent
        clip: true

        RestView {
            id: rest
            anchors.centerIn: parent
            output: root.output
            // Gone while hidden, so the dots don't flash under a peek over a fullscreen
            // window
            active: root.header === rest && !IslandState.hidden
        }

        PeekView {
            id: peekA
            anchors.centerIn: parent
            slot: 0
            active: root.header === peekA
        }

        PeekView {
            id: peekB
            anchors.centerIn: parent
            slot: 1
            active: root.header === peekB
        }

        BarView {
            id: bar
            anchors.centerIn: parent
            output: root.output
            active: root.header === bar
        }
    }

    // The hit area's place. While the island lends the keyboard the menu would
    // still show (it is a popup in the window's overlay), so it closes.
    MenuLayer {
        id: menus

        x: (root.width - root.hitWidth) / 2
        y: -root.y
        width: root.hitWidth
        height: root.hitHeight
    }

    onLendsKeyboardChanged: if (lendsKeyboard)
        menus.close()
}
