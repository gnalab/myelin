# The formatter of `nix fmt` and the format check: nixfmt, ruff (incl. the Python fakes without .py),
# clang-format for plugin/ and qmlformat (Qt's defaults)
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
        # Test bodies with more than one top-level object (cut into another file by their suite)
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
