# How myelin fits together

myelin is one Quickshell config (`shell/`). It starts in `shell.qml`, reads its settings, draws one island
on the main monitor and a small strip on the others, and runs the lock screen and the idle dim. Everything
a user can switch off is a module. Each section below names the files that hold the details; their header
comments say more.

## The layers

```
lib → registry ⇄ modulelist → settings → services → theme → ui → island, panels, lock → modules → shell.qml
```

Imports go left to right; `ALLOWED` in `tools/layers.py` is the exact list, and the `layers` check holds
the tree to it. Three pairs import each other on purpose:

- `registry/`, `settings/` and `modulelist/`: the settings engine needs every module's manifest to know
  its keys, so it reads `modulelist/Modules.qml`, which imports every module; the other lists read
  `Settings`. That is why `registry/` imports nothing else, and why the other files of `modulelist/` are
  not singletons.
- `island/` and `modulelist/`: the island places the lists, and `Panels.qml` builds on the island's bases.
- `island/` and `panels/`: the island shows the core panels, which build on its bases.

Only `modulelist/` imports a module, and only `island/` and `shell.qml` import `island/surfaces/`.

## Settings

`settings/Settings.qml` layers four sources, later ones winning: each key's default, the system files
(`myelin/settings.json` in each `$XDG_CONFIG_DIRS` folder, else `/etc/xdg`), the user's file, and
`overrides.json` in the state folder (what the Settings panel writes; off while `settings.overrides` is
false). Objects merge key by key; a bad value or unknown key is logged with its file, and the layers below
decide. The schema comes from the keys: the core's in `registry/CoreSettings.qml`, each module's in its
`Module.qml`. `settings/Schema.js` builds and checks it; the Nix modules fail the build on an unknown key.

## Modules

A module is one folder under `shell/modules/`. Its `Module.qml` is a `ModuleSpec`: its keys, and the panels
(`PanelSpec`), sections of a shared panel (`SectionSpec`), bar parts (`BarPartSpec`) and peeks (`PeekSpec`)
it adds. A panel, section or bar part names its file in `view:`; a peek names its content. `Main.qml`, when
there is one, runs while `<name>.enable` is true.

`modulelist/` is generated from the manifests by `tools/modulelist.py`: the imports, and a loader, a
repeater or a component per spec, each made only while its module is on. No module imports another.

What a module gives the core goes through `services/bus/`: a provider (`WallpaperSource`, `MediaSource`,
`MicSource`, `NotifySink`) registers itself on `Bus` when it is created and turns null when it goes. With
no provider the answers are empty, so the core never needs to know whether a module is on.

## The island

`island/Island.qml` is the layer surface: full output width, as tall as the largest state; only the island
inside moves and takes input. `IslandState` decides what shows: rest (a thin notch), the bar (on hover),
a peek (an event), or a panel. A pinned state takes the keyboard and closes on Escape, a click outside, or a
while after the pointer left. `IslandBody` animates between them; every duration comes from
`IslandState.motion`.

The bases a panel or part extends live in `island/`: `IslandView`, `PanelView`, `ListPanel`,
`SettingsPanel`, `SharedPanelView`, `PanelSection`, `PeekContent`, `PeekSource`, `CaptionSource`,
`BarPart`. What the island draws itself (rest, bar, peek, dock, side strip, the bar's core parts) is in
`island/surfaces/`. The core's own panels, Settings and Theme, are in `panels/`.

`Peeks.qml` holds the peek rules: one peek at a time; a level peek (a key) shows at once and never waits; a
status peek (a switch) replaces a lower one and is dropped under a higher one; a source's peeks wait their
turn by rank.

## Pieces

Every visible thing is built from `ui/`: `widgets/` draw (Label, Icon, Pill…), `controls/` take input
(Button, Switch, Slider…), `patterns/` arrange (ItemRow, Section, ListBox, PanelHeader…). A piece shows what
it is given and never reads a service. Sizes, gaps and colours come from `theme/Theme.qml` only; the rules
are in [design.md](design.md).

## Theme

`theme/Theme.qml` holds every colour, size and duration. Colours follow `theme.source` (GNOME's, through
`GnomeTheme`, or Material You's, through `Matugen`) and `theme.mode`. `px()` applies `island.scale`; 1 px
lines stay 1 px. `ThemeExport` writes the colours for other apps from the templates in `theme/export/`.

## Lock and idle

`services/Lock.qml` decides when to lock and unlock: on `lock()` (IPC, the power panel, idle), on logind's
request and before sleep. `lock/LockScreen.qml` holds the session lock (ext-session-lock), one surface per
monitor, authenticating through the PAM service `myelin` (`pam/myelin`). `lock/IdleDim.qml` dims every
monitor before the lock and leaves the island out while its countdown peeks. `plugin/` holds the native
parts: the logind session (its lock and unlock requests, the coming sleep) and the Bluetooth pairing agent.

## Gallery and tests

`tools/gallery/` renders every state of the island, the side strip and the lock screen to PNGs, with
stand-in services (`tools/gallery/services/`, `tools/gallery/theme/`, `modules/<name>/gallery/`) in place of
the system's. `tests/` holds the suites, by layer (`controls`, `patterns`, `widgets`, `services`,
`settings`, `theme`, `lock`…) and by panel group (`view-find`, `view-connect`, `view-listen`, `view-look`,
`view-system`…); each suite's mutations must make it fail.
