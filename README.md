# myelin

[![check](https://github.com/gnalab/myelin/actions/workflows/check.yml/badge.svg)](https://github.com/gnalab/myelin/actions/workflows/check.yml)

<!-- hero: replace with a desktop screenshot -->
<p align="center">
  <img src="docs/images/desktop.png" alt="myelin on a desktop: the island open with the sound panel" width="720">
</p>

<p align="center">A desktop shell for niri and Hyprland that lives in one notch at the top of the screen.</p>

myelin folds the bar, the panels and the pop-ups into a single island in the style of Apple's
Dynamic Island. It looks like GNOME from the first start, works from the keyboard and brings its
own lock screen and idle handling. Built with [Quickshell](https://quickshell.org).

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/images/launcher.png" alt="Launcher" width="380"><br>Launcher</td>
    <td align="center"><img src="docs/images/media.png" alt="Media" width="380"><br>Media</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/clipboard.png" alt="Clipboard history" width="380"><br>Clipboard history</td>
    <td align="center"><img src="docs/images/notifications.png" alt="Notifications" width="380"><br>Notifications</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/bar.png" alt="The bar" width="380"><br>Bar</td>
    <td align="center"><img src="docs/images/lock.png" alt="Lock screen" width="380"><br>Lock screen</td>
  </tr>
</table>

## Features

- Bar with workspaces, clock and tray; a small notch on side monitors
- Peeks for volume, brightness, notifications and Bluetooth pairing
- Launcher: typo-tolerant app search, calculator (`=`), commands
  (a command typed with a leading space leaves no trace)
- Clipboard history with images, pins and paste into the focused window
- Notification server, grouped history, Do not disturb
- Sound: volume, outputs, per-app volume and output
- Media controls with cover art and player switching
- Wi-Fi (also WPA-Enterprise and hidden networks) and Bluetooth pairing
- Brightness for the laptop panel, keyboard light and DDC/CI monitors
- Wallpaper picker, per-monitor images, timed rotation
- Battery, power profiles, lock, sleep, restart, shut down, log out
- Lock screen and idle: dim, lock, monitors off, suspend
- libadwaita colours with GNOME's accent, or Material You's from the wallpaper or a colour; GNOME's
  light or dark style followed live; a Theme panel to pick them, the island as the preview; the
  colours exported to GTK, Qt, niri, Hyprland and terminals
- VPN and Server panels, off by default

Every module can be turned off with `<module>.enable: false`.

## Install

Needs niri or Hyprland (with [uwsm](https://github.com/Vladimir-csp/uwsm) or another systemd
session) and Quickshell 0.3.2 or later. Packages exist for NixOS and Arch; elsewhere, build from
source.

**NixOS.** Add the flake as an input (`inputs.myelin.inputs.nixpkgs.follows = "nixpkgs"`). The
module installs myelin, runs it as a systemd user service, turns on `hardware.i2c.enable` and
creates the lock screen's PAM service.

```nix
imports = [ inputs.myelin.nixosModules.default ];
programs.myelin = {
  enable = true;
  settings.idle.lock = 600;
};
```

The home-manager module (`homeModules.default`) only writes `~/.config/myelin/settings.json`,
with the same `programs.myelin.settings`. The build fails on an unknown key or a bad value.
Without NixOS, install `packages.default` and start `myelin` from the compositor.

**Arch.** From the AUR: `myelin` (latest release) or `myelin-git` (latest commit).

```sh
paru -S myelin
```

**From source.** Set the prefix when configuring; it is written into the launcher and the unit.

```sh
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr -DMYELIN_FONTS_DIR=/path/to/adwaita-fonts
cmake --build build && sudo cmake --install build
```

`MYELIN_FONTS_DIR` is the unpacked [adwaita-fonts](https://gitlab.gnome.org/GNOME/adwaita-fonts)
release; without it the system's Adwaita fonts are used. `cmake -LH build` lists the other options.

<details>
<summary>Dependencies</summary>

The Nix package brings everything but the system's own tools. The AUR packages depend
on what is required and recommend the rest. At start the log names each missing tool and what
goes without it.

Required:

- Quickshell 0.3.2 or later, with Qt's `QtQuick.Layouts`, `QtQuick.Shapes`, `QtQuick.Effects`,
  `QtQuick.Controls`, `QtQuick.Templates` and `Qt.labs.folderlistmodel`
- Adwaita Sans and Mono (`adwaita-fonts`)
- coreutils, grep, findutils, getent (glibc), systemd
- brightnessctl. Built with systemd (as nixpkgs' is), it sets the display and the keyboard light
  through logind, no group needed.

Optional, one feature each:

- cava: the bar's audio visualiser
- qalc: the launcher's calculator
- cliphist, wl-clipboard, wtype: clipboard history and pasting
- ddcutil: external monitors' brightness (needs access to `/dev/i2c-*`)
- dconf: following GNOME's colours
- matugen: Material You colours (`theme.source` `"wallpaper"` or `"custom"`) and the theme export
- procps' `pkill`: reloading running kitty and Ghostty after a theme export
- NetworkManager's `nmcli`: Wi-Fi details, enterprise and hidden networks, VPN profiles
- tailscale: Tailscale in the VPN panel
- zenity: picking an 802.1X CA certificate
- xdg-utils: opening links; xdg-terminal-exec: terminal apps from the launcher
- PipeWire's `pw-metadata`: moving an app to another output
- libnotify (`notify-send`)
- qt6-imageformats, kimageformats: webp, tiff, avif, jxl and heif wallpapers

Build: a C++20 compiler, CMake, Ninja, Python 3, pkg-config, xkeyboard-config, Qt 6 base and
declarative development files.

</details>

Packaging notes are in the header of `packaging/aur/myelin/PKGBUILD`.

## Usage

```sh
systemctl --user enable --now myelin
```

Or start it from the compositor: `spawn-at-startup "myelin"` (niri), `exec-once = myelin`
(Hyprland). Remove what it replaces: notification daemons (mako, dunst, swaync) and their D-Bus
activation files, swaylock, swayidle and `before-sleep` lock hooks, and wallpaper tools (swaybg,
swww, hyprpaper). Turn off `notifications` or `wallpaper` to keep yours.

Key bindings stay in the compositor and call the shell over IPC:

| Command | Does |
|---|---|
| `myelin ipc call island toggle` | Pin the bar open, or close what is open |
| `myelin ipc call island open <panel>` | Open `launcher`, `clipboard`, `sound`, `theme`, `settings`, ... (`island list` lists them) |
| `myelin ipc call island toggleHidden` | Hide the notch to see the whole screen (`hide`, `show`); pop-ups still show |
| `myelin ipc call sound up` | Also `down`, `toggle` (mute), `set <percent>` |
| `myelin ipc call display up` | Also `down`, `set <percent>`, `keyboardUp`, `keyboardDown` |
| `myelin ipc call media toggle` | Also `next`, `previous` |
| `myelin ipc call notifications toggle` | Do not disturb on or off; also `on <minutes>`, `off`, `get` |
| `myelin ipc call lock lock` | Lock the screen |
| `myelin ipc call idle toggle` | Keep awake on or off |
| `myelin ipc call wallpaper next` | Also `previous`, `random`, `set <path>` |
| `myelin ipc show` | Every target and function |

A module's target exists only while the module is on. niri:

```kdl
Mod+D { spawn "myelin" "ipc" "call" "island" "open" "launcher"; }
XF86AudioRaiseVolume allow-when-locked=true { spawn "myelin" "ipc" "call" "sound" "up"; }
```

Hyprland:

```ini
bind = SUPER, D, exec, myelin ipc call island open launcher
bindel = , XF86AudioRaiseVolume, exec, myelin ipc call sound up
```

## Configuration

Settings are optional JSON files, reloaded on change. Later layers win, key by key:

1. built-in defaults
2. `/etc/xdg/myelin/settings.json` (or in `$XDG_CONFIG_DIRS`), written by the NixOS module
3. `~/.config/myelin/settings.json`, by hand or from home-manager
4. `~/.local/state/myelin/overrides.json`, the settings page's changes

```json
{
  "island": { "output": "DP-1", "motion": "reduced" },
  "theme": { "mode": "dark" },
  "clock": { "time": "h:mm AP" },
  "bar": { "right": ["tray", "battery"] },
  "idle": { "lock": 600, "monitorsOff": 900 },
  "wallpaper": { "folder": "~/Pictures/Wallpapers", "rotate": "timed" }
}
```

An unknown key or a bad value is logged and the layer below is used. The settings page (the gear
in the dock) shows every key, searchable, and applies changes at once. Each key's description is
next to its default in `shell/registry/CoreSettings.qml` and `shell/modules/<name>/Module.qml`.
`myelin ipc call settings get <key>` shows a value and the layer it comes from; `set`, `reset`
and `reload` work the same way, and `list` shows the settings page's changes.

### Export

The Theme panel's Export section writes the island's colours for other apps into
`~/.local/state/myelin/theme/` (`theme.export.<app>`, all off by default; matugen renders them). myelin
never edits an app's own config: add the line once (the panel shows it with the real path and copies it).

| App | File and line | Takes a change |
|---|---|---|
| GTK 4, libadwaita | `~/.config/gtk-4.0/gtk.css`: `@import url("file:///…/theme/gtk4.css");` | at app start |
| GTK 3 | `~/.config/gtk-3.0/gtk.css`: `@import url("file:///…/theme/gtk3.css");` (themes that read the colours, like adw-gtk3) | at app start |
| Qt (qt6ct) | `qt6ct.conf`, `[Appearance]`: `custom_palette=true`, `color_scheme_path=/…/theme/qt6ct-colors.conf` | at app start |
| niri | end of `config.kdl`: `include optional=true "/…/theme/niri.kdl"` | at once |
| Hyprland | end of `hyprland.lua`: `pcall(require, "/…/theme/hyprland.lua")` | at once (the first file: after a Hyprland reload) |
| kitty | `kitty.conf`: `include /…/theme/kitty.conf` | at once (SIGUSR1) |
| foot | `foot.ini`, before the first section: `include=/…/theme/foot.ini` | new windows |
| Alacritty | `alacritty.toml`, `[general]`: `import = ["/…/theme/alacritty.toml"]` | at once |
| Ghostty | its config: `config-file = ?/…/theme/ghostty.conf` | at once (SIGUSR2) |

niri's file sets only colours: the focus ring and borders stay on or off as `config.kdl` has them.

## Troubleshooting

- Logs: `journalctl --user -u myelin`. Missing tools and bad settings are named there.
- Notifications don't arrive: another daemon may hold the name. This should answer
  `('quickshell', 'quickshell', …)`:

  ```sh
  gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.GetServerInformation
  ```

- The lock screen uses the PAM service `myelin` (`/etc/pam.d/myelin`, else the package's own).
  Test it first: `nix run nixpkgs#pamtester -- myelin $USER authenticate`.

## Develop

Running from source, the checks and where things go: [CONTRIBUTING.md](CONTRIBUTING.md); how it fits
together: [docs/architecture.md](docs/architecture.md); security problems: [SECURITY.md](SECURITY.md).

## Credits

[Quickshell](https://quickshell.org); [Lucide](https://lucide.dev) icons;
[Adwaita fonts](https://gitlab.gnome.org/GNOME/adwaita-fonts); libadwaita's and GNOME's colours;
[matugen](https://github.com/InioX/matugen) for Material You's;
Apple's Dynamic Island as the inspiration.

## License

GPL-3.0-only, see `LICENSE`. The icons are Lucide's (ISC; those Lucide took from Feather: MIT),
see `shell/icons/LUCIDE-LICENSE`.
