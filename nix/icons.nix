{
  writeShellApplication,
  fetchzip,
  coreutils,
}:

# The island's icons: Lucide's SVGs, one per icon the shell draws, in shell/icons/ (the folder is the list).
# `nix run .#update-icons` copies them again from this version; `-- <name>...` adds icons by Lucide name;
# an unused icon goes with `git rm`. icons-current fails when a file differs from this version's.
let
  # A release at least two weeks old when picked (Lucide publishes every few days)
  version = "1.83.0";
  src = fetchzip {
    url = "https://registry.npmjs.org/lucide-static/-/lucide-static-${version}.tgz";
    hash = "sha256-rmf0Ujs3EMrB8BhTSz/kPWPUXfDgcIAYJQjclymeIF0=";
  };
in
writeShellApplication {
  name = "myelin-update-icons";
  passthru = { inherit src version; };
  runtimeInputs = [ coreutils ];
  text = ''
    if [ ! -e flake.nix ] || [ ! -d shell/icons ]; then
      echo "Run this in the myelin repo (it writes shell/icons/)." >&2
      exit 1
    fi
    shopt -s nullglob
    names=("$@")
    for file in shell/icons/*.svg; do
      names+=("$(basename "$file" .svg)")
    done
    for name in "''${names[@]}"; do
      if [ ! -e "${src}/icons/$name.svg" ]; then
        echo "Lucide ${version} has no icon named $name." >&2
        exit 1
      fi
    done
    for name in "''${names[@]}"; do
      install -m 644 "${src}/icons/$name.svg" "shell/icons/$name.svg"
    done
    install -m 644 ${src}/LICENSE shell/icons/LUCIDE-LICENSE
    echo "Wrote shell/icons/ (Lucide ${version})."
  '';
}
