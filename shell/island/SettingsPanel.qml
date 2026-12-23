pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.services

// A ListPanel whose rows change settings keys through the overrides: change() keeps a refusal in `refused`
// for its row to show; openChoices() opens a key's choices as a Menu; copyText() puts a text on the
// clipboard (and in `lastCopy`, for the tests).
ListPanel {
    id: root

    // { key, text }, or null
    property var refused: null
    property string lastCopy: ""

    // "" or why not (shown on its row)
    function change(key: string, value: var): string {
        const why = Settings.setOverride(key, value);
        refused = why === "" ? null : {
            key: key,
            text: Settings.refusalShown(key, why)
        };
        return why;
    }

    function copyText(text: string): void {
        lastCopy = text;
        Quickshell.clipboardText = text;
    }

    // `entries` ({ text, value, ... }) as a Menu at `anchor`, the key's value checked; a pick sets it
    function openChoices(anchor: Item, key: string, entries: var): void {
        const v = Settings.valueAt(key);
        IslandState.openMenu({
            anchorItem: anchor,
            entries: entries.map(e => Object.assign({
                    checkState: e.value === v ? Qt.Checked : Qt.Unchecked
                }, e)),
            onPick: e => root.change(key, e.value)
        });
    }
}
