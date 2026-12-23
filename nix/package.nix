{
  lib,
  stdenvNoCC,
  cmake,
  ninja,
  python3,
  xkeyboard-config,
  quickshell,
  myelin-plugin,
  kdePackages,
  adwaita-fonts,
  cava,
  libqalculate,
  cliphist,
  wl-clipboard,
  wtype,
  coreutils,
  gnugrep,
  getent,
  brightnessctl,
  ddcutil,
  dconf,
  matugen,
  procps,
  zenity,
  libnotify,
  xdg-terminal-exec,
  xdg-utils,
  pipewire,
}:

let
  # The tools the shell runs, on the launcher's PATH, by the name services/Tools.qml checks
  tools = {
    inherit
      cava
      cliphist
      wl-clipboard
      wtype
      coreutils
      getent
      brightnessctl
      ddcutil
      dconf
      matugen
      procps
      zenity
      ;
    qalc = libqalculate;
    grep = gnugrep;
  };
  # Session tools and what launched programs need (they get the user's PATH): the NixOS module installs
  # them. Tools.qml doesn't check notify-send (for scripts and the user).
  sessionTools = {
    inherit libnotify xdg-terminal-exec xdg-utils;
    pw-metadata = pipewire;
  };
  # Checked at start, but must be the running system's own (NetworkManager, systemd): not installed here
  systemTools = [
    "findutils"
    "networkmanager"
    "systemd"
  ];
  # Image formats beyond Qt's own (webp, tiff, avif, jxl, heif), against quickshell's qtbase;
  # kimageformats first where both read one (tga)
  qtPlugins = [
    kdePackages.kimageformats
    kdePackages.qtimageformats
  ];
in

# The install every distro gets (top-level CMakeLists.txt), the native QML modules built apart
# (nix/plugin.nix) and the rest from nixpkgs: the launcher runs nixpkgs' quickshell with the tools on its
# PATH, the Qt plugins on QT_PLUGIN_PATH, the Adwaita fonts in share/myelin/fonts.conf.
stdenvNoCC.mkDerivation {
  pname = "myelin";
  version = lib.fileContents ../VERSION;

  # Only what the build reads, so an edit elsewhere (README, tests) rebuilds nothing
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../CMakeLists.txt
      ../VERSION
      ../LICENSE
      ../shell
      ../plugin
      ../packaging/myelin.in
      ../packaging/myelin.service.in
      ../packaging/fonts.conf.in
      ../packaging/fonts
      ../packaging/xkb-layouts.py
    ];
  };

  nativeBuildInputs = [
    cmake
    ninja
    python3
  ];

  cmakeFlags = [
    (lib.cmakeBool "MYELIN_PLUGIN" false)
    (lib.cmakeFeature "MYELIN_QML_DIR" "${myelin-plugin}/lib/qt-6/qml")
    (lib.cmakeFeature "QUICKSHELL" (lib.getExe' quickshell "quickshell"))
    (lib.cmakeFeature "MYELIN_PATH" (lib.makeBinPath (lib.attrValues tools)))
    (lib.cmakeFeature "MYELIN_QT_PLUGIN_PATH" (
      lib.concatMapStringsSep ":" (p: "${p}/lib/qt-6/plugins") qtPlugins
    ))
    (lib.cmakeFeature "MYELIN_FONTS_DIR" "${adwaita-fonts}/share/fonts")
    (lib.cmakeBool "MYELIN_FONTS_COPY" false)
    (lib.cmakeFeature "XKB_RULES_DIR" "${xkeyboard-config}/share/X11/xkb/rules")
  ];

  passthru = {
    inherit
      tools
      sessionTools
      systemTools
      qtPlugins
      ;
  };

  meta = {
    description = "Dynamic-Island-style desktop shell for niri and Hyprland";
    homepage = "https://github.com/gnalab/myelin";
    # The shell's code; the Lucide icons (ISC, Feather's MIT: shell/icons/LUCIDE-LICENSE)
    license = with lib.licenses; [
      gpl3Only
      isc
      mit
    ];
    platforms = lib.platforms.linux;
    mainProgram = "myelin";
  };
}
