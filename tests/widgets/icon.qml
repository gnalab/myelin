//@ pragma StateDir $BASE/myelin
// Icon on its own (tests/widgets/test.sh): a known name draws its file, a
// missing name draws nothing and warns once (test.sh counts the warning),
// a transparent colour or an empty name draws nothing.
import QtQuick
import Quickshell

import qs.theme
import qs.widgets
import qs.testlib

ShellRoot {
    id: root

    // The image an Icon draws with
    function image(icon: Item): var {
        return t.find(icon, x => x.status !== undefined && x.source !== undefined);
    }

    FloatingWindow {
        implicitWidth: 200
        implicitHeight: 100
        visible: true
        color: "black"

        Row {
            Icon {
                id: known

                name: "wifi"
            }

            Icon {
                id: missing

                name: "no-such-icon"
            }

            // The same missing name again: still one warning
            Icon {
                id: missingAgain

                name: "no-such-icon"
            }

            Icon {
                id: clear

                name: "wifi"
                color: "transparent"
            }

            Icon {
                id: none

                name: ""
            }
        }
    }

    Runner {
        id: t

        prefix: "icon: "
        steps: [() => t.waitFor(() => root.image(known)?.status === Image.Ready && root.image(missing)?.status === Image.Error && root.image(missingAgain)?.status === Image.Error, 5000, "the icons loaded"), () => {
                t.check("a known name draws", [root.image(known).visible, root.image(known).status === Image.Ready], [true, true]);
                t.check("a missing name draws nothing", root.image(missing).status, Image.Error);
                t.check("a transparent colour draws nothing", root.image(clear).visible, false);
                t.check("an empty name draws nothing", [root.image(none).visible, String(root.image(none).source)], [false, ""]);
            }]
    }
}
