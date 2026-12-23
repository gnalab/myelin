{
  lib,
  stdenv,
  cmake,
  ninja,
  qt6,
}:

# The native QML modules (plugin/): Myelin.Bluez (pairing agent) and Myelin.Logind (lock requests, sleep),
# built against nixpkgs' quickshell's Qt
stdenv.mkDerivation {
  pname = "myelin-plugin";
  version = lib.fileContents ../VERSION;

  src = ../plugin;

  nativeBuildInputs = [
    cmake
    ninja
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
  ];

  # A plugin, not an app: quickshell's own wrapper sets up Qt
  dontWrapQtApps = true;

  meta = {
    description = "myelin's native QML modules: BlueZ pairing agent, logind session";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
