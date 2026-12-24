# README pictures

Gallery renders of a full screen (in a Wayland session, not `--offscreen`). `desktop.png` and `lock.png` are
the whole frame scaled down (1600 and 1280 px wide); the others are cut around the island by hand, 960 px
wide. Retake one after a visual change:

- `desktop.png`: `sound/context`, `nix run .#gallery -- --only sound/context`
- `launcher.png`: `launcher/context`, `nix run .#gallery -- --only launcher/context`
- `media.png`: `media/context`, `nix run .#gallery -- --only media/context`
- `clipboard.png`: `clipboard/context`, `nix run .#gallery -- --only clipboard/context`
- `notifications.png`: `notifications/context`, `nix run .#gallery -- --only notifications/context`
- `bar.png`: `bar/context`, `nix run .#gallery -- --only bar/context`
- `lock.png`: `lock/prompt`, `nix run .#gallery -- --only lock/prompt`
