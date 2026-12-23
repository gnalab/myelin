{
  description = "myelin: a Dynamic-Island-style desktop shell for niri and Hyprland, built with quickshell";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      # The package
      myelinOf = pkgs: self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      # The native QML modules (plugin/) and their import dir
      plugin = pkgs: pkgs.callPackage ./nix/plugin.nix { };
      pluginQml = pkgs: "${plugin pkgs}/lib/qt-6/qml";
      # The formatter (nix/treefmt.nix)
      treefmt = pkgs: import ./nix/treefmt.nix { inherit pkgs; };
    in
    {
      packages = forAllSystems (pkgs: {
        default = pkgs.callPackage ./nix/package.nix { myelin-plugin = plugin pkgs; };
        plugin = plugin pkgs;
        # `nix run .#locktest`: the lock screen alone in a nested niri
        locktest = pkgs.callPackage ./nix/locktest.nix {
          myelin = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
        # `nix run .#gallery`: every state rendered to PNGs
        gallery = pkgs.callPackage ./nix/gallery.nix {
          myelin = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
        # `nix run .#update-icons [-- <name>...]` in the repo: copies Lucide's
        # SVGs of every icon in shell/icons/ and the names given (nix/icons.nix)
        update-icons = pkgs.callPackage ./nix/icons.nix { };
        # `nix run .#tests -- [options] [suite...]` in the repo: tests/run.sh
        # with the suites' tools; it builds the package from the working tree
        tests = pkgs.writeShellApplication {
          name = "myelin-tests";
          runtimeInputs = [
            pkgs.python3
            pkgs.dbus
            pkgs.nss_wrapper
            pkgs.git
            pkgs.findutils
            pkgs.coreutils
            pkgs.gnugrep
            pkgs.gnused
            pkgs.gawk
            pkgs.procps
          ];
          text = ''
            if [ ! -e flake.nix ] || [ ! -e tests/run.sh ]; then
              echo "Run this in the myelin repo." >&2
              exit 1
            fi
            DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} exec sh tests/run.sh "$@"
          '';
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          # The shell's tools, as on the launcher's PATH (nix/package.nix)
          packages = [
            pkgs.quickshell
            pkgs.kdePackages.qtdeclarative # qmllint, qmlls, qmlformat
            pkgs.nixfmt
            pkgs.python3 # the tests
          ]
          ++ pkgs.lib.attrValues (myelinOf pkgs).tools;
          # nix/qmllint.sh shell $QML_DIRS
          QML_DIRS = "${pkgs.quickshell}/lib/qt-6/qml ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml ${pluginQml pkgs}";
          # `quickshell -p shell` finds the Myelin.* QML modules, as the
          # launcher sets it
          QML_IMPORT_PATH = pluginQml pkgs;
          # The wallpaper's image formats (webp, tiff, avif, jxl, heif), as the
          # launcher sets them; quickshell's wrapper prefixes its own dirs
          QT_PLUGIN_PATH =
            pkgs.lib.concatMapStringsSep ":" (p: "${p}/lib/qt-6/plugins")
              (myelinOf pkgs).qtPlugins;
        };
      });

      # `nix flake check`: lint, format, boot, settings and test checks
      # (nix/checks.nix)
      checks = forAllSystems (
        pkgs:
        import ./nix/checks.nix {
          inherit self pkgs;
          treefmt = treefmt pkgs;
          pluginQml = pluginQml pkgs;
        }
      );

      # programs.myelin.enable: the package plus a systemd user service;
      # programs.myelin.settings: the system-wide settings file
      nixosModules.default = import ./nix/nixos-module.nix self;

      # programs.myelin.settings: the user's settings file (no service; the
      # NixOS module runs the shell). homeManagerModules: the same module
      # under Home Manager's older output name.
      homeModules.default = import ./nix/hm-module.nix self;
      homeManagerModules.default = self.homeModules.default;

      formatter = forAllSystems treefmt;
    };
}
