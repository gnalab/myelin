<!-- One change per pull request. The title is a conventional commit: feat(network): ..., fix(island): ... -->

**What and why**


**Checks**
- [ ] `nix flake check` passes
- [ ] The suites that cover it: `sh tests/run.sh <suite>...`
- [ ] Visual change: the gallery states it touches, before and after (`nix run .#gallery -- --only <names>`)
- [ ] Built from the shared pieces in `shell/ui/`; no sizes, gaps or colours of its own
- [ ] A new module: one folder under `shell/modules/`, `python3 tools/modulelist.py` run
