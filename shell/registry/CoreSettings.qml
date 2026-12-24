pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// The core's settings keys, joined by Settings with the modules' in this order. Imports only QtQuick,
// Quickshell and this folder: the Nix settings check runs Settings with only the registry beside it.
Singleton {
    id: root

    // The settings page's groups, in order: { title, icon, words (first words of its keys) }; the modules'
    // groups go at { modules: true }, in dock order. Every core key's first word is in one group.
    readonly property var groups: [
        {
            title: "Island",
            icon: "app-window",
            words: ["island"]
        },
        {
            title: "Bar",
            icon: "ellipsis",
            words: ["bar", "workspaces", "clock", "battery"]
        },
        {
            title: "Dock",
            icon: "panel-top",
            words: ["dock"]
        },
        {
            title: "Peeks",
            icon: "bell",
            words: ["peek"]
        },
        {
            title: "Look",
            icon: "sun",
            words: ["theme", "fonts"]
        },
        {
            modules: true
        },
        {
            title: "Settings",
            icon: "settings",
            words: ["settings"]
        },
        {
            title: "Lock and idle",
            icon: "lock",
            words: ["lock", "idle"]
        }
    ]

    readonly property list<Key> keys: [
        Key {
            key: "fonts.ui"
            value: "Adwaita Sans"
            label: "Font"
            doc: "the island's font, for all its text but code, commands and keys."
        },
        Key {
            key: "fonts.mono"
            value: "Adwaita Mono"
            label: "Monospace font"
            doc: "the font of code, commands and keys: the launcher's command and calculator rows, key hints."
        },
        Key {
            key: "fonts.size"
            value: 12
            min: 8
            max: 24
            integer: true
            unit: "px"
            label: "Font size"
            doc: "the island's font size in px (whole, 8 to 24) before `island.scale`, also its unit: everything that holds text grows with it (the bar's and rows' heights, dock items, panel widths, peeks); secondary text is 1 px smaller, small labels and key hints 2 px (then both scaled). The side notches and the lock screen keep their own sizes."
        },
        Key {
            key: "theme.source"
            value: "gnome"
            oneOf: ["gnome", "wallpaper", "custom"]
            label: "Colours"
            doc: "where the island's colours come from: `\"gnome\"`, libadwaita's colours with GNOME's accent (`accent-color`); `\"wallpaper\"`, Material You's colours (matugen) from the wallpaper of the island's monitor, while the wallpaper module shows an image (else GNOME's); `\"custom\"`, Material You's colours from `theme.accent`. Until matugen first answers, the last kept scheme, else GNOME's colours; when matugen is missing or fails (the log says why), GNOME's colours."
        },
        Key {
            key: "theme.accent"
            value: "#3584e4"
            pattern: /^#[0-9a-fA-F]{6}$/
            hint: "#rrggbb"
            color: true
            label: "Accent colour"
            doc: "the colour `theme.source` `\"custom\"` makes its Material You colours of, as `#rrggbb`; the accent comes out near it, the grounds and text tinted by it."
            needs: ({
                    key: "theme.source",
                    value: "custom",
                    text: "Needs custom colours"
                })
        },
        Key {
            key: "theme.scheme"
            value: "scheme-tonal-spot"
            oneOf: ["scheme-tonal-spot", "scheme-content", "scheme-expressive", "scheme-fidelity", "scheme-fruit-salad", "scheme-monochrome", "scheme-neutral", "scheme-rainbow", "scheme-vibrant"]
            label: "Scheme"
            doc: "the Material You scheme of `\"wallpaper\"` and `\"custom\"` (matugen's `--type`): `\"scheme-tonal-spot\"` (matugen's default: the colour's hue, softened), `\"scheme-content\"` and `\"scheme-fidelity\"` (the colour itself), `\"scheme-rainbow\"` (its hue, a little stronger), `\"scheme-vibrant\"` (its hue at full colour), `\"scheme-expressive\"` and `\"scheme-fruit-salad\"` (other hues), `\"scheme-neutral\"` (nearly grey) or `\"scheme-monochrome\"` (grey). Nothing with `\"gnome\"`."
            needs: ({
                    key: "theme.source",
                    not: "gnome",
                    text: "Needs the wallpaper or custom colours"
                })
        },
        Key {
            key: "theme.contrast"
            value: 0
            step: 0.05
            min: 0
            max: 1
            label: "Contrast"
            doc: "the contrast of `\"wallpaper\"` and `\"custom\"`, 0 to 1 (matugen's `--contrast`): 0 is Material You's standard, 1 the most (secondary text then as strong as the main text). The status colours (charging, warnings) stay as they are. Nothing with `\"gnome\"`."
            shownAs: ({
                    unit: "%",
                    factor: 100,
                    step: 5
                })
            needs: ({
                    key: "theme.source",
                    not: "gnome",
                    text: "Needs the wallpaper or custom colours"
                })
        },
        Key {
            key: "theme.mode"
            value: "auto"
            oneOf: ["auto", "dark", "light"]
            label: "Style"
            doc: "`\"auto\"` (GNOME's `color-scheme`), `\"dark\"` or `\"light\"`: the light or dark style whatever GNOME says, for every `theme.source`."
        },
        Key {
            key: "theme.labels"
            value: "heading"
            oneOf: ["heading", "caps"]
            label: "Section labels"
            doc: "section labels (Apps, Pinned, Other displays, ...): `\"heading\"`, a bold heading in sentence case at the text size, or `\"caps\"`, small, upper case and letter-spaced in the muted text colour."
        },
        Key {
            key: "theme.export.gtk4"
            value: false
            label: "GTK 4 and libadwaita"
            doc: "the island's colours for GTK 4 and libadwaita (needs matugen), written to `<state>/theme/gtk4.css`: libadwaita's named colours, for `~/.config/gtk-4.0/gtk.css` to import; apps read it when they start."
            advanced: true
        },
        Key {
            key: "theme.export.gtk3"
            value: false
            label: "GTK 3"
            doc: "the island's colours for GTK 3 (needs matugen), written to `<state>/theme/gtk3.css`: GTK 3's and libadwaita's named colours, for `~/.config/gtk-3.0/gtk.css` to import; themes that read them (adw-gtk3) take them, when an app starts."
            advanced: true
        },
        Key {
            key: "theme.export.qt6ct"
            value: false
            label: "Qt (qt6ct)"
            doc: "the island's colours for Qt (qt6ct) (needs matugen), written to `<state>/theme/qt6ct-colors.conf`: a qt6ct colour scheme, for `color_scheme_path` (with `custom_palette=true`) in qt6ct.conf; Qt apps read it when they start."
            advanced: true
        },
        Key {
            key: "theme.export.niri"
            value: false
            label: "niri"
            doc: "the island's colours for niri (needs matugen), written to `<state>/theme/niri.kdl`: the focus ring's, borders' and tab indicators' colours, for an `include` at the end of niri's config.kdl; niri reloads it on its own."
            advanced: true
        },
        Key {
            key: "theme.export.hyprland"
            value: false
            label: "Hyprland"
            doc: "the island's colours for Hyprland (needs matugen), written to `<state>/theme/hyprland.lua`: the border colours, for a `require` at the end of hyprland.lua; Hyprland reloads it on its own."
            advanced: true
        },
        Key {
            key: "theme.export.kitty"
            value: false
            label: "kitty"
            doc: "the island's colours for kitty (needs matugen), written to `<state>/theme/kitty.conf`: text, background, cursor, selection and tab colours, for an `include` in kitty.conf; running kittys reload (SIGUSR1)."
            advanced: true
        },
        Key {
            key: "theme.export.foot"
            value: false
            label: "foot"
            doc: "the island's colours for foot (needs matugen), written to `<state>/theme/foot.ini`: text, background, cursor and selection colours (both colour themes), for an `include=` in foot.ini's main section; foot reads it when it starts."
            advanced: true
        },
        Key {
            key: "theme.export.alacritty"
            value: false
            label: "Alacritty"
            doc: "the island's colours for Alacritty (needs matugen), written to `<state>/theme/alacritty.toml`: text, background, cursor and selection colours, for an `import` in alacritty.toml's [general]; Alacritty reloads it on its own (its own settings win)."
            advanced: true
        },
        Key {
            key: "theme.export.ghostty"
            value: false
            label: "Ghostty"
            doc: "the island's colours for Ghostty (needs matugen), written to `<state>/theme/ghostty.conf`: text, background, cursor and selection colours, for a `config-file` in Ghostty's config; running Ghosttys reload (SIGUSR2)."
            advanced: true
        },
        Key {
            key: "island.output"
            value: ""
            label: "Main monitor"
            doc: "the monitor that carries the island, by output name (e.g. `DP-1`) or a part of the model name. Empty: the largest monitor."
        },
        Key {
            key: "island.hover.open"
            value: true
            label: "Open on hover"
            doc: "the pointer at the top edge opens the bar; `false`: it can't (keybinds, IPC and peeks only)."
        },
        Key {
            key: "island.hover.delay"
            value: 120
            min: 0
            integer: true
            unit: "ms"
            label: "Hover delay"
            doc: "ms the pointer rests on the notch before the bar opens (a whole number, 0 or more)."
        },
        Key {
            key: "island.hover.leave"
            value: 350
            min: 0
            integer: true
            unit: "ms"
            label: "Hover close delay"
            doc: "ms after the pointer left a hover-opened bar until it closes (a whole number, 0 or more)."
        },
        Key {
            key: "island.closeDelay"
            value: 3000
            step: 100
            min: 0
            unit: "ms"
            label: "Close delay"
            doc: "ms after the pointer left a pinned state until it closes; `0`: a pinned state never closes on leave (Escape, a click outside or its action done close it)."
        },
        Key {
            key: "island.separator"
            value: "hairline"
            oneOf: ["hairline", "groove", "auto"]
            label: "Separator"
            doc: "the line between the bar and the dock: `\"hairline\"` (one faded line), `\"groove\"` (a dark line over a light one) or `\"auto\"` (the groove on a dark surface, the hairline on a light one)."
        },
        Key {
            key: "island.shadow"
            value: true
            label: "Shadow"
            doc: "the drop shadow under the island (Adwaita's popover shadow, with a 1 px dark outline); `false`: none."
        },
        Key {
            key: "island.opacity"
            value: 0.97
            step: 0.01
            min: 0.8
            max: 1
            label: "Opacity"
            doc: "how opaque the bar, the dock and peeks are, 0.8 to 1; panels are 0.01 less."
            shownAs: ({
                    unit: "%",
                    factor: 100,
                    step: 1
                })
        },
        Key {
            key: "island.radius"
            value: 1
            step: 0.1
            min: 0
            max: 1.5
            label: "Corner radius"
            doc: "multiplies every corner radius of the island, 0 to 1.5; 0 is square."
            shownAs: ({
                    unit: "%",
                    factor: 100,
                    step: 10
                })
        },
        Key {
            key: "island.minHeight"
            value: 0
            step: 4
            min: 0
            integer: true
            unit: "px"
            label: "Smallest panel"
            doc: "the height a panel never goes under, in px (whole) before `island.scale`. 0: a row of tiles in the panel's padding (the power panel with its tiles alone). Raise it for roomier small panels (the content stays at the top). Never past a panel's 55 % of the output's height."
        },
        Key {
            key: "island.scale"
            value: 1.15
            step: 0.05
            min: 0.8
            max: 1.5
            label: "Scale"
            doc: "multiplies every size of the island, 0.8 to 1.5, on top of the output's own scale: heights, widths, gaps, icons, radii, the shadow and the font size (`fonts.size` 12 at 1.15 is 14 px text). The limits that are parts of the output (the bar's 60 % of its width, a panel's 55 % of its height, a peek's 40 %) stay as they are, and so do the side monitors' notch and the rest notch, and the lock screen (its own unit, from its screen's height and `lock.scale`)."
            shownAs: ({
                    unit: "%",
                    factor: 100,
                    step: 5
                })
        },
        Key {
            key: "island.motion"
            value: "full"
            oneOf: ["full", "reduced", "off"]
            label: "Motion"
            doc: "how the island moves. `\"full\"`: the shape morphs (open 200 ms, close 150 ms, panel to panel 180 ms, peeks 180 ms in) and content fades in during the morph, rising 4 px or sliding 12 px (times `island.scale`) towards the new dock icon; `\"reduced\"`: the shape jumps, content still fades, nothing rises, slides or pulses, text too long for its room (the media title) doesn't scroll, and the bar has no synth; `\"off\"`: nothing animates, states switch in one frame (no synth or scrolling either)."
        },
        Key {
            key: "island.speed"
            value: 1
            step: 0.1
            min: 0.5
            max: 2
            label: "Speed"
            doc: "divides every duration of the island's motion, 0.5 to 2: `2` is twice as fast, `0.5` half as fast."
            advanced: true
        },
        Key {
            key: "island.fullscreen.hide"
            value: true
            label: "Hide over fullscreen"
            doc: "a fullscreen window hides the rest notch on its monitor (and a side monitor's notch)."
        },
        Key {
            key: "island.escape"
            value: "clear"
            oneOf: ["clear", "close"]
            label: "Escape"
            doc: "Esc in a search field (the launcher's, the clipboard's, the settings page's): `\"clear\"` empties the field, closes on an empty one; `\"close\"` closes at once (in a settings group, Esc on the empty field goes back to the groups first)."
        },
        Key {
            key: "peek.hold.level"
            value: 1200
            step: 100
            min: 0
            unit: "ms"
            label: "Level peek time"
            doc: "ms a volume, brightness or keyboard light peek stays after the last key; 0: until clicked or dismissed. A notification's peek takes its time from `notifications.timeout`."
        },
        Key {
            key: "peek.hold.status"
            value: 1500
            step: 100
            min: 0
            unit: "ms"
            label: "Status peek time"
            doc: "ms a status peek (output or keyboard layout switched) stays; 0: until clicked or dismissed. The idle countdown stays until the dim lifts, whatever this is."
        },
        Key {
            key: "peek.level"
            value: true
            label: "Level peeks"
            doc: "volume, brightness and keyboard light keys peek."
        },
        Key {
            key: "peek.status"
            value: true
            label: "Status peeks"
            doc: "the default output switching to another device and the keyboard layout switching peek, and the idle dim counts down to the lock in a peek."
        },
        Key {
            key: "peek.fullscreen"
            value: "quiet"
            oneOf: ["quiet", "all", "none"]
            label: "Over fullscreen"
            doc: "what peeks while a fullscreen window covers the island's monitor: `\"quiet\"` (keys, critical notifications and pairing requests), `\"all\"` (also the other notifications but low ones, and status changes) or `\"none\"`. The notifications held back wait (see `notifications.fullscreenWait`), a pairing request until the window is gone; keys and status changes held back are dropped."
        },
        // The zones' defaults come from BarParts
        Key {
            key: "bar.left"
            value: BarParts.zoneDefault("left")
            among: "barParts"
            label: "Left"
            doc: "the parts in the bar's left zone, in order: `workspaces`, `clock`, `layout`, `battery`, and the parts modules bring (one takes no room while its module is off). A list may be empty and may name a part twice; an unknown name is left out."
        },
        Key {
            key: "bar.center"
            value: BarParts.zoneDefault("center")
            among: "barParts"
            label: "Centre"
            doc: "the parts in the bar's centre zone (in the middle of the bar), in order; the same parts and rules as `bar.left`."
        },
        Key {
            key: "bar.right"
            value: BarParts.zoneDefault("right")
            among: "barParts"
            label: "Right"
            doc: "the parts in the bar's right zone, in order; the same parts and rules as `bar.left`."
        },
        Key {
            key: "bar.synth"
            value: true
            label: "Synth"
            doc: "the synth: columns of dots rising from the bar's bottom edge across its free space, following the spectrum of what plays (cava), the left channel left of the centre and the right one right of it. Drawn only while audio plays, and only with `island.motion` `\"full\"`. `false` hides it and cava doesn't run."
        },
        Key {
            key: "bar.caption"
            value: true
            label: "Caption"
            doc: "the caption slot: hovering a dock icon, a workspace dot, the clock, the keyboard layout, the battery, the mic glyph, a tray item, `+n` or a media title cut short names it in the bar's centre in place of the clock (with full `island.motion` the two cross-fade); `false` keeps the clock."
        },
        Key {
            key: "bar.battery"
            value: "auto"
            oneOf: ["auto", "always", "off"]
            label: "Battery"
            doc: "`\"auto\"`: the battery only on a laptop; `\"always\"`: also another power source UPower reports (a UPS on a desktop), hidden only when there is none; `\"off\"`: never. The power panel's battery line shows the same battery, also with `\"off\"`."
        },
        Key {
            key: "bar.layout"
            value: "auto"
            oneOf: ["auto", "off"]
            label: "Keyboard layout"
            doc: "the keyboard layout's short name (`EN`, from xkeyboard-config's indicator for the layout niri names; Hyprland's layout code, `US`): `\"auto\"`: only with more than one layout; `\"off\"`: never."
        },
        Key {
            key: "workspaces.empty"
            value: true
            label: "Empty workspaces"
            doc: "dots (on the bar, the rest notch and the side strips) also for workspaces without a window; `false`: only the ones with windows, and the active one."
        },
        Key {
            key: "clock.time"
            value: "HH:mm"
            pattern: /./
            hint: "a Qt time format (e.g. HH:mm)"
            label: "Time format"
            doc: "a Qt date format for the time (as `Qt.formatDateTime` takes it, not empty), for the bar and the lock screen, e.g. `\"h:mm AP\"`; text in single quotes stays as it is. A format with seconds (`s`) makes the clock tick every second."
        },
        Key {
            key: "clock.date"
            value: "ddd d MMM"
            pattern: /./
            hint: "a Qt date format (e.g. ddd d MMM)"
            label: "Date format"
            doc: "a Qt date format for the date (as `Qt.formatDateTime` takes it, not empty), for the bar (the lock screen has its own, long), e.g. `\"dddd d MMMM\"`; text in single quotes stays as it is. A format with seconds (`s`) makes the clock tick every second."
        },
        Key {
            key: "clock.bar"
            value: "{time} · {date}"
            label: "Bar clock"
            doc: "the bar's clock text; `{time}` and `{date}` stand for the two formats above."
        },
        Key {
            key: "dock.sections"
            value: []
            element: "object"
            among: "views"
            field: "items"
            each: s => {
                for (const k of Object.keys(s)) {
                    if (!["name", "items"].includes(k))
                        return `unknown key ${k}`;
                }
                if (typeof s.name !== "string")
                    return "needs name, a string";
                if (!Array.isArray(s.items) || s.items.some(id => typeof id !== "string"))
                    return "needs items, a list of view names";
                return "";
            }
            whole: v => {
                const seen = [];
                for (const s of v) {
                    for (const id of s.items) {
                        if (seen.includes(id))
                            return `lists ${id} twice`;
                        seen.push(id);
                    }
                }
                return "";
            }
            label: "Sections"
            doc: "the dock's icons in sections, in order, with a divider between two sections: a list of `{ \"name\": \"...\", \"items\": [...] }`. A name is a label only (never shown); items are view names (`island list` lists them, the core's views and the modules' panels), each in one section at most. A state that is off has no icon whatever this says, and a section left without icons drops with its divider. Empty (the default): the registry's groups, each view in its group at its `order`: find (`launcher`, `clipboard`), connect (`network`, `vpn`, `server`), listen (`sound`, `media`), look (`look`: the wallpaper's and the display's sections; `theme`), system (`notifications`, `settings`, `power`). An unknown name is left out; an unknown key or a name listed twice drops the list to the layers below.\n```json\n\"dock\": { \"sections\": [\n  { \"name\": \"find\", \"items\": [\"launcher\", \"clipboard\"] },\n  { \"name\": \"listen\", \"items\": [\"sound\", \"media\"] },\n  { \"name\": \"system\", \"items\": [\"power\"] }\n] }\n```"
        },
        Key {
            key: "dock.badges"
            value: true
            label: "Badges"
            doc: "the count of unseen notifications on the dock's bell (99+ at most); `false` hides it."
        },
        Key {
            key: "battery.low"
            value: 15
            step: 1
            min: 0
            max: 100
            integer: true
            unit: "%"
            label: "Low battery"
            doc: "below this charge in percent (a whole number, 0 to 100) on battery, the bar's battery and the power panel's status line turn red, and for a laptop battery a critical notification from \"Battery\" says so once per discharge (again after the charger was plugged in; with the notifications module only). Muting the app `Battery` keeps it from peeking."
        },
        Key {
            key: "lock.background"
            value: "color"
            oneOf: ["color", "wallpaper"]
            label: "Background"
            doc: "`\"color\"` (the theme's ground colour) or `\"wallpaper\"` (the wallpaper of each monitor, dimmed, while the wallpaper module is on, else the ground colour; it loads after the first frame)."
        },
        Key {
            key: "lock.clock"
            value: true
            label: "Clock"
            doc: "the clock and date, at rest and above the field; `false` goes straight to the prompt."
        },
        Key {
            key: "lock.scale"
            value: 1
            step: 0.05
            min: 0.5
            max: 2
            label: "Size"
            doc: "multiplies every size of the lock screen, 0.5 to 2: its unit is the screen's height / 84 times this (about 12.9 px at 1080). `island.scale` and `fonts.size` don't reach the lock."
            shownAs: ({
                    unit: "%",
                    factor: 100,
                    step: 5
                })
            advanced: true
        },
        Key {
            key: "lock.beforeSleep"
            value: true
            label: "Lock before sleep"
            doc: "lock before the system sleeps."
        },
        Key {
            key: "lock.logindUnlock"
            value: true
            label: "Unlock from logind"
            doc: "logind's Unlock (`loginctl unlock-session(s)`) unlocks, and ends the tries to take a lost lock again."
            advanced: true
        },
        Key {
            key: "lock.checkTimeout"
            value: 15
            min: 0
            max: 3600
            integer: true
            unit: "s"
            label: "Give up a check after"
            doc: "seconds the lock screen waits for PAM after it sent the password (or after PAM's last message) before it gives the check up: \"Couldn't check the password, try again\", and the next Enter starts a new check. It never unlocks. 0: waits as long as PAM takes (a fingerprint reader or a security key that waits for a touch)."
            advanced: true
        },
        Key {
            key: "lock.pam.directory"
            value: ""
            pattern: /^(\/.*)?$/
            hint: "an absolute path or \"\""
            label: "PAM folder"
            doc: "where the PAM service file is, an absolute path; `\"\"` is `/etc/pam.d`."
            advanced: true
        },
        Key {
            key: "lock.pam.service"
            value: "myelin"
            pattern: /^[^\/]+$/
            hint: "a file name"
            label: "PAM service"
            doc: "the PAM service's file name. A missing file falls back to `/etc/pam.d/<service>`, then to the package's own `pam/myelin`."
            advanced: true
        },
        // Seconds; IdleMonitor turns them into ms in an int (below 2^31), as for every idle stage
        Key {
            key: "idle.lock"
            value: 900
            min: 0
            max: 86400
            integer: true
            unit: "s"
            label: "Lock after"
            doc: "seconds without input until the screen locks (a whole number; 0: off)."
            shownAs: ({
                    unit: "min",
                    factor: 1 / 60,
                    step: 1
                })
        },
        Key {
            key: "idle.monitorsOff"
            value: 1200
            min: 0
            max: 86400
            integer: true
            unit: "s"
            label: "Monitors off after"
            doc: "seconds without input until the monitors go off (a whole number; 0: off)."
            shownAs: ({
                    unit: "min",
                    factor: 1 / 60,
                    step: 1
                })
        },
        Key {
            key: "idle.dim"
            value: 0
            min: 0
            max: 86400
            integer: true
            unit: "s"
            label: "Dim before the lock"
            doc: "seconds before `idle.lock` that the screens dim (0: off; needs `idle.lock`)."
            shownAs: ({
                    unit: "min",
                    factor: 1 / 60,
                    step: 1
                })
            needs: ({
                    key: "idle.lock",
                    not: 0
                })
        },
        Key {
            key: "idle.dimOpacity"
            value: 0.6
            step: 0.05
            min: 0
            max: 1
            label: "Dim darkness"
            doc: "how dark the dim gets (0 to 1)."
            shownAs: ({
                    unit: "%",
                    factor: 100,
                    step: 5
                })
        },
        Key {
            key: "idle.suspend"
            value: 0
            min: 0
            max: 86400
            integer: true
            unit: "s"
            label: "Suspend after"
            doc: "seconds without input until the system suspends (a whole number; 0: off)."
            shownAs: ({
                    unit: "min",
                    factor: 1 / 60,
                    step: 1
                })
        },
        Key {
            key: "idle.inhibitWhenPlaying"
            value: false
            label: "Media holds it off"
            doc: "a playing media player holds the idle stages off, while the media module is on (`media.enable`)."
        },
        Key {
            key: "settings.enable"
            value: true
            fileOnly: true
            label: "Settings"
            doc: "the Settings panel and its dock icon. The page's changes (overrides.json) still apply while it is off."
        },
        Key {
            key: "settings.overrides"
            value: true
            fileOnly: true
            label: "Page changes"
            doc: "the settings page's changes, kept in `$XDG_STATE_HOME/myelin/overrides.json` (else `~/.local/state/myelin/`), apply over the settings files. `false` ignores overrides.json (what the files declare is what runs) and makes the page read-only."
        }
    ]
}
