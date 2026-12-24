pragma ComponentBehavior: Bound

import QtQuick

// The wallpaper's provider for Bus: overrides urlFor, registers itself
QtObject {
    // The file URL `output` shows; "" for none
    function urlFor(output: string): string {
        return "";
    }
}
