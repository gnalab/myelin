# myelin

A desktop shell for niri and Hyprland that lives in one notch at the top of the screen.

At rest myelin is a small notch. Hover it or press a key and it opens into a bar with your
workspaces, the clock and the tray, and a dock of panels under it: apps, clipboard,
notifications, sound, network, power. Volume keys, notifications and status changes show for a
moment as a peek, then the notch folds back. It looks like GNOME from the first start, works from
the keyboard, locks the screen and handles idle itself, and installs as one package that brings
or recommends the tools it runs. Built with [Quickshell](https://quickshell.org), in the style
of Apple's Dynamic Island.

<!-- screenshot -->

## Highlights

- **One place for everything.** The bar and every panel open from the notch and fold back into
  it; side monitors get a small notch with their own workspaces.
- **Peeks instead of pop-ups.** Volume, brightness, notifications and Bluetooth pairing show for
  a moment, then get out of the way.
- **GNOME look out of the box.** libadwaita's colours, GNOME's accent colour and light or dark
  style followed live, Adwaita fonts bundled.
- **Keyboard-first.** Bind a key to any panel; Tab moves between panels, Escape closes, and the
  launcher finds apps through typos and learns which ones you use.
- **Lock screen and idle built in.** Dim, lock, monitors off and suspend, in place of swaylock
  and swayidle.
- **Every setting in the shell.** A searchable settings page that applies changes at once, over
  plain JSON files you can also write from Nix.
- **One package.** It brings what the shell needs and recommends the rest (the Nix package brings
  everything); the log names any missing tool and what goes without it.

## Features

- **Launcher**: apps, a calculator (`=`) and a command mode (a command typed with a leading
  space leaves no trace).
- **Clipboard history**: text and images, pinned entries, paste into the focused window.
- **Notifications**: the notification server, a grouped history and Do not disturb.
- **Sound**: volume, output switching, per-app volume, and moving an app to another output.
- **Media**: the current player with cover art, seeking and player switching.
- **Network**: Wi-Fi (also WPA-Enterprise and hidden networks) and Bluetooth, with pairing.
- **Brightness**: the laptop panel, the keyboard light and external monitors over DDC/CI.
- **Wallpaper**: a picker, per-monitor images and timed rotation.
- **Power**: battery, power profiles, and lock, sleep, restart, shut down and log out.
- **Tray**: system tray icons, folded into a list when the bar runs out of room.
- **VPN** and **Server** panels (off by default): NetworkManager VPNs, Tailscale and your own
  commands; the state of your servers and their services.

Every module can be turned off with `<module>.enable: false`.

## Requirements

- niri or Hyprland. Hyprland needs [uwsm](https://github.com/Vladimir-csp/uwsm) or another
  systemd session setup for the user service.
- Quickshell 0.3.2 or later, built against the distro's Qt. Arch and Debian forky and sid have
  it; Debian 13, Ubuntu, Linux Mint, Fedora and openSUSE don't yet.

## Install

### Nix

Add the flake as an input (`inputs.myelin.inputs.nixpkgs.follows = "nixpkgs"`). The NixOS module
installs myelin with what it needs and runs it as a systemd user service in the graphical
session. It also turns on `hardware.i2c.enable` (for external monitors' brightness) and creates
the PAM service the lock screen uses.

```nix
imports = [ inputs.myelin.nixosModules.default ];
programs.myelin = {
  enable = true;
  settings = {
    idle.lock = 600;
    theme.mode = "dark";
  };
};
```

The home-manager module (`homeModules.default`) writes your own `~/.config/myelin/settings.json`.
It only writes the file; the NixOS module runs the shell.

```nix
# home-manager.sharedModules = [ inputs.myelin.homeModules.default ];
programs.myelin = {
  enable = true;
  settings = {
    island.output = "DP-1";
    clock.time = "h:mm AP";
    bar.right = [ "tray" "battery" ];
  };
};
```

`settings` takes the keys of `settings.json` as an attribute set. The build checks them and
fails on an unknown key or a bad value. Without the NixOS module, install `packages.default`
and start `myelin` from the compositor.

### Arch

From the AUR: `myelin` (the latest release) or `myelin-git` (the latest commit).

```sh
paru -S myelin
```

### Debian and Ubuntu

A package is built on the Open Build Service from `packaging/obs/`; its repositories are not
published yet. It installs only where the distro has Quickshell 0.3.2 or later.

### From source

The paths are written into the launcher and the unit when configuring, so set the prefix there:

```sh
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr -DMYELIN_FONTS_DIR=/path/to/adwaita-fonts
cmake --build build
sudo cmake --install build
```

`MYELIN_FONTS_DIR` is the unpacked [adwaita-fonts](https://gitlab.gnome.org/GNOME/adwaita-fonts)
release, bundled for the shell only; without it the shell uses the system's Adwaita fonts.
`cmake -LH build` lists the other options.

## Run

Start it as a systemd user service (it starts with `graphical-session.target`):

```sh
systemctl --user enable --now myelin
```

Or from the compositor: `spawn-at-startup "myelin"` in niri, `exec-once = myelin` in Hyprland.

myelin replaces some programs; remove them so they don't compete:

- Notification daemons (mako, dunst, swaync), including their D-Bus activation files. To keep
  yours, set `notifications.enable: false`.
- swaylock and swayidle, and any `before-sleep` lock hook.
- Wallpaper tools (swaybg, swww, hyprpaper), unless you set `wallpaper.enable: false`.

### Key bindings

Key bindings stay in the compositor's config and call the shell over IPC. niri:

```kdl
binds {
    Mod+B { spawn "myelin" "ipc" "call" "island" "toggle"; }
    Mod+D { spawn "myelin" "ipc" "call" "island" "open" "launcher"; }
    Mod+V { spawn "myelin" "ipc" "call" "island" "open" "clipboard"; }
    XF86AudioRaiseVolume allow-when-locked=true { spawn "myelin" "ipc" "call" "volume" "up"; }
    XF86AudioLowerVolume allow-when-locked=true { spawn "myelin" "ipc" "call" "volume" "down"; }
    XF86AudioMute allow-when-locked=true { spawn "myelin" "ipc" "call" "volume" "mute"; }
    XF86MonBrightnessUp allow-when-locked=true { spawn "myelin" "ipc" "call" "brightness" "up"; }
    XF86MonBrightnessDown allow-when-locked=true { spawn "myelin" "ipc" "call" "brightness" "down"; }
    XF86AudioPlay allow-when-locked=true { spawn "myelin" "ipc" "call" "media" "toggle"; }
}
```

Hyprland:

```ini
bind = SUPER, B, exec, myelin ipc call island toggle
bind = SUPER, D, exec, myelin ipc call island open launcher
bind = SUPER, V, exec, myelin ipc call island open clipboard
bindel = , XF86AudioRaiseVolume, exec, myelin ipc call volume up
bindel = , XF86AudioLowerVolume, exec, myelin ipc call volume down
bindl = , XF86AudioMute, exec, myelin ipc call volume mute
bindel = , XF86MonBrightnessUp, exec, myelin ipc call brightness up
bindel = , XF86MonBrightnessDown, exec, myelin ipc call brightness down
bindl = , XF86AudioPlay, exec, myelin ipc call media toggle
```

### IPC

```sh
myelin ipc show                            # every target and function
myelin ipc call island toggle              # pin the bar open, or close what is open
myelin ipc call island open settings       # open a panel: launcher, clipboard, sound, power, ...
myelin ipc call island views               # the panels, and which are off
myelin ipc call lock lock                  # lock the screen
myelin ipc call idle toggle                # keep awake on or off
myelin ipc call notifications dnd          # Do not disturb on or off
myelin ipc call brightness kbdUp           # the keyboard light (also kbdDown)
myelin ipc call wallpaper next             # the next wallpaper (also previous, random, set <path>)
```

A module's target exists only while the module is on.

## Configuration

Settings are JSON files, all optional, reloaded on change. Later layers win, key by key:

1. the built-in defaults;
2. the system file, `/etc/xdg/myelin/settings.json` (or `myelin/settings.json` in
   `$XDG_CONFIG_DIRS`), which the NixOS module writes;
3. your file, `~/.config/myelin/settings.json`, hand-written or from home-manager;
4. the settings page's changes, `~/.local/state/myelin/overrides.json`.

A file sets only the keys it wants. A bad value or an unknown key is warned about in the log, and
the layer below is used.

The settings page (the gear in the dock, or `myelin ipc call island open settings`) shows every
key with its value in effect, grouped and searchable. A change applies at once and goes to
overrides.json; the page never writes your settings.json. Each key's description is next to its
default in `shell/registry/CoreSettings.qml` and in each module's `shell/modules/<name>/Module.qml`.

A few common keys:

```json
{
  "island": { "output": "DP-1", "motion": "reduced" },
  "theme": { "mode": "dark" },
  "clock": { "time": "h:mm AP" },
  "bar": { "right": ["tray", "battery"] },
  "idle": { "lock": 600, "monitorsOff": 900 },
  "wallpaper": { "folder": "~/Pictures/Wallpapers", "rotate": "timed" },
  "sound": { "max": 150 },
  "power": { "confirm": "twice" }
}
```

From the command line:

```sh
myelin ipc call settings get idle.lock     # the value and the layer it comes from
myelin ipc call settings set idle.lock 600 # as the settings page does
myelin ipc call settings reset idle.lock   # back to the files' value
myelin ipc call settings reload            # re-read every file
```

## Dependencies

The Nix package and module bring everything but the system's own tools. The AUR and Debian
packages depend on what is required and recommend the rest. At start the shell logs a warning
for each missing tool it runs itself, saying what goes without it (the VPN panel shows a missing
`tailscale` itself).

Required:

- Quickshell 0.3.2 or later, and Qt's QML modules `QtQuick.Layouts`, `QtQuick.Shapes`,
  `QtQuick.Effects`, `QtQuick.Controls`, `QtQuick.Templates` and `Qt.labs.folderlistmodel`.
- The Adwaita Sans and Mono fonts (the packages bundle them).
- coreutils, grep, findutils, getent (glibc) and systemd.
- brightnessctl, for the built-in display and the keyboard light. Built with systemd (as
  nixpkgs' is), it sets both through logind with no group needed. Debian's is built without
  systemd: install `brightness-udev` and add your user to the `video` group for the built-in
  display; the keyboard light then needs a brightnessctl built with systemd.

Optional, each for one feature:

- cava: the bar's audio visualiser.
- qalc: the launcher's calculator.
- cliphist, wl-clipboard, wtype: the clipboard history and pasting.
- ddcutil: external monitors' brightness (it needs access to `/dev/i2c-*`).
- dconf: following GNOME's colours.
- NetworkManager's `nmcli`: Wi-Fi details, enterprise and hidden networks, VPN profiles.
- tailscale: Tailscale in the VPN panel.
- zenity: a file chooser for an 802.1X CA certificate.
- xdg-utils: opening links. xdg-terminal-exec: terminal apps from the launcher.
- PipeWire's `pw-metadata`: moving an app to another output.
- libnotify (`notify-send`).
- qt6-imageformats and kimageformats: webp, tiff, avif, jxl and heif wallpapers.

To build: a C++20 compiler, CMake, Ninja, Python 3, pkg-config, xkeyboard-config, and Qt 6's
base and declarative development files.

## Troubleshooting

- Logs: `journalctl --user -u myelin`. Missing tools and bad settings are warned about there.
- Notifications don't arrive: another daemon may hold the name. This should answer
  `('quickshell', 'quickshell', …)`:

  ```sh
  gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.GetServerInformation
  ```

- The lock screen checks passwords through the PAM service `myelin`: `/etc/pam.d/myelin` (the
  NixOS module creates it), else the package's own (pam_unix). Test it before you rely on it:
  `nix run nixpkgs#pamtester -- myelin $USER authenticate`.
- A setting doesn't apply: `myelin ipc call settings get <key>` names the layer it comes from.

## Develop

```sh
nix develop
quickshell -p shell                        # run from source, reloads on save
nix flake check                            # lint, evaluation and the test suites
sh tests/run.sh                            # every test suite, then a summary
sh tests/run.sh settings                   # one suite
nix run .#locktest                         # the lock screen in a nested niri
nix run .#gallery                          # every state as PNGs
```

The header of `tests/run.sh` lists its options.

## Packaging

The AUR packages are in `packaging/aur/` (`myelin`, `myelin-git`), the Debian package for the
Open Build Service in `packaging/obs/` (`debian/`, `myelin.dsc`, `_service`). All are written by
hand. A dependency added or removed goes into both PKGBUILDs (then `makepkg --printsrcinfo >
.SRCINFO` in each folder), `obs/debian/control` and `nix/package.nix`. Build the AUR packages in a
copy (the AUR clone): makepkg writes into the folder, and `myelin-git`'s `pkgver()` rewrites its
PKGBUILD.

A release:

1. Write the version to `VERSION`; set `pkgver` and `pkgrel=1` in `aur/myelin/PKGBUILD`; in
   `obs/`, the version in `myelin.dsc` (`Version`, `DEBTRANSFORM-TAR`) and `_service`, and a new
   `debian/changelog` entry (`dch -v <version>-1`). `nix flake check` has a `release-versions`
   check that these agree.
2. Tag the commit `v<version>` and push the tag.
3. Put the release tarball's `sha256sum` into `aur/myelin/PKGBUILD`, regenerate its `.SRCINFO`,
   and push both to the AUR clone.
4. Open Build Service: copy `obs/_service`, `obs/myelin.dsc` and `debian.tar.gz`
   (`tar -C packaging/obs -czf debian.tar.gz debian`) into the `osc` checkout, then
   `osc addremove` and `osc commit`. The OBS project config needs `Preinstall: tar` for Debian
   Testing and Unstable.

A packaging-only fix raises `pkgrel` (AUR) or the Debian revision (`<version>-2` in the
changelog and `myelin.dsc`).

## License

GPL-3.0-only, see `LICENSE`. The icons are Lucide's (ISC; the ones Lucide took from Feather: MIT),
see `shell/icons/LUCIDE-LICENSE`.
