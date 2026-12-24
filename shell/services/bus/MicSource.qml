pragma ComponentBehavior: Bound

import QtQuick

// The microphone's provider for Bus: binds `shown` and `apps`, registers itself
QtObject {
    // An app records and the shell shows it
    property bool shown: false
    property list<string> apps: []
}
