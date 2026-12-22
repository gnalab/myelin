# Packaging

- `aur/myelin/`, `aur/myelin-git/`: the AUR packages.
- `obs/`: the Debian package for the Open Build Service, built with the build service's
  debtransform from the release tarball that `_service` downloads.

Every file here is written by hand. A dependency added or removed goes into both PKGBUILDs
(then `makepkg --printsrcinfo > .SRCINFO` in each folder), `obs/debian/control`, `nix/package.nix`
(and `shell/services/Tools.qml` when the shell runs it) and README's Dependencies. The flake
checks `aur-srcinfo-current`, `aur-shellcheck` and `debian-lint` fail when a `.SRCINFO` is stale
or a file doesn't parse.

Don't build the AUR packages in this folder: makepkg writes into it (and `pkgver()` rewrites
`myelin-git`'s `pkgver`). Build in a copy, e.g. the AUR clone.

`myelin-git`'s version is `<tag>.r<commits since>.g<hash>` from the newest `v*` tag; before the
first tag it is `0.r<commits>.g<hash>`, below every tagged version, so the first tag is an upgrade.

## A release

1. Write the new version to `VERSION`. In `aur/myelin/PKGBUILD` set `pkgver` and `pkgrel=1`; in
   `obs/` the version in `myelin.dsc` (`Version`, `DEBTRANSFORM-TAR`) and `_service` (the URL
   and file name), and a new `debian/changelog` entry (`dch -v <version>-1`). Commit.
2. Tag the commit `v<version>` and push the tag to the public repository (the homepage in the
   PKGBUILDs).
3. Download the release tarball (`<homepage>/archive/v<version>.tar.gz`), put its
   `sha256sum` first in `aur/myelin/PKGBUILD`'s `sha256sums`, run `makepkg --printsrcinfo >
   .SRCINFO` in `aur/myelin/` and commit.
4. AUR: copy `aur/myelin/PKGBUILD` and `.SRCINFO` into the clone of
   `ssh://aur@aur.archlinux.org/myelin.git`, commit and push. `myelin-git` needs a push only when
   its PKGBUILD changes.
5. Open Build Service: in the package's `osc` checkout, put `obs/_service`, `obs/myelin.dsc` and
   `debian.tar.gz` (`tar -C packaging/obs -czf debian.tar.gz debian`), then `osc addremove` and
   `osc commit`. The service downloads the release and the fonts on the server.

A fix of the packaging alone: raise `pkgrel` (AUR, then its `.SRCINFO`) or the Debian revision of
`debian/changelog`'s top entry (`<version>-2`) and `myelin.dsc`'s `Version`.

A new Adwaita fonts release: its version and `sha256sum` in both PKGBUILDs (`_fonts`,
`source`, `sha256sums`), `obs/_service`, `obs/debian/rules` (`FONTS_TARBALL`) and
`obs/debian/copyright`'s `Comment`.

## Open Build Service project

- Repositories: Debian and Ubuntu releases whose Quickshell is recent enough (README
  "Dependencies"); today Debian Testing and Unstable.
- The project config needs `Preinstall: tar` for Debian Testing and Unstable (debtransform runs
  tar in the build root).
