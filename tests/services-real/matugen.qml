//@ pragma StateDir $BASE/myelin
// Matugen (the real singleton) over the package's matugen with the shell's
// theme/matugen.toml: theme.source "custom" (settings.json) gives a scheme
// with every role Theme maps in both styles, and Theme shows it; then
// "wallpaper" over an image ($IMAGE, the output DP-1's) gives another.
import QtQuick
import Quickshell

import qs.services
import qs.theme
import qs.testlib

ShellRoot {
    id: root

    WallpaperSource {
        id: wall

        function urlFor(output: string): string {
            return output === "DP-1" ? "file://" + Quickshell.env("IMAGE") : "";
        }
    }

    Runner {
        id: t

        prefix: "matugen: "

        // Every role of Matugen.roles a "#rrggbb" in both styles
        function complete(s: var): bool {
            return s !== null && ["dark", "light"].every(m => Array.from(Matugen.roles).every(r => /^#[0-9a-f]{6}$/i.test(s[m]?.[r] ?? "")));
        }

        steps: [() => t.waitFor(() => Matugen.scheme !== null, 20000, "custom's scheme"), () => {
                t.ok("custom: every role in both styles", t.complete(Matugen.scheme), Matugen.scheme);
                t.check("custom: Theme shows it", [String(Theme.accent), String(Theme.ink)], [Matugen.scheme.dark.primary, Matugen.scheme.dark.on_surface]);
                t.ok("custom: dark and light differ", Matugen.scheme.dark.surface !== Matugen.scheme.light.surface, Matugen.scheme);
                Bus.wallpaper = wall;
                Matugen.outputName = "DP-1";
                const why = Settings.setOverride("theme.source", "wallpaper");
                t.check("set theme.source", why, "");
                return t.waitFor(() => Matugen.scheme?.inputs.source === "wallpaper", 20000, "the wallpaper's scheme");
            }, () => {
                t.ok("wallpaper: every role in both styles", t.complete(Matugen.scheme), Matugen.scheme);
                t.check("wallpaper: its image", Matugen.scheme.inputs.seed, Quickshell.env("IMAGE"));
            }]
    }
}
