// The Runner of a test cut into the gallery shell (shell.sh's galleryqml;
// `import qs.testlib`), with the helpers the gallery's tests share. The test
// sets `gallery: root` and `body: body`, `pointer: pointer` for key(): the
// gallery shell's ids. Its own scene() waits on `shown`: a test declares no
// `shown` of its own.
import QtQuick

Runner {
    id: gr

    // The gallery shell (its scenarios and show()), the island's body (a
    // Loader) and the TestCase that sends pointer and key events
    property var gallery: null
    property var body: null
    property var pointer: null
    property bool shown: false

    // A gallery scenario by name, `more` merged over it; waits for its end
    function scene(name: var, more: var): var {
        const s = Object.assign({}, gallery.scenarios.find(x => x.name === name) ?? {
            name: name
        }, more ?? {});
        shown = false;
        gallery.show(s, () => gr.shown = true);
        return waitFor(() => gr.shown, 20000, `the scene ${name}`);
    }

    function panel(id: string): var {
        return body.item.panels[id];
    }

    function menu(): var {
        return body.item.menuLayer.menu;
    }

    // The entries' texts; the checked ones' texts
    function texts(entries: var): var {
        return Array.from(entries).map(e => e.text);
    }

    function checked(entries: var): var {
        return Array.from(entries).filter(e => e.checkState === Qt.Checked).map(e => e.text);
    }

    // A key pressed and released on the focused item
    function key(k: int, mods: int): void {
        pointer.keyClick(k, mods ?? Qt.NoModifier);
    }

    // `item`'s top and bottom inside `flick`'s view
    function inView(flick: var, item: var): bool {
        const y = item.mapToItem(flick, 0, 0).y;
        return y >= -0.5 && y + item.height <= flick.height + 0.5;
    }
}
