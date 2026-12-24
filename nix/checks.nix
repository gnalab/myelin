# The flake's checks: lint, format, the gallery's scenarios, icons, boot and settings checks, packaging
# files and suites of tests/ in the build sandbox.
{
  self,
  pkgs,
  treefmt,
  # The import dir of the native QML modules (plugin/)
  pluginQml,
}:
let
  packages = self.packages.${pkgs.stdenv.hostPlatform.system};
  myelin = packages.default;
  # programs.myelin.settings checked as the modules check it
  checkSettings = checkSettingsOf myelin;
  checkSettingsOf = myelin: settings: import ./settings-check.nix { inherit pkgs myelin settings; };
  # A build of the package (base) with a tests/fixtures/ folder laid over shell/
  withModules =
    base: dir:
    base.overrideAttrs (old: {
      pname = "myelin-test-modules";
      postPatch = (old.postPatch or "") + ''
        cp -r ${dir}/. shell/
        chmod -R u+w shell
      '';
    });
  # The core alone: no module folders, an empty module list (tests/fixtures/core-only)
  coreOnly = withModules (myelin.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      rm -rf shell/modules shell/modulelist
    '';
  })) ../tests/fixtures/core-only;
  # An offscreen boot of a build, its IPC answers and log checked
  bootCheck =
    name: myelin: expect:
    import ./boot-check.nix ({ inherit pkgs name myelin; } // expect);
  # coreOnly's `island list` (tabs as "|"; the look panel has no section without modules) and IPC targets
  coreViews = "theme|Theme|look|on\nsettings|Settings|system|on";
  coreTargets = [
    "idle"
    "island"
    "lock"
    "settings"
  ];
  # The files the lint and format checks read: the repo without .claude/ and design/
  lintSrc = pkgs.lib.fileset.toSource {
    root = ../.;
    fileset = pkgs.lib.fileset.unions [
      ../CMakeLists.txt
      ../flake.nix
      ../nix
      ../packaging
      ../plugin
      ../ruff.toml
      ../shell
      ../tests
      ../tools
    ];
  };
in
{
  qmllint =
    pkgs.runCommand "myelin-qmllint" { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
      ''
        bash ${./qmllint.sh} ${../shell} \
          ${pkgs.quickshell}/lib/qt-6/qml \
          ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
          ${pluginQml}
        touch $out
      '';
  # ... and fails on layout in a view, naming the file and line: a spacing, a margin, a Layout size and a
  # size added to four views; and on a gap scale step read outside Theme
  qmllint-layout-bad = pkgs.testers.testBuildFailure' {
    drv = pkgs.runCommand "myelin-qmllint-layout-bad" { } ''
      cp -r ${../shell} shell
      chmod -R u+w shell
      sed -i '1a\    spacing: 4' "$(find shell -name RestView.qml)"
      sed -i '1a\    Layout.topMargin: 2' "$(find shell -name WifiList.qml)"
      sed -i '1a\    Layout.maximumWidth: 40' "$(find shell -name SettingsRow.qml)"
      sed -i '1a\    size: Theme.rowIconSize' "$(find shell -name EntryRow.qml)"
      sed -i '1a\    x: Theme.gapSmall' "$(find shell -name Menu.qml)"
      bash ${./qmllint.sh} shell
      touch $out
    '';
    expectedBuilderLogEntries = [
      "/RestView.qml:2: spacing: 4: layout in a view"
      "/WifiList.qml:2: Layout.topMargin: 2: layout in a view"
      "/SettingsRow.qml:2: Layout.maximumWidth: 40: layout in a view"
      "/EntryRow.qml:2: size: Theme.rowIconSize: layout in a view"
      "/Menu.qml:2: x: Theme.gapSmall: a step of the gap scale"
    ];
  };
  # Who imports whom in shell/ (tools/layers.py): each folder imports only the layers below it
  layers = pkgs.runCommand "myelin-layers" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    python3 -I ${../tools/layers.py} ${../shell}
    touch $out
  '';
  # ... and fails on a module importing another module, a piece importing a service and a folder outside
  # the island importing island/surfaces
  layers-bad = pkgs.testers.testBuildFailure' {
    drv = pkgs.runCommand "myelin-layers-bad" { nativeBuildInputs = [ pkgs.python3 ]; } ''
      cp -r ${../shell} shell
      chmod -R u+w shell
      mkdir -p shell/island/surfaces
      touch shell/island/surfaces/Probe.qml
      sed -i '1a\import qs.modules.sound' shell/modules/media/Main.qml
      sed -i '1a\import qs.services' "$(find shell -name Label.qml)"
      sed -i '1a\import qs.island.surfaces' "$(find shell -name LockScreen.qml)"
      python3 -I ${../tools/layers.py} shell
      touch $out
    '';
    expectedBuilderLogEntries = [
      "modules/media/Main.qml:2: modules imports modules; only modulelist/ imports a module"
      "/Label.qml:2: ui/widgets imports services; a piece in ui/ shows what it is given"
      "/LockScreen.qml:2: lock imports island/surfaces; only island/ and shell.qml import island/surfaces"
    ];
  };
  # The lock-only shell.qml of `nix run .#locktest`
  qmllint-locktest =
    pkgs.runCommand "myelin-qmllint-locktest"
      { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
      ''
        bash ${./qmllint.sh} ${packages.locktest.config} \
          ${pkgs.quickshell}/lib/qt-6/qml \
          ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
          ${pluginQml}
        touch $out
      '';
  # The gallery's config; a fixture missing a member the views use fails here
  qmllint-gallery =
    pkgs.runCommand "myelin-qmllint-gallery" { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
      ''
        bash ${./qmllint.sh} ${packages.gallery.config} \
          ${pkgs.quickshell}/lib/qt-6/qml \
          ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
          ${pluginQml}
        touch $out
      '';
  format = treefmt.check lintSrc;
  # Every shell script (*.sh or a sh first line) passes shellcheck at warning level; PKGBUILDs: aur-shellcheck
  shellcheck = pkgs.runCommand "myelin-shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
    cd ${lintSrc}
    files=$(find . -path ./packaging/aur -prune -o -type f -print | sort | while IFS= read -r f; do
      case $f in
        *.sh) echo "$f" ;;
        *) if head -n 1 "$f" | grep -qE '^#! *[^ ]*/(env +)?(ba|da)?sh( |$)'; then echo "$f"; fi ;;
      esac
    done)
    [ -n "$files" ] || { echo "no shell scripts found" >&2; exit 1; }
    shellcheck -S warning $files
    touch $out
  '';
  # Every Python file (*.py or a python first line) passes ruff check
  ruff = pkgs.runCommand "myelin-ruff" { nativeBuildInputs = [ pkgs.ruff ]; } ''
    cd ${lintSrc}
    files=$(find . -type f | sort | while IFS= read -r f; do
      case $f in
        *.py) echo "$f" ;;
        *) if head -n 1 "$f" | grep -qE '^#!.*python'; then echo "$f"; fi ;;
      esac
    done)
    [ -n "$files" ] || { echo "no Python files found" >&2; exit 1; }
    ruff check --no-cache $files
    touch $out
  '';
  gallery-scenarios =
    pkgs.runCommand "myelin-gallery-scenarios" { nativeBuildInputs = [ pkgs.python3 ]; }
      ''
        python3 ${../tools/gallery/expand.py} --check ${../tools/gallery/scenarios.json} \
          ${../tools/gallery/coverage.json}
        touch $out
      '';
  # shell/icons/*.svg and LUCIDE-LICENSE are the pinned Lucide version's (nix/icons.nix), and every icon is
  # named as a quoted string somewhere in shell/
  icons-current =
    let
      lucide = packages.update-icons;
    in
    pkgs.runCommand "myelin-icons-current" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
      for file in ${../shell/icons}/*.svg; do
        name=$(basename "$file" .svg)
        if [ ! -e "${lucide.src}/icons/$name.svg" ]; then
          echo "shell/icons/$name.svg: Lucide ${lucide.version} has no icon $name" >&2
          exit 1
        fi
        if ! diff -u "${lucide.src}/icons/$name.svg" "$file"; then
          echo "shell/icons/$name.svg is not Lucide ${lucide.version}'s: run nix run .#update-icons" >&2
          exit 1
        fi
        if ! grep -rqF --include='*.qml' --include='*.js' "\"$name\"" ${../shell}; then
          echo "shell/icons/$name.svg: nothing in shell/ names it; git rm it" >&2
          exit 1
        fi
      done
      if ! diff -u ${lucide.src}/LICENSE ${../shell/icons/LUCIDE-LICENSE}; then
        echo "shell/icons/LUCIDE-LICENSE is not Lucide ${lucide.version}'s: run nix run .#update-icons" >&2
        exit 1
      fi
      touch $out
    '';
  # shell/modulelist/ is what tools/modulelist.py writes from the module manifests
  modulelist-current =
    pkgs.runCommand "myelin-modulelist-current" { nativeBuildInputs = [ pkgs.python3 ]; }
      ''
        python3 -I ${../tools/modulelist.py} --check ${../shell}
        touch $out
      '';
  # The core alone boots clean, with its views and IPC targets
  modules-none = bootCheck "myelin-modules-none" coreOnly {
    calls = [
      {
        call = [
          "island"
          "list"
        ];
        answer = coreViews;
      }
    ];
    targets = coreTargets;
  };
  # ... and with one module (tests/fixtures/modules-probe): its panel joins the views in its group's order,
  # its bar part joins its zone's default by order, its target answers its key's default
  modules-probe =
    bootCheck "myelin-modules-probe" (withModules coreOnly ../tests/fixtures/modules-probe)
      {
        calls = [
          {
            call = [
              "island"
              "list"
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
  # Every tool services/Tools.qml checks is one nix/package.nix names, so a Nix user sees no tool warning
  tools-listed =
    let
      p = myelin;
      known = builtins.attrNames p.tools ++ builtins.attrNames p.sessionTools ++ p.systemTools;
    in
    pkgs.runCommand "myelin-tools-listed" { } ''
      ids=$(sed -n 's/^ *id: "\([^"]*\)",$/\1/p' ${../shell/services/Tools.qml})
      [ -n "$ids" ] || { echo "shell/services/Tools.qml: no tools found" >&2; exit 1; }
      missing=0
      for id in $ids; do
        case " ${toString known} " in
          *" $id "*) ;;
          *)
            echo "shell/services/Tools.qml checks $id, which nix/package.nix doesn't name" >&2
            missing=1
            ;;
        esac
      done
      [ "$missing" = 0 ]
      touch $out
    '';
  # The installed shell holds no test-only file: no module's gallery/ stand-ins, no .qmlls.ini
  install-clean = pkgs.runCommand "myelin-install-clean" { } ''
    found=$(find ${myelin}/share/myelin -name gallery -o -name .qmlls.ini)
    if [ -n "$found" ]; then
      echo "$found" | sed 's|$|: installed; CMakeLists.txt installs shell/ without it|' >&2
      exit 1
    fi
    touch $out
  '';
  # The committed .SRCINFO files are what makepkg --printsrcinfo makes of their PKGBUILDs
  aur-srcinfo-current =
    pkgs.runCommand "myelin-aur-srcinfo-current" { nativeBuildInputs = [ pkgs.pacman ]; }
      ''
        stale=0
        for dir in ${../packaging/aur}/*/; do
          name=$(basename "$dir")
          mkdir "$name"
          cp "$dir/PKGBUILD" "$name/"
          (cd "$name" && MAKEPKG_CONF=${pkgs.pacman}/etc/makepkg.conf makepkg --printsrcinfo > .SRCINFO)
          if ! diff -u "$dir/.SRCINFO" "$name/.SRCINFO"; then
            echo "packaging/aur/$name/.SRCINFO is stale: run makepkg --printsrcinfo > .SRCINFO there" >&2
            stale=1
          fi
        done
        [ "$stale" = 0 ]
        touch $out
      '';
  # The PKGBUILDs as bash; SC2034/SC2154 off: makepkg reads and sets those variables
  aur-shellcheck =
    pkgs.runCommand "myelin-aur-shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; }
      ''
        shellcheck -s bash -e SC2034,SC2154 ${../packaging/aur}/*/PKGBUILD
        touch $out
      '';
  # VERSION matches aur/myelin's pkgver (myelin-git's comes from pkgver())
  release-versions = pkgs.runCommand "myelin-release-versions" { } ''
    v=${pkgs.lib.fileContents ../VERSION}
    bad=0
    say() { echo "$1" >&2; bad=1; }
    got=$(sed -n 's/^pkgver=//p' ${../packaging/aur/myelin/PKGBUILD})
    [ "$got" = "$v" ] || say "aur/myelin/PKGBUILD: pkgver $got, VERSION $v"
    [ "$bad" = 0 ]
    touch $out
  '';
  # The settings check passes a good file through
  settings-good = checkSettings {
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
      source = "custom";
      accent = "#9141ac";
      scheme = "scheme-vibrant";
      contrast = 0.5;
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
  # A file naming views and bar parts this myelin doesn't have passes: the names are only printed
  settings-ids = checkSettings {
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
  # A module's keys join the check (tests/fixtures/settings-modules); its other files stay out
  settings-modules = checkSettingsOf (withModules coreOnly ../tests/fixtures/settings-modules) {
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
  # ... and modules whose keys break the rules fail it, naming each (tests/fixtures/settings-modules-bad)
  settings-modules-bad = pkgs.testers.testBuildFailure' {
    drv = checkSettingsOf (withModules coreOnly ../tests/fixtures/settings-modules-bad) {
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
  # A removed module: its panel in an id list only warns, its own keys are unknown keys (a problem)
  settings-removed-module = pkgs.testers.testBuildFailure' {
    drv = checkSettingsOf coreOnly {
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
      ''unknown name "probe" in dock.sections, left out (known: theme, settings)''
      "programs.myelin.settings has problems:"
      "unknown key probe"
    ];
  };
  # ... and fails a bad one, naming each problem
  settings-bad = pkgs.testers.testBuildFailure' {
    drv = checkSettings {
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
      theme.accent = "red";
      theme.scheme = "smart";
      theme.contrast = -1;
      theme.mode = "dim";
      theme.labels = "small";
      peek.fullscreen = "loud";
      launcher.frecency = 0;
      island.minHeight = -1;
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
      ''theme.source should be one of "gnome", "wallpaper", "custom", not "palette"''
      ''theme.accent should look like #rrggbb, not "red"''
      ''theme.scheme should be one of "scheme-tonal-spot", "scheme-content", "scheme-expressive", "scheme-fidelity", "scheme-fruit-salad", "scheme-monochrome", "scheme-neutral", "scheme-rainbow", "scheme-vibrant", not "smart"''
      "theme.contrast should be at least 0, not -1"
      ''theme.mode should be one of "auto", "dark", "light", not "dim"''
      ''theme.labels should be one of "heading", "caps", not "small"''
      ''peek.fullscreen should be one of "quiet", "all", "none", not "loud"''
      "launcher.frecency should be at least 1, not 0"
      "island.minHeight should be at least 0, not -1"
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
  # The settings suite and tests/selftest in the build sandbox, over the package
  tests-settings =
    let
      src = pkgs.lib.fileset.toSource {
        root = ../.;
        fileset = pkgs.lib.fileset.unions [
          ../tests
          ../tools/settings-check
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
        P=${myelin} DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
          sh ${src}/tests/run.sh selftest settings
        touch $out
      '';
  # The lock suite's fail-closed phases in the build sandbox: nothing but the password unlocks, no lock()
  # or sleep in the leave delay lets it through, a lost lock is retaken, a PAM check that never answers
  # is given up without unlocking, no unlock over IPC, the password in no log, file or argv
  tests-lock =
    let
      src = pkgs.lib.fileset.toSource {
        root = ../.;
        fileset = pkgs.lib.fileset.unions [
          ../tests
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
        P=${myelin} DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
          PHASES="service giveup flow ipc" sh ${src}/tests/run.sh lock
        touch $out
      '';
  # The shared pieces' suites in the build sandbox, over the package
  tests-pieces =
    let
      src = pkgs.lib.fileset.toSource {
        root = ../.;
        fileset = pkgs.lib.fileset.unions [
          ../tests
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
        P=${myelin} DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
          sh ${src}/tests/run.sh controls patterns widgets
        touch $out
      '';
  # The views' suites in the build sandbox, over the gallery's offscreen config, and services-real (the
  # real services behind those fixtures, over fake tools)
  tests-views =
    let
      src = pkgs.lib.fileset.toSource {
        root = ../.;
        fileset = pkgs.lib.fileset.unions [
          ../tests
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
        P=${myelin} G=${packages.gallery.configOffscreen} \
          DBUS=${pkgs.dbus} NSSW=${pkgs.nss_wrapper} GLIB=${pkgs.glib.bin} TINI=${pkgs.tini} W=$TMPDIR/tests \
          XTOOLS=${
            pkgs.lib.makeBinPath [
              pkgs.niri
              pkgs.foot
              pkgs.lua
            ]
          } \
          sh ${src}/tests/run.sh frame menu view-find view-connect view-listen view-look view-system \
          view-options view-surfaces view-bar view-theme services-real
        touch $out
      '';
}
