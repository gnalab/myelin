pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// A wide peek kind's content (PeekSpec.content): the sheet (PeekView) fills its row's lead and two lines from
// these properties; the children stand in the row's end slot, Theme.rowPadding apart. With `slotWraps` they
// move to a line of their own under the texts (the sheet sets `below`) when beside them the first line would
// keep fewer than three words (ItemRow.endWraps). Controls
// that take clicks wait until the peek has been fully in for `armDelay` with the same `armKey`, so a click
// meant for what was there before never lands on them.
RowLayout {
    // PeekView.info: the peek's data, kept while it fades out
    property var info: ({})
    property bool hovered: false

    // The first line, in tabular digits with tabularTitle, in titleTone (a Label tone)
    property string title
    property bool tabularTitle: false
    property string titleTone: ""
    // With richLine it is StyledText
    property string line
    property bool richLine: false
    property bool tabular: false
    // A picture, else a themed icon, else the glyph its app's name picks
    property string leadImage
    property string leadIcon
    property string leadApp
    // False once its event is gone while the peek fades out (no lead, no right slot)
    property bool present: true
    // False leaves the slot out (an empty one would still take a spacing in the row)
    property bool slotShown: true
    property bool slotWraps: false
    property bool below: false
    // Its controls, and a click on the peek, wait until the sheet has armed them
    property bool takesClicks: false
    // A new key restarts the wait; "": nothing to answer yet (with takesClicks its controls stay disabled)
    property string armKey
    // ms fully in with the same armKey
    property int armDelay: 0

    // Once armed: true when the content handled it; false lets the sheet open what its PeekSpec opens
    function clicked(): bool {
        return false;
    }

    // Before the sheet ends it ("dismissed")
    function rightClicked(): void {
    }

    spacing: Theme.rowPadding
}
