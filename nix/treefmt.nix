# The formatter `nix fmt` runs and the flake's format check: treefmt with
# nixfmt for Nix, ruff for Python (ruff.toml; the fakes in tests/fakes/bin
# that are Python scripts without .py), clang-format for plugin/
# (plugin/.clang-format) and qmlformat (Qt's defaults) for QML
{ pkgs }:
pkgs.treefmt.withConfig {
  runtimeInputs = [
    pkgs.nixfmt
    pkgs.ruff
    pkgs.clang-tools
    pkgs.kdePackages.qtdeclarative
  ];
  settings = {
    on-unmatched = "debug";
    formatter = {
      nixfmt = {
        command = "nixfmt";
        includes = [ "*.nix" ];
      };
      ruff = {
        command = "ruff";
        options = [ "format" ];
        includes = [
          "*.py"
          "tests/fakes/bin/systemctl"
          "tests/fakes/bin/tailscale"
        ];
      };
      clang-format = {
        command = "clang-format";
        options = [ "-i" ];
        includes = [
          "plugin/*.cpp"
          "plugin/*.h"
        ];
      };
      qmlformat = {
        command = "qmlformat";
        options = [ "-i" ];
        includes = [ "*.qml" ];
        # Test bodies with more than one top-level object (their suite cuts
        # them into another file): not a QML document on their own
        excludes = [
          "tests/frame/frame.qml"
          "tests/menu/menu.qml"
          "tests/view-bar/bar.qml"
          "tests/view-surfaces/surfaces.qml"
        ];
      };
    };
  };
}
