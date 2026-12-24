// Display: brightness of the laptop panel, external monitors (DDC/CI) and the keyboard light
// (Brightness.qml) as two sections of the shared Look panel (Keyboard, then Display, under the
// wallpaper), set by the brightness keys (`display` IPC) with a level peek.
pragma ComponentBehavior: Bound

import QtQuick

import qs.registry

ModuleSpec {
    name: "display"
    settings: [
        Key {
            key: "display.enable"
            value: true
            label: "Display"
            doc: "the display module: brightness of the laptop's panel, external monitors (DDC/CI) and the keyboard light, as the Keyboard and Display sections of the Look panel, the brightness keys (`myelin ipc call display`) and their peeks. `false` turns it off (the Look panel stays while the wallpaper module is on)."
        },
        Key {
            key: "display.step"
            value: 5
            min: 1
            max: 50
            integer: true
            unit: "%"
            label: "Step"
            doc: "percent per brightness key, and per scroll tick or Left/Right key on a level of the Look panel (1 to 50)."
        },
        Key {
            key: "display.min"
            value: 1
            min: 0
            max: 100
            integer: true
            unit: "%"
            label: "Lowest level"
            doc: "the lowest level of the laptop's panel, in percent of its raw range (0 to 100, through `display.exponent`); never below one raw step, so the panel never goes black. The level bar and the keys' 0 % is this level."
        },
        Key {
            key: "display.ddc"
            value: true
            label: "External monitors"
            doc: "external monitors over DDC/CI (ddcutil)."
        },
        Key {
            key: "display.keys"
            value: "focused"
            oneOf: ["all", "focused"]
            label: "Keys change"
            doc: "what the brightness keys change: the display on the `\"focused\"` output (all when that output has none) or `\"all\"` displays; a linked display (its link in the Look panel) moves every linked display with it either way."
        },
        Key {
            key: "display.exponent"
            value: 4
            step: 0.5
            min: 1
            max: 10
            label: "Exponent"
            doc: "the most the laptop panel's curve bends: level = ((raw - lowest) / (max - lowest)) ^ (1 / exponent), like `brightnessctl -e` from the lowest level up (1 to 10; 1: linear; brightnessctl's is 4). A panel with few raw steps gets a flatter curve, so one raw step up from the lowest is at most one `display.step` (max 100, step 5: about 1.5). External monitors and the keyboard light are always linear."
            advanced: true
        }
    ]
    // The settings page names and places the group by its first titled section (Display)
    sections: [
        SectionSpec {
            panel: "look"
            view: "KeyboardSection"
            order: 20
        },
        SectionSpec {
            panel: "look"
            view: "DisplaySection"
            order: 30
            title: "Display"
            icon: "monitor"
        }
    ]
    // A click on one opens the Look panel, the keyboard on its level
    peeks: [
        // A brightness key: { level, output } (the display's row takes the keys)
        PeekSpec {
            kind: "brightness"
            shape: "level"
            rank: "level"
            opens: "look"
            section: "look.display"
            fullscreen: "level"
            present: d => ({
                        icon: "sun",
                        value: d.level
                    })
        },
        // A keyboard light key: { level }
        PeekSpec {
            kind: "keyboard"
            shape: "level"
            rank: "level"
            opens: "look"
            section: "look.keyboard"
            fullscreen: "level"
            present: d => ({
                        icon: "keyboard",
                        value: d.level
                    })
        }
    ]
}
