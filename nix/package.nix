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
  zenity,
  libnotify,
  xdg-terminal-exec,
  xdg-utils,
  pipewire,
}:

let
  # The tools the shell runs itself, on the launcher's PATH, by the name
  # services/Tools.qml checks them under at start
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
      zenity
      ;
    qalc = libqalculate;
    grep = gnugrep;
  };
  # The tools of the session and the programs the shell starts (launched
  # programs get the user's PATH): the NixOS module installs them
  # system-wide. notify-send is for scripts and the user; Tools.qml doesn't
  # check it.
  sessionTools = {
    inherit libnotify xdg-terminal-exec xdg-utils;
    pw-metadata = pipewire;
  };
  # Checked at start too, but the running system's own (they must match it:
  # NetworkManager, systemd), so neither here nor in the NixOS module
  systemTools = [
    "findutils"
    "networkmanager"
    "systemd"
  ];
  # The wallpaper's image formats beyond Qt's own (webp, tiff; avif, jxl,
  # heif), built against the same qtbase as quickshell; kimageformats' readers
  # first where both read a format (tga)
  qtPlugins = [
    kdePackages.kimageformats
    kdePackages.qtimageformats
  ];
in

# The install every distro gets (the top-level CMakeLists.txt), with the
# native QML modules built apart (nix/plugin.nix, also the flake's `plugin`)
# and the rest taken from nixpkgs in place: the launcher (packaging/myelin.in)
# runs nixpkgs' quickshell (its Qt brings the QML modules the shell imports);
# the tools on the launcher's PATH, the Qt plugins on QT_PLUGIN_PATH, the
# Adwaita fonts' folder in share/myelin/fonts.conf.
stdenvNoCC.mkDerivation {
  pname = "myelin";
  version = lib.fileContents ../VERSION;

  # What the build reads, so an edit elsewhere (README, tests) rebuilds
  # nothing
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

  # For the devShell, the NixOS module and the flake check tools-listed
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
    # The shell's code; the Lucide icons in shell/icons/ (ISC, the ones
    # from Feather MIT: shell/icons/LUCIDE-LICENSE)
    license = with lib.licenses; [
      gpl3Only
      isc
      mit
    ];
    platforms = lib.platforms.linux;
    mainProgram = "myelin";
  };
}
