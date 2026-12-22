# The formatter `nix fmt` runs and the flake's format check: treefmt with
# nixfmt for Nix, ruff for Python (nix/ruff.toml; the fakes in tests/fakes/bin
# that are Python scripts without .py) and clang-format for plugin/
# (plugin/.clang-format)
{ pkgs }:
pkgs.treefmt.withConfig {
  runtimeInputs = [
    pkgs.nixfmt
    pkgs.ruff
    pkgs.clang-tools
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
        options = [
          "format"
          "--config"
          "${./ruff.toml}"
        ];
        includes = [
          "*.py"
          "tests/fakes/bin/fakejob"
          "tests/fakes/bin/nmcli"
          "tests/fakes/bin/systemctl"
          "tests/fakes/bin/tailscale"
          "tests/fakes/bin/vpnfake"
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
    };
  };
}
