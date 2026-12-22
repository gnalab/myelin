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
      # programs.myelin.settings checked by the package's own settings check
      # (nix/settings-check.nix), as the modules do
      checkSettings = pkgs: checkSettingsOf pkgs (myelinOf pkgs);
      # ... by the settings check of another build of the package
      checkSettingsOf =
        pkgs: myelin: settings:
        import ./nix/settings-check.nix { inherit pkgs myelin settings; };
      # The package
      myelinOf = pkgs: self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      # A build of the package (base) with a folder of nix/tests/ laid over
      # shell/ before the build: module folders (modules/<name>/) and the
      # module list that names them (modulelist/)
      withModules =
        base: dir:
        base.overrideAttrs (old: {
          pname = "myelin-test-modules";
          postPatch = (old.postPatch or "") + ''
            cp -r ${dir}/. shell/
            chmod -R u+w shell
          '';
        });
      # The package without its module folders, the core alone (whatever
      # modules shell/modules/ holds, also none), its module list empty
      # (nix/tests/core-only): the base of the checks that must not depend
      # on them
      coreOnly =
        pkgs:
        withModules ((myelinOf pkgs).overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            rm -rf shell/modules shell/modulelist
          '';
        })) ./nix/tests/core-only;
      # A boot of a build of the package offscreen, its IPC answers and its
      # log checked (nix/boot-check.nix)
      bootCheck =
        pkgs: name: myelin: expect:
        import ./nix/boot-check.nix ({ inherit pkgs name myelin; } // expect);
      # What the core alone (coreOnly) answers: `island views` (its view of
      # registry/Views.qml `core`; the shared look has no section without
      # modules), tabs as "|", and its IPC targets (shell.qml,
      # services/Settings.qml)
      coreViews = "settings|Settings|system|on";
      coreTargets = [
        "idle"
        "island"
        "lock"
        "settings"
      ];
      # The native QML modules (plugin/: pairing agent, logind), and the import
      # dir they land in
      plugin = pkgs: pkgs.callPackage ./nix/plugin.nix { };
      pluginQml = pkgs: "${plugin pkgs}/lib/qt-6/qml";
      # The dependency table (packaging/deps.json) as packages
      deps = pkgs: import ./nix/deps.nix pkgs;
      # The .SRCINFO of the PKGBUILD in the current folder, on stdout
      printSrcinfo =
        pkgs: "MAKEPKG_CONF=${pkgs.pacman}/etc/makepkg.conf ${pkgs.pacman}/bin/makepkg --printsrcinfo";
      # A command run in the repo (it writes files there)
      inRepo =
        pkgs: name: text:
        pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [ pkgs.python3 ];
          text = ''
            if [ ! -e flake.nix ] || [ ! -e shell/shell.qml ]; then
              echo "Run this in the myelin repo (it writes files there)." >&2
              exit 1
            fi
            ${text}
          '';
        };
    in
    {
      packages = forAllSystems (pkgs: {
        default = pkgs.callPackage ./nix/package.nix { myelin-plugin = plugin pkgs; };
        plugin = plugin pkgs;
        # `nix run .#locktest`: the lock screen alone in a nested niri
        locktest = pkgs.callPackage ./nix/locktest.nix {
          myelin = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
        # `nix run .#gallery`: every state rendered to PNGs for the design pass
        gallery = pkgs.callPackage ./nix/gallery.nix {
          myelin = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
        # `nix run .#update-icons [-- <name>...]` in the repo: copies Lucide's
        # SVG files into shell/icons/, every one there and the names given
        # (nix/icons.nix)
        update-icons = pkgs.callPackage ./nix/icons.nix { };
        # `nix run .#update-deps` in the repo: rewrites what derives from
        # packaging/deps.json (shell/services/Deps.qml, README's Dependencies)
        update-deps = inRepo pkgs "myelin-update-deps" "python3 packaging/deps.py";
        # `nix run .#update-packaging` in the repo (as a user, not root):
        # rewrites the AUR and Debian packages' generated parts from
        # packaging/deps.json and VERSION (packaging/distro.py; its arguments,
        # e.g. --sha256 at a release, pass through), then each PKGBUILD's
        # .SRCINFO (makepkg --printsrcinfo)
        update-packaging = inRepo pkgs "myelin-update-packaging" ''
          python3 packaging/distro.py "$@"
          for dir in packaging/aur/*/; do
            (cd "$dir" && ${printSrcinfo pkgs} > .SRCINFO.new)
            mv "$dir.SRCINFO.new" "$dir.SRCINFO"
            echo "Wrote $dir.SRCINFO."
          done
        '';
        # `nix run .#update-settings-docs` in the repo: rewrites README's settings
        # key reference from the keys (nix/settings-check/docs.py, run by this
        # flake's quickshell)
        update-settings-docs =
          inRepo pkgs "myelin-update-settings-docs"
            "python3 nix/settings-check/docs.py --quickshell ${
              pkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.default
            }";
        # `nix run .#tests -- [options] [suite...]` in the repo: tests/run.sh
        # with the tools the suites need (the package itself it builds from
        # the repo's files, untracked ones too)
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
          # The shell's tools from the dependency table (packaging/deps.json),
          # as the package's launcher has them
          packages = [
            pkgs.quickshell
            pkgs.kdePackages.qtdeclarative # qmllint, qmlls, qmlformat
            pkgs.nixfmt
            pkgs.python3 # packaging/deps.py
          ]
          ++ (deps pkgs).path;
          # nix/qmllint.sh shell $QML_DIRS
          QML_DIRS = "${pkgs.quickshell}/lib/qt-6/qml ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml ${pluginQml pkgs}";
          # `quickshell -p shell` finds the Myelin.* QML modules (the
          # package's launcher sets the same)
          QML_IMPORT_PATH = pluginQml pkgs;
          # The wallpaper's image formats (webp, tiff, avif, jxl, heif), as in
          # the package's launcher; quickshell's own wrapper prefixes its dirs
          QT_PLUGIN_PATH =
            pkgs.lib.concatMapStringsSep ":" (p: "${p}/lib/qt-6/plugins")
              (deps pkgs).qtPlugins;
        };
      });

      checks = forAllSystems (pkgs: {
        qmllint =
          pkgs.runCommand "myelin-qmllint" { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
            ''
              bash ${./nix/qmllint.sh} ${./shell} \
                ${pkgs.quickshell}/lib/qt-6/qml \
                ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
                ${pluginQml pkgs}
              touch $out
            '';
        # The lock-only shell.qml of `nix run .#locktest`, in its config
        qmllint-locktest =
          pkgs.runCommand "myelin-qmllint-locktest"
            { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
            ''
              bash ${./nix/qmllint.sh} ${self.packages.${pkgs.stdenv.hostPlatform.system}.locktest.config} \
                ${pkgs.quickshell}/lib/qt-6/qml \
                ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
                ${pluginQml pkgs}
              touch $out
            '';
        # The gallery's config (`nix run .#gallery`): the package's shell with
        # the fixture services; a fixture missing a member the views use
        # fails here
        qmllint-gallery =
          pkgs.runCommand "myelin-qmllint-gallery" { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
            ''
              bash ${./nix/qmllint.sh} ${self.packages.${pkgs.stdenv.hostPlatform.system}.gallery.config} \
                ${pkgs.quickshell}/lib/qt-6/qml \
                ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
                ${pluginQml pkgs}
              touch $out
            '';
        # The gallery's scenarios and coverage.json: see nix/gallery/expand.py
        gallery-scenarios =
          pkgs.runCommand "myelin-gallery-scenarios" { nativeBuildInputs = [ pkgs.python3 ]; }
            ''
              python3 ${./nix/gallery/expand.py} --check ${./nix/gallery/scenarios.json} \
                ${./nix/gallery/coverage.json}
              touch $out
            '';
        # Every shell/icons/*.svg and LUCIDE-LICENSE is the pinned Lucide
        # version's file (nix/icons.nix), and every icon there is used: its
        # name is a quoted string somewhere in shell/
        icons-current =
          let
            lucide = self.packages.${pkgs.stdenv.hostPlatform.system}.update-icons;
          in
          pkgs.runCommand "myelin-icons-current" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
            for file in ${./shell/icons}/*.svg; do
              name=$(basename "$file" .svg)
              if [ ! -e "${lucide.src}/icons/$name.svg" ]; then
                echo "shell/icons/$name.svg: Lucide ${lucide.version} has no icon $name" >&2
                exit 1
              fi
              if ! diff -u "${lucide.src}/icons/$name.svg" "$file"; then
                echo "shell/icons/$name.svg is not Lucide ${lucide.version}'s: run nix run .#update-icons" >&2
                exit 1
              fi
              if ! grep -rqF --include='*.qml' --include='*.js' "\"$name\"" ${./shell}; then
                echo "shell/icons/$name.svg: nothing in shell/ names it; git rm it" >&2
                exit 1
              fi
            done
            if ! diff -u ${lucide.src}/LICENSE ${./shell/icons/LUCIDE-LICENSE}; then
              echo "shell/icons/LUCIDE-LICENSE is not Lucide ${lucide.version}'s: run nix run .#update-icons" >&2
              exit 1
            fi
            touch $out
          '';
        # The shell without its modules (the core alone) boots clean: its views
        # are the core's (`island views`), its IPC targets too
        modules-none = bootCheck pkgs "myelin-modules-none" (coreOnly pkgs) {
          calls = [
            {
              call = [
                "island"
                "views"
              ];
              answer = coreViews;
            }
          ];
          targets = coreTargets;
        };
        # ... and with a module added to the core alone and listed in its
        # modulelist/ (nix/tests/modules-probe: a panel, a bar part, a key,
        # Main.qml with an IPC target): its panel
        # joins the views in its group's order, on with its module, its bar
        # part the default of its zone's key by its order, and its target
        # answers with its key's default
        modules-probe =
          bootCheck pkgs "myelin-modules-probe" (withModules (coreOnly pkgs) ./nix/tests/modules-probe)
            {
              calls = [
                {
                  call = [
                    "island"
                    "views"
                  ];
                  answer = "probe|Probe|connect|on\n${coreViews}";
                }
                {
                  call = [
                    "probe"
                    "ping"
                  ];
                  answer = "pong";
                }
                {
                  call = [
                    "probe"
                    "right"
                  ];
                  answer = "layout,battery,probe";
                }
              ];
              targets = coreTargets ++ [ "probe" ];
            };
        # The committed shell/services/Deps.qml and README's Dependencies
        # section are what packaging/deps.py writes from packaging/deps.json
        deps-current = pkgs.runCommand "myelin-deps-current" { nativeBuildInputs = [ pkgs.python3 ]; } ''
          python3 ${./packaging/deps.py} --check --deps ${./packaging/deps.json} \
            --qml ${./shell/services/Deps.qml} --readme ${./README.md}
          touch $out
        '';
        # The AUR and Debian packages' generated parts are what
        # packaging/distro.py writes from packaging/deps.json and VERSION
        # (and the shell's QML imports are the table's qml-module entries);
        # every entry's packages.nix is a package of this nixpkgs; the fonts
        # the other packages bundle are the release nixpkgs' adwaita-fonts is
        packaging-current =
          let
            table = (builtins.fromJSON (builtins.readFile ./packaging/deps.json)).deps;
            noAttr = builtins.filter (
              d: !pkgs.lib.hasAttrByPath (pkgs.lib.splitString "." d.packages.nix) pkgs
            ) table;
            bundle = (builtins.head (builtins.filter (d: d.bundled or false) table)).bundle;
            nixFonts = builtins.head (deps pkgs).fonts;
            bundleHash = builtins.convertHash {
              hash = bundle.sha256;
              hashAlgo = "sha256";
              toHashFormat = "sri";
            };
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                ./VERSION
                ./packaging
                ./shell
              ];
            };
          in
          pkgs.runCommand "myelin-packaging-current" { nativeBuildInputs = [ pkgs.python3 ]; } ''
            ${pkgs.lib.concatMapStrings (d: ''
              echo "packaging/deps.json: ${d.id}: packages.nix ${d.packages.nix} is no package of nixpkgs" >&2
            '') noAttr}
            ${pkgs.lib.optionalString
              (nixFonts.version != bundle.version || nixFonts.src.outputHash != bundleHash)
              ''
                echo "packaging/deps.json: the fonts' bundle (${bundle.version}) is not nixpkgs' ${nixFonts.name} (${nixFonts.src.outputHash}): update bundle.version and bundle.sha256" >&2
                exit 1
              ''
            }
            ${pkgs.lib.optionalString (noAttr != [ ]) "exit 1"}
            python3 ${src}/packaging/distro.py --check --root ${src}
            touch $out
          '';
        # The committed .SRCINFO files are what makepkg --printsrcinfo makes
        # of their PKGBUILDs
        aur-srcinfo-current =
          pkgs.runCommand "myelin-aur-srcinfo-current" { nativeBuildInputs = [ pkgs.pacman ]; }
            ''
              stale=0
              for dir in ${./packaging/aur}/*/; do
                name=$(basename "$dir")
                mkdir "$name"
                cp "$dir/PKGBUILD" "$name/"
                (cd "$name" && ${printSrcinfo pkgs} > .SRCINFO)
                if ! diff -u "$dir/.SRCINFO" "$name/.SRCINFO"; then
                  echo "packaging/aur/$name/.SRCINFO is stale: run nix run .#update-packaging" >&2
                  stale=1
                fi
              done
              [ "$stale" = 0 ]
              touch $out
            '';
        # The PKGBUILDs as bash (the variables makepkg reads or sets are
        # neither unused nor unset)
        aur-shellcheck =
          pkgs.runCommand "myelin-aur-shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; }
            ''
              shellcheck -s bash -e SC2034,SC2154 ${./packaging/aur}/*/PKGBUILD
              touch $out
            '';
        # The Debian files parse (dpkg-parsechangelog, python-debian's control
        # and copyright parsers), dpkg-source builds a source package of them
        # with the fields packaging/obs/myelin.dsc has, and debian/rules finds
        # the fonts tarball where the build service puts it
        debian-lint =
          pkgs.runCommand "myelin-debian-lint"
            {
              nativeBuildInputs = [
                pkgs.dpkg
                pkgs.gnumake
                (pkgs.python3.withPackages (p: [ p.python-debian ]))
              ];
            }
            ''
              python3 ${./nix/debian-lint.py} ${./packaging/obs}
              touch $out
            '';
        # README's settings key reference (every key's description and default)
        # is what nix/settings-check/docs.py writes from the keys
        settings-docs-current =
          pkgs.runCommand "myelin-settings-docs-current" { nativeBuildInputs = [ pkgs.python3 ]; }
            ''
              python3 ${./nix/settings-check}/docs.py --check \
                --quickshell ${pkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.default} \
                --shell ${./shell} --readme ${./README.md}
              touch $out
            '';
        # The settings check passes a good file through
        settings-good = checkSettings pkgs {
          wallpaper.color = "#ff8800";
          island = {
            output = "DP-1";
            closeDelay = 5000;
            hover.open = false;
            separator = "groove";
            scale = 1;
            escape = "close";
          };
          peek = {
            hold.level = 1500;
            hold.status = 2000;
            status = false;
          };
          theme = {
            mode = "auto";
            labels = "caps";
          };
          bar = {
            right = [
              "layout"
              "tray"
              "battery"
            ];
            battery = "always";
            layout = "off";
          };
          workspaces.empty = false;
          tray = {
            hide = [ ];
            tint = "color";
            max = 0;
          };
          fonts = {
            size = 13;
            ui = "JetBrains Mono";
            mono = "JetBrains Mono";
          };
          dock.sections = [
            {
              name = "find";
              items = [
                "launcher"
                "clipboard"
              ];
            }
            {
              name = "system";
              items = [ "power" ];
            }
          ];
          launcher = {
            frecency = 7;
            rows = 6;
            history = 0;
            shiftEnter = "run";
            terminal = ''"my term" -e'';
          };
          notifications = {
            whileOpen = "after";
            peekClick = "panel";
            clickOpens = [
              {
                app = "niri";
                open = "clipboard";
              }
            ];
            history.max = 50;
          };
          clipboard = {
            max = 50;
            pasteKeys = "shift-insert";
          };
          display = {
            step = 10;
            ddc = false;
            min = 5;
            keys = "all";
            exponent = 1;
          };
          battery.low = 20;
          wallpaper.folder = "~/Walls";
        };
        # A file naming views and bar parts this myelin doesn't have (a module
        # removed since) passes: the names are only printed, the shell leaves
        # them out and keeps the rest of each list
        settings-ids = checkSettings pkgs {
          bar.right = [
            "layout"
            "gone"
            "battery"
            "gone"
          ];
          dock.sections = [
            {
              name = "find";
              items = [
                "launcher"
                "ghost"
              ];
            }
            {
              name = "gone";
              items = [ "nothing" ];
            }
          ];
        };
        # A module's keys join the check (nix/tests/settings-modules, laid
        # into the core alone: the derived probe.enable, its rules, a key of
        # its bar part);
        # its other files (a singleton Qt can't build) stay out of the check
        settings-modules = checkSettingsOf pkgs (withModules (coreOnly pkgs) ./nix/tests/settings-modules) {
          probe = {
            enable = false;
            interval = 10;
            mode = "slow";
            views = [
              "settings"
              "ghost"
            ];
          };
          bar.probe.dots = 5;
        };
        # ... and modules whose keys break the rules fail it, naming each
        # (nix/tests/settings-modules-bad), as do the file's problems with them
        settings-modules-bad = pkgs.testers.testBuildFailure' {
          drv = checkSettingsOf pkgs (withModules (coreOnly pkgs) ./nix/tests/settings-modules-bad) {
            probe = {
              enable = false;
              count = 2;
            };
          };
          expectedBuilderLogEntries = [
            "the package's settings keys (core or a module's) break the key rules:"
            "module probe: lock belongs to the core settings; its keys under it are left out"
            ''module probe: prefix "two words" is not one word''
            "module probe: bar.caption belongs to the core settings; its keys under it are left out"
            "module probe: probe.enable should be a boolean"
            "module probe: key other.thing is outside its prefixes (probe, lock, two words) and bar.<its bar part>"
            "module probe: key probe.count: its default should be at least 1, not 0"
            "module probe: key probe.size is declared twice (or holds other keys)"
            "module probe: key probe.size.inner is inside key probe.size"
            ''module probe: key probe.list: among "colours" is no set (views, barParts)''
            ''module probe: key probe.views: its default names "ghost", not in its set''
            "module probe: key probe.table: a default is a value or a list, not an object"
            "module probe: key probe.nothing has no default (value)"
            ''module probe: key "probe" is no key path (words joined by dots)''
            "module probe: key probe.waits needs probe.ghost, which is no key"
            "module probe_two: probe is module probe's too; its keys under it are left out"
            "module probe_two: its prefixes leave out its name, so it has no probe_two.enable"
            "programs.myelin.settings has problems:"
            "unknown key probe.count"
          ];
        };
        # A module removed since (the probe of modules-probe, against the core
        # alone): a file naming its panel in an id list only gets a warning
        # (the list keeps its other names), but its own keys are unknown keys,
        # a problem like a typo (remove them too)
        settings-removed-module = pkgs.testers.testBuildFailure' {
          drv = checkSettingsOf pkgs (coreOnly pkgs) {
            probe.enable = true;
            dock.sections = [
              {
                name = "connect";
                items = [ "probe" ];
              }
            ];
          };
          expectedBuilderLogEntries = [
            "programs.myelin.settings names what this myelin doesn't have (left out):"
            ''unknown name "probe" in dock.sections, left out (known: settings)''
            "programs.myelin.settings has problems:"
            "unknown key probe"
          ];
        };
        # ... and fails a bad one, naming each problem
        settings-bad = pkgs.testers.testBuildFailure' {
          drv = checkSettings pkgs {
            bar = {
              left = "clock";
              battery = "sometimes";
            };
            tray.tint = "grey";
            tray.max = 2.5;
            colours.accent = "#ff8800";
            island.hover.delay = -1;
            island.opacity = 0.5;
            island.scale = 2;
            wallpaper.color = "not a colour";
            theme.source = "palette";
            theme.mode = "dim";
            theme.labels = "small";
            peek.fullscreen = "loud";
            launcher.frecency = 0;
            launcher.rows = 0.5;
            launcher.history = 2.5;
            launcher.shiftEnter = "tab";
            island.escape = "back";
            clipboard.max = 0;
            clipboard.pasteKeys = "insert";
            display.step = 0;
            battery.low = 0.15;
            launcher.terminal = "foot -e 'sh";
          };
          expectedBuilderLogEntries = [
            "programs.myelin.settings has problems:"
            "unknown key colours"
            "bar.left should be array, not string"
            ''bar.battery should be one of "auto", "always", "off", not "sometimes"''
            ''tray.tint should be one of "accent", "mono", "color", not "grey"''
            "tray.max should be a whole number, not 2.5"
            "island.hover.delay should be at least 0, not -1"
            "island.opacity should be at least 0.8, not 0.5"
            "island.scale should be at most 1.5, not 2"
            "wallpaper.color is not a colour: not a colour"
            "unknown key theme.source"
            ''theme.mode should be one of "auto", "dark", "light", not "dim"''
            ''theme.labels should be one of "heading", "caps", not "small"''
            ''peek.fullscreen should be one of "quiet", "all", "none", not "loud"''
            "launcher.frecency should be at least 1, not 0"
            "launcher.rows should be at least 1, not 0.5"
            "launcher.history should be a whole number, not 2.5"
            ''launcher.shiftEnter should be one of "workspace", "run", not "tab"''
            ''island.escape should be one of "clear", "close", not "back"''
            "clipboard.max should be at least 1, not 0"
            ''clipboard.pasteKeys should be one of "shift-insert", "auto", "ctrl-v", "ctrl-shift-v", not "insert"''
            "display.step should be at least 1, not 0"
            "battery.low should be a whole number, not 0.15"
            "launcher.terminal should look like a command, its quotes closed (e.g. foot -e), not \"foot -e 'sh\""
          ];
        };
        # The settings suite (tests/settings, as `sh tests/run.sh settings`
        # runs it) in the build sandbox, over the package: the settings
        # engine (layers, overrides.json, issues, entries), its IPC, the
        # Stepper, every case against tests/settings/golden.txt, the module
        # key rules, the key reference's generator; and the test lib's own
        # suite (tests/selftest) it stands on, PAM and a private D-Bus in the
        # sandbox included
        tests-settings =
          let
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                ./tests
                ./nix/settings-check
                ./nix/boot-check
                ./packaging/deps.json
                ./README.md
              ];
            };
          in
          pkgs.runCommand "myelin-tests-settings"
            {
              nativeBuildInputs = [
                pkgs.python3
                pkgs.procps
              ];
            }
            ''
              P=${myelinOf pkgs} DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
                sh ${src}/tests/run.sh selftest settings
              touch $out
            '';
        # The lock suite's fail-closed phases (tests/lock: service, giveup,
        # flow, ipc) in the build sandbox, over the package: nothing but the
        # password unlocks, no lock() or sleep during the leave delay lets it
        # through, a lost lock is taken again, a check PAM never answers is
        # given up without unlocking, no unlock over IPC, the password in no
        # log, file or process's arguments
        tests-lock =
          let
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                ./tests
                ./nix/boot-check
              ];
            };
          in
          pkgs.runCommand "myelin-tests-lock"
            {
              nativeBuildInputs = [
                pkgs.python3
                pkgs.procps
              ];
            }
            ''
              P=${myelinOf pkgs} DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
                PHASES="service giveup flow ipc" sh ${src}/tests/run.sh lock
              touch $out
            '';
        # The shared pieces' suites (tests/controls, tests/patterns,
        # tests/widgets) in the build sandbox, over the package: each piece
        # made on its own and driven through its methods and QtTest's events
        tests-pieces =
          let
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                ./tests
                ./nix/boot-check
              ];
            };
          in
          pkgs.runCommand "myelin-tests-pieces"
            {
              nativeBuildInputs = [
                pkgs.python3
                pkgs.procps
              ];
            }
            ''
              P=${myelinOf pkgs} DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
                sh ${src}/tests/run.sh controls patterns widgets
              touch $out
            '';
        # The views' suites (tests/frame, tests/menu, tests/view-find,
        # tests/view-connect, tests/view-listen, tests/view-look,
        # tests/view-system, tests/view-options, tests/view-surfaces,
        # tests/view-bar) in the build sandbox, over the package and the
        # gallery's offscreen config: the island's frame and menu layer, the
        # Find, Connect, Listen, Look and System views, the settings page's
        # Advanced rows, needs and units, the lock and idle surfaces, and the
        # bar, dock, peeks and tray menu over their fixture services; and
        # tests/services-real, the real services those fixtures stand in for
        # (Brightness, the notifications' Mute) over fake tools
        tests-views =
          let
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                ./tests
                ./nix/boot-check
              ];
            };
          in
          pkgs.runCommand "myelin-tests-views"
            {
              nativeBuildInputs = [
                pkgs.python3
                pkgs.procps
              ];
            }
            ''
              P=${myelinOf pkgs} G=${self.packages.${pkgs.stdenv.hostPlatform.system}.gallery.configOffscreen} \
                DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
                sh ${src}/tests/run.sh frame menu view-find view-connect view-listen view-look view-system \
                view-options view-surfaces view-bar services-real
              touch $out
            '';
      });

      # programs.myelin.enable: the package plus a systemd user service;
      # programs.myelin.settings: the system-wide settings file
      nixosModules.default = import ./nix/nixos-module.nix self;

      # programs.myelin.settings: the user's settings file (no service; the
      # NixOS module runs the shell). homeManagerModules is the older name.
      homeModules.default = import ./nix/hm-module.nix self;
      homeManagerModules.default = self.homeModules.default;

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
