# Contributing

myelin is one Quickshell config with a strict layout and a lot of checks; this page is the short way in.
How it fits together is in [docs/architecture.md](docs/architecture.md), how it must look in
[docs/design.md](docs/design.md).

## Run it from source

```sh
nix develop                  # or direnv: the repo's .envrc loads the same shell
quickshell -p shell          # runs the checkout, reloads on save
```

The dev shell brings Quickshell, the native plugin, every tool the shell calls, and `qmllint`, `qmlls` and
`qmlformat`. Without Nix, build and install as the README says; the checks, tests and gallery need Nix.

**Editor.** For `qmlls` to know the `qs.*` folders, run `touch shell/.qmlls.ini` once, then
`quickshell -p shell`: Quickshell fills the file with the import paths and the config's module tree. The
file is git-ignored and never installed. Before that, `qmlls -E` finds Quickshell's and the plugin's modules
through the dev shell's `QML_IMPORT_PATH`.

## Check your change

| Command | What it does |
|---|---|
| `nix flake check` | every check below at once; CI runs it on each push and pull request |
| `nix build .#checks.x86_64-linux.<name> -L` | one of them |
| `nix fmt` | formats QML, Nix, Python and C++ the way `format` expects |
| `sh tests/run.sh [suite...]` | the test suites (`tests/<suite>/test.sh`; options at the top of `tests/run.sh`) |
| `sh tests/run.sh --changed` | the mutations of the files you changed: each must make its suite fail |
| `nix run .#gallery -- --only <names>` | renders those states to PNGs (`--list` names them, `--offscreen` without Wayland) |
| `nix run .#locktest` | the lock screen alone in a nested niri |
| `nix run .#update-icons -- <name>...` | adds Lucide icons to `shell/icons/` |

A flake sees only files git knows: `git add` a new file before `nix flake check`.

The checks of `nix flake check` (`nix/checks.nix`):

| Check | Fails when |
|---|---|
| `qmllint`, `qmllint-locktest`, `qmllint-gallery` | qmllint warns, or a project rule breaks: a view with its own layout, `valueAt()` in a view, a gap scale step outside Theme, a file without `pragma ComponentBehavior: Bound`, two files of one name, two IPC handlers of one target |
| `layers` | a folder imports one it may not (`tools/layers.py`) |
| `format`, `shellcheck`, `ruff` | a file is not formatted, or a shell or Python file has a finding |
| `modulelist-current` | `shell/modulelist/` is not what `tools/modulelist.py` writes |
| `icons-current` | an icon in `shell/icons/` is not the pinned Lucide's, or nothing names it |
| `gallery-scenarios` | the gallery's scenarios and `coverage.json` disagree |
| `modules-none`, `modules-probe` | the core alone, or with one probe module, does not boot clean |
| `settings-*` | the Nix modules' settings check lets a bad file through or stops a good one |
| `tools-listed`, `install-clean` | a tool the shell calls is not in the package, or a test-only file is installed |
| `aur-srcinfo-current`, `aur-shellcheck`, `release-versions` | a `.SRCINFO` is stale, a PKGBUILD has a shellcheck finding, or `pkgver` is not `VERSION` |
| `tests-settings`, `tests-lock`, `tests-pieces`, `tests-views` | a test suite fails in the build sandbox |
| `*-bad` | a check above stops failing on the mistake it exists for |

`core`, `lifecycle`, `services` and `theme` run only through `tests/run.sh`, so run them when you touch
what they cover.

**Gallery.** `nix run .#gallery` renders every state of the island, the side strip and the lock screen in a
nested niri, over stand-in services. A visual change shows the states it touches, before and after, in the
pull request.

## Where things go

```
shell/
├── shell.qml      start: settings, island, lock
├── lib/           helpers with no state of the shell
├── registry/      the manifest types (ModuleSpec, PanelSpec, …), the core's keys, the built registries
├── settings/      the settings engine: layers, overrides, the schema
├── services/      the system: compositor, battery, idle, tools; bus/ is where modules hand things over
├── theme/         Theme, the colours, the theme sources and the export
├── ui/            every piece: widgets/ draw, controls/ take input, patterns/ arrange
├── island/        the island: window, state, focus, shape, peeks, and the bases panels extend
│   └── surfaces/  what the island draws itself: rest, bar, peek, dock, side strip
├── panels/        the core's own panels: Settings and Theme
├── modules/       one folder per feature
├── modulelist/    generated from modules/*/Module.qml; do not edit
└── lock/  pam/  icons/
plugin/            the native QML modules: the logind session, the Bluetooth pairing agent
tools/             development programs: layers.py, modulelist.py, the gallery, the lock test, the settings check
nix/               how Nix builds, checks and installs
tests/             the suites, their fakes and fixtures
docs/              architecture, design rules, the README's pictures
packaging/         the AUR packages, the launcher and the systemd unit
```

Imports only go down the layers of [docs/architecture.md](docs/architecture.md); `layers` names any that
does not. A piece in `ui/` shows what it is given and never reads a service. A view only places pieces:
sizes, gaps and lines come from the pieces and `theme/Theme.qml` ([docs/design.md](docs/design.md)).

## Add a module

1. `shell/modules/<name>/Module.qml`: a `ModuleSpec` whose `name` is the folder's, its keys
   (`<name>.enable` first), and its panels, sections, bar parts and peeks. Each `PanelSpec`, `SectionSpec`
   and `BarPartSpec` names its file in `view:`.
2. The files beside it: the views it names, and `Main.qml` if it runs something while it is on.
3. `python3 tools/modulelist.py` writes `shell/modulelist/`; `modulelist-current` fails until it has run.
4. The gallery: its states in `tools/gallery/scenarios.json` and `coverage.json`, and a stand-in in
   `modules/<name>/gallery/` for each file that talks to the system.
5. Tests, then `nix flake check`.

A module talks to the core only through its manifest and `services/bus/`; it never imports another module.

## Commits

[Conventional commits](https://www.conventionalcommits.org), the scope a module or a part of the core:

```
feat(network): join a hidden network
fix(island): keep the panel's height while a list loads
refactor(ui): one header for every panel
test(gallery): power with no battery
docs(contributing): the gallery's flags
```

Types: `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `ci`, `chore`. [CHANGELOG.md](CHANGELOG.md) is
written from them by git-cliff (`cliff.toml`).

## Releases

`VERSION` holds the version (SemVer; before 1.0 a renamed or removed settings key or IPC call bumps the
minor). A release sets it, `pkgver` in both `packaging/aur/*/PKGBUILD` and their `.SRCINFO`, writes
`CHANGELOG.md` (`nix run nixpkgs#git-cliff -- --tag vX.Y.Z -o CHANGELOG.md`), then pushes the tag `vX.Y.Z`:
the release workflow checks the tag against `VERSION`, runs the checks and publishes the release with its
notes.

## Reporting

Bugs and ideas through the issue forms. Anything about the lock screen, the idle lock, PAM or Bluetooth
pairing: [SECURITY.md](SECURITY.md).
