import QtQuick

// PwObjectTracker for a copy beside FakePw: binds its objects (sets their
// `ready`) a tick later, as the real tracker does (setting it at once
// reorders what the service sees after a sink switch)
QtObject {
    property var objects: []
    onObjectsChanged: {
        const list = objects;
        Qt.callLater(() => {
            for (const o of list)
                if (o)
                    o.ready = true;
        });
    }
}
