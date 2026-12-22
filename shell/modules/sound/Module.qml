// Sound: the default output's volume, the outputs, the apps playing audio
// and the microphone while an app records (Audio.qml, PipeWire) as a panel
// with a dock icon, set by the volume keys (`volume` IPC), with the volume
// and output peeks.
pragma ComponentBehavior: Bound

import QtQuick

import qs.registry

ModuleSpec {
    name: "sound"
    deps: ["pw-metadata"]
    settings: [
        Key {
            key: "sound.enable"
            value: true
            label: "Sound"
            doc: "the sound module (PipeWire): the sound panel and its dock icon, the volume keys (`myelin "
                + "ipc call volume`), the volume and output peeks. `false` turns it off."
        },
        Key {
            key: "sound.step"
            value: 5
            min: 1
            max: 50
            integer: true
            unit: "%"
            label: "Step"
            doc: "percent per volume key, and per scroll tick or Left/Right key on the sound panel's sliders "
                + "(1 to 50)."
        },
        Key {
            key: "sound.max"
            value: 100
            min: 100
            max: 150
            integer: true
            unit: "%"
            label: "Highest volume"
            doc: "the highest volume set from the shell, in percent (100 to 150): above 100 boosts the "
                + "output past its own full level; the sliders then mark 100 %."
        },
        Key {
            key: "sound.hide"
            value: []
            element: "string"
            label: "Hidden outputs"
            doc: "outputs the sound panel's output Menu and Play on leave out, by PipeWire node name "
                + "(`pactl list short sinks`) or by the name they show, in any case; the output in use "
                + "still shows. The volume keys and the output peek are not affected."
        },
        Key {
            key: "sound.mic"
            value: true
            label: "Microphone"
            doc: "while an app records from a microphone: on the sound panel the "
                + "default input's volume and mute; on the bar a mic glyph before the tray icons of the first "
                + "`tray` part (the tray module's: none without one, with `tray.enable` false or without that "
                + "module), naming the apps on hover and opening the sound panel on a click. `false` hides "
                + "both."
        }
    ]
    panels: [
        PanelSpec {
            name: "sound"
            title: "Sound"
            icon: "volume-2"
            group: "listen"
            order: 10
            view: Qt.resolvedUrl("SoundView.qml")
        }
    ]
    peeks: [
        // A volume key: { level, muted }
        PeekSpec {
            kind: "volume"
            shape: "level"
            rank: "level"
            opens: "sound"
            fullscreen: "level"
            present: d => ({
                    icon: d.muted === true ? "volume-x" : "volume-2",
                    value: d.level,
                    muted: d.muted === true
                })
        },
        // The default output switched to another device: { name, headphones }
        PeekSpec {
            kind: "output"
            shape: "status"
            rank: "status"
            opens: "sound"
            fullscreen: "status"
            present: d => ({
                    icon: d.headphones ? "headphones" : "volume-2",
                    text: d.name ?? "",
                    value: "now playing here",
                    valueFit: "label"
                })
        }
    ]
}
