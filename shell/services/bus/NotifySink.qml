pragma ComponentBehavior: Bound

import QtQuick

// The notifications' provider for Bus: overrides post, registers itself
QtObject {
    // Fields: Notifications.post's
    function post(d: var): void {
    }
}
