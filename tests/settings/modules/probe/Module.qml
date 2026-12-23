import QtQuick
import qs.registry

ModuleSpec {
    name: "probe"
    settings: [
        Key {
            key: "probe.interval"
            value: 30
            min: 5
            integer: true
            unit: "s"
            doc: "Seconds."
        },
        Key {
            key: "probe.mode"
            value: "fast"
            oneOf: ["fast", "slow"]
            doc: "Mode."
        },
        Key {
            key: "probe.views"
            value: ["launcher"]
            among: "views"
            doc: "Views."
        },
        Key {
            key: "probe.colour"
            value: "#112233"
            color: true
            doc: "A colour."
        },
        Key {
            key: "probe.time"
            value: "10:00"
            pattern: /^[0-9][0-9]:[0-9][0-9]$/
            hint: "HH:MM"
            doc: "A time."
        },
        Key {
            key: "probe.names"
            value: ["ab"]
            each: x => x.length < 4 ? "" : "too long"
            whole: v => v.length > 2 ? "too many" : ""
            nonEmpty: true
            doc: "Names."
        },
        Key {
            key: "probe.numbers"
            value: []
            element: "number"
            doc: "Numbers."
        },
        Key {
            key: "probe.watch"
            value: []
            among: "views"
            doc: "Views, none by default."
        },
        Key {
            key: "bar.probe.dots"
            value: 3
            min: 1
            max: 9
            integer: true
            doc: "Dots."
        },
        Key {
            key: "other.x"
            value: 1
            doc: "Outside its prefixes."
        }
    ]
    barParts: BarPartSpec {
        name: "probe"
        zone: "right"
    }
}
