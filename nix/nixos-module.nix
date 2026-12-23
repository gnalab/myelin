# NixOS module: myelin as a systemd user service in the graphical session, with the lock screen's PAM
# service. programs.myelin.settings becomes /etc/xdg/myelin/settings.json, checked at build time; each
# user's ~/.config/myelin/settings.json wins over it.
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
    enable = lib.mkEnableOption "myelin, a Dynamic-Island-style desktop shell";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "myelin.packages.\${system}.default";
      description = "The myelin package.";
    };

    settings = lib.mkOption {
      type = (pkgs.formats.json { }).type;
      default = { };
      example = lib.literalExpression ''
        {
          island.output = "DP-1";
          theme.mode = "dark";
          bar.right = [ "tray" "battery" ];
          idle.lock = 600;
        }
      '';
      description = ''
        System-wide settings for every user, the keys of myelin's
        settings.json, written to /etc/xdg/myelin/settings.json. The
        shell's settings page lists the keys; each key's description is in
        shell/registry/CoreSettings.qml or shell/modules/<name>/Module.qml
        (README, Configuration). A user's own
        ~/.config/myelin/settings.json (by hand, or home-manager's
        programs.myelin.settings) wins key by key. The build checks them
        with myelin's own settings check: an unknown key or a bad value fails
        it with the problems listed. A switch reloads them in the running
        shell.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Launched programs get the user's PATH, not the package's: the tools they run are installed here
    environment.systemPackages = [ cfg.package ] ++ lib.attrValues cfg.package.sessionTools;

    # DDC/CI brightness (ddcutil) needs /dev/i2c-*: loads i2c-dev, seat user access (uaccess); off: no DDC sliders
    hardware.i2c.enable = lib.mkDefault true;

    # PAM service "myelin": pam_unix; fprintd stays out (password only, no fingerprint prompt)
    security.pam.services.myelin.fprintAuth = lib.mkDefault false;

    # A copy, not a store link: activation renames it over the old one, which the file watch sees as a save
    environment.etc."xdg/myelin/settings.json" = lib.mkIf (cfg.settings != { }) {
      source = settingsFile;
      mode = "0444";
    };

    # The notification name is activated through myelin's unit, so a notification sent before the session
    # target is up still lands here. Not with notifications.enable false: the name is another daemon's then.
    services.dbus.packages = lib.mkIf (cfg.settings.notifications.enable or true) [
      (pkgs.writeTextDir "share/dbus-1/services/org.myelin.Notifications.service" ''
        [D-BUS Service]
        Name=org.freedesktop.Notifications
        Exec=${lib.getExe' pkgs.coreutils "false"}
        SystemdService=myelin.service
      '')
    ];

    # The package's unit (packaging/myelin.service.in) plus a drop-in with what differs on NixOS
    systemd.packages = [ cfg.package ];
    systemd.user.services.myelin = {
      # NixOS doesn't read [Install]: the start with the session comes from here
      wantedBy = [ "graphical-session.target" ];
      # systemTools must match the running NetworkManager and systemd: the system's PATH, not the minimal one
      environment.PATH = lib.mkForce "/run/wrappers/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin";
      # A switch that changes only the settings reloads (the shell re-reads them) instead of restarting
      reloadTriggers = lib.mkIf (cfg.settings != { }) [ settingsFile ];
    };
  };
}
