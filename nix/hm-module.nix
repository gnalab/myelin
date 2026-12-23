# home-manager module: programs.myelin.settings becomes ~/.config/myelin/settings.json, checked at build
# time; it wins key by key over the NixOS module's /etc/xdg file. Neither installs nor runs myelin (the
# NixOS module does); without it this only writes the file.
self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.myelin;
  settingsFile = import ./settings-check.nix {
    inherit pkgs;
    myelin = cfg.package;
    inherit (cfg) settings;
  };
in
{
  options.programs.myelin = {
    enable = lib.mkEnableOption "myelin's per-user settings file";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "myelin.packages.\${system}.default";
      description = ''
        The myelin package whose settings check validates the file and whose
        `myelin ipc call settings reload` runs after a change: the one the
        NixOS module runs.
      '';
    };

    settings = lib.mkOption {
      type = (pkgs.formats.json { }).type;
      default = { };
      example = lib.literalExpression ''
        {
          island.output = "DP-1";
          clock.time = "h:mm AP";
          dock.sections = [
            { name = "find"; items = [ "launcher" "clipboard" ]; }
            { name = "rest"; items = [ "media" "sound" "power" ]; }
          ];
        }
      '';
      description = ''
        This user's settings (the keys of myelin's settings.json), written to
        ~/.config/myelin/settings.json; they win key by key over the NixOS
        module's programs.myelin.settings. The keys: the shell's settings page;
        their descriptions: shell/registry/CoreSettings.qml and
        shell/modules/<name>/Module.qml. An unknown key or a bad value fails
        the build. A hand-written file in its place stops home-manager: move
        it into this option first (or home-manager.backupFileExtension).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile."myelin/settings.json" = lib.mkIf (cfg.settings != { }) {
      source = settingsFile;
      # A new store link isn't seen by the file watch: tell the running shell to re-read. Activation may run
      # without a display, and quickshell answers other displays only with --any-display; no shell is fine.
      onChange = ''
        ${lib.getExe cfg.package} ipc --any-display call settings reload || true
      '';
    };
  };
}
