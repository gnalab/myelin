pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// The lines of a Box's form (FormRow, FormActions, Note): rowGap apart and under the box's head row, like
// the box's own rows; the Box gives the room above and below. Its controls take the form size (Place.js).
ColumnLayout {
    readonly property string place: "form"

    Layout.fillWidth: true
    spacing: Theme.rowGap
}
