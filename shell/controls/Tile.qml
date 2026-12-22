pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// An action as an icon over its label, without a frame (the power panel's actions). A click or Space
// emits `clicked`. Tiles in a row share its width evenly. `lit` (a toggle that is on): the accent fill,
// the selection fill under the pointer. `holding` (the view times the hold): a ring around the glyph
// fills to `progress` (0 to 1). `armed` (a second click runs it): glyph and label in bad. A press takes
// no keyboard focus.
T.AbstractButton {
    id: root

    // A toggle (lit while on)
    property bool toggles: false
    property bool lit: false
    property bool holding: false
    property real progress: 0
    property bool armed: false
    // Its glyph's and label's colour
    readonly property color ink: armed ? Theme.bad : lit || holding ? Theme.accentInk : hovered ? Theme.ink : Theme.inkDim

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitWidth: Math.max(label.implicitWidth, Theme.tileIconSize) + 2 * Theme.rowPadding
    implicitHeight: Theme.tileHeight
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checkable: toggles
    Accessible.checked: lit

    // A held key clicks once: its repeats never reach the button, nor the view
    Keys.onPressed: event => event.accepted = event.isAutoRepeat && [Qt.Key_Space, Qt.Key_Select, Qt.Key_Return, Qt.Key_Enter].includes(event.key)
    Keys.onReleased: event => event.accepted = event.isAutoRepeat && [Qt.Key_Space, Qt.Key_Select, Qt.Key_Return, Qt.Key_Enter].includes(event.key)

    // A pointer press hides the focus ring (passive: the press stays the tile's)
    PointHandler {
        onActiveChanged: if (active)
            ring.pointerUsed()
    }

    background: Item {
        HoverFill {
            radius: Theme.rowRadius
            color: Theme.accentLit
            shown: root.lit && !root.hovered && !root.pressed
        }

        HoverFill {
            radius: Theme.rowRadius
            color: root.pressed || root.lit ? Theme.selection : Theme.hover
            shown: root.hovered || root.pressed || root.holding
        }

        FocusRing {
            id: ring

            control: root
            cornerRadius: Theme.rowRadius
        }
    }

    contentItem: Item {
        ColumnLayout {
            id: column

            anchors.centerIn: parent
            spacing: Theme.gap

            Icon {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Theme.tileIconSize
                implicitHeight: Theme.tileIconSize
                name: root.icon.name
                color: root.ink

                // The hold ring: a track and the accent's arc clockwise from the top, outside the layout so
                // the label stays put
                Canvas {
                    id: holdRing

                    anchors.centerIn: parent
                    width: Theme.holdRingSize
                    height: Theme.holdRingSize
                    visible: root.holding

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const w = Theme.holdRingWidth;
                        const c = width / 2;
                        const r = c - w / 2;
                        ctx.lineWidth = w;
                        ctx.beginPath();
                        ctx.arc(c, c, r, 0, 2 * Math.PI);
                        ctx.strokeStyle = Theme.track;
                        ctx.stroke();
                        if (root.progress > 0) {
                            ctx.beginPath();
                            ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(1, root.progress));
                            ctx.lineCap = "round";
                            ctx.strokeStyle = Theme.accentInk;
                            ctx.stroke();
                        }
                    }

                    // Repaints on anything the drawing reads
                    readonly property var drawn: [root.progress, root.holding, Theme.track, Theme.accentInk, Theme.holdRingWidth, width]
                    onDrawnChanged: requestPaint()
                }
            }

            Label {
                id: label

                Layout.alignment: Qt.AlignHCenter
                text: root.text
                elide: Text.ElideNone
                color: root.ink
                font.pixelSize: Theme.smallFontSize
            }
        }
    }
}
