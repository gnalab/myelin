// Sound module runtime: volume and output peeks, the `volume` IPC target, Bus's mic provider
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.island

Scope {
    id: root

    MicProvider {}

    function peekVolume(volume: real, muted: bool): void {
        Peeks.level("volume", {
            level: volume,
            muted: muted
        });
    }

    // A key that changed nothing (at sound.max or 0) still peeks; a change peeks via `adjusted`
    function keyPressed(changed: bool): void {
        if (!changed && Audio.ready)
            peekVolume(Audio.volume, Audio.muted);
    }

    // Peeks show only over the rest notch or a peek, never while the sound panel is open
    Connections {
        target: Audio

        function onAdjusted(volume: real, muted: bool): void {
            root.peekVolume(volume, muted);
        }
        function onSwitched(name: string, headphones: bool): void {
            Peeks.status("output", {
                name: name,
                headphones: headphones
            });
        }
    }

    // myelin ipc call sound up|down|set <percent>|toggle: the default output's volume, by
    // sound.step up to sound.max; toggle mutes and unmutes it
    IpcHandler {
        target: "sound"

        function up(): void {
            root.keyPressed(Audio.stepVolume(1));
        }
        function down(): void {
            root.keyPressed(Audio.stepVolume(-1));
        }
        function set(percent: int): void {
            root.keyPressed(Audio.setVolume(percent / 100));
        }
        function toggle(): void {
            Audio.toggleMute();
        }
    }
}
