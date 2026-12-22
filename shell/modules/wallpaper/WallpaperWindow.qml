pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.lib
import qs.services

// One output's wallpaper: a background layer surface ("myelin-wallpaper"), no input, in
// wallpaper.color with the image Wallpapers names on top. A new image loads into the hidden one of
// two Images and crossfades in (wallpaper.transition ms, none for the first); the old one is then
// emptied, so an output holds one full-size image. "cover" and "contain" decode at the window's
// device-pixel size; "center" needs the native size. A failed load (gone, broken, over Qt's 256 MB
// limit) warns once per path and keeps the shown image; with none yet it tries wallpaper.default,
// then shows only the colour.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    readonly property var config: Settings.values.wallpaper
    // qmllint disable missing-property
    readonly property string output: screen ? screen.name : ""
    // qmllint enable missing-property

    // Preview included; `fallback` applies on a first load
    readonly property string wanted: Wallpapers.shownFor(output)
    readonly property string fallback: Paths.expand(config.default)
    readonly property bool sized: width > 0 && height > 0

    // Image showing (null: none yet) and its path; the path loading into the other
    property Image front: null
    property string shown: ""
    property string loading: ""
    readonly property Image back: front === one ? two : one
    // Fading out during a crossfade
    property Image leaving: null

    readonly property bool scaled: config.fill !== "center"
    readonly property int fill: ({
            cover: Image.PreserveAspectCrop,
            contain: Image.PreserveAspectFit,
            center: Image.Pad
        })[config.fill] ?? Image.PreserveAspectCrop

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: config.color

    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "myelin-wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}

    function update(): void {
        if (!sized)
            return;
        load(wanted !== "" ? wanted : fallback);
    }

    function load(p: string): void {
        if (p === "") {
            endFade();
            loading = "";
            back.source = "";
            if (front)
                front.source = "";
            front = null;
            shown = "";
            return;
        }
        // Back to the shown image: a pending load is dropped
        if (p === shown) {
            loading = "";
            back.source = "";
            return;
        }
        if (p === loading)
            return;
        endFade();
        loading = p;
        back.opacity = 0;
        back.z = 1;
        if (front)
            front.z = 0;
        back.source = Paths.url(p);
    }

    function loaded(ok: bool): void {
        const p = loading;
        loading = "";
        if (!ok) {
            back.source = "";
            Log.warnOnce("wallpaper", p, `can't load ${p}`);
            if (front === null && p !== fallback)
                load(fallback);
            return;
        }
        const old = front;
        front = back;
        shown = p;
        if (old === null || config.transition === 0) {
            front.opacity = 1;
            if (old)
                old.source = "";
            return;
        }
        leaving = old;
        fade.target = front;
        fade.duration = config.transition;
        fade.restart();
    }

    function endFade(): void {
        if (!leaving)
            return;
        fade.stop();
        front.opacity = 1;
        leaving.source = "";
        leaving = null;
    }

    onWantedChanged: update()
    onFallbackChanged: if (front === null)
        update()
    onSizedChanged: update()

    NumberAnimation {
        id: fade

        property: "opacity"
        from: 0
        to: 1
        easing.type: Easing.InOutQuad
        onFinished: root.endFade()
    }

    component Wall: Image {
        id: wall

        anchors.fill: parent
        opacity: 0
        asynchronous: true
        // Full-size images aren't kept in Qt's cache: one per monitor at most
        cache: false
        // A new sourceSize (size or scale change) reloads; the old pixels stay meanwhile
        retainWhileLoading: true
        fillMode: root.fill
        sourceSize: root.scaled ? Qt.size(root.width * root.devicePixelRatio, root.height * root.devicePixelRatio) : undefined
        onStatusChanged: {
            if (wall !== root.back || root.loading === "")
                return;
            if (status === Image.Ready)
                root.loaded(true);
            else if (status === Image.Error)
                root.loaded(false);
        }
    }

    Wall {
        id: one
    }

    Wall {
        id: two
    }
}
