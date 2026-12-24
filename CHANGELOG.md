# Changelog

## 0.1.24 (2026-12-24)

### Changed inside

- Tree by layer, checked imports, repo docs
  - ui/: widgets, controls, patterns; island/surfaces/ and panels/
  - settings/: Settings.qml plus Schema.js (schema build and checks)
  - services/bus/, theme/ (GnomeTheme, Matugen, ThemeExport), lib/Match.js
  - modulelist/ generated from manifests (tools/modulelist.py --check)
  - tools/: layers, modulelist, gallery, locktest, settings-check
  - packaging: gallery stand-ins and .qmlls.ini not installed
  - ci: check on push and PR; release workflow on GitHub tags only
  - docs: CONTRIBUTING, SECURITY, architecture, design, CHANGELOG;
    issue forms, PR template, editorconfig, direnv; pictures in docs/images

## 0.1.16 (2026-12-24)

### Added

- Init myelin desktop shell
- **compositor:** Add compositor layer with niri and Hyprland
- **audio:** Read volume from PipeWire default sink
- **synth:** Drive bar synth from cava spectrum
- **power:** Make power state real
- **bluetooth:** Add own pairing agent as QML plugin
- **network:** Join hidden and Enterprise Wi-Fi via nmcli
- **island:** Add auto-close, outside click, Escape and peek
- **sound,media:** Add mute, outputs, app volume, seek, player choice
- **notifications:** Add notification server, NixOS module
- **nix:** Install notify-send with the NixOS module
- **island:** Hide over fullscreen windows, drop media peek
- **launcher:** Replace mock with real app launcher
- **clipboard:** Replace mock with cliphist history
- **launcher,peek:** Tab cycles modes, peek click rules
- **wallpaper:** Draw wallpaper, carousel picker
- **brightness:** Backlight, keyboard and DDC with peeks
- **lock:** Lock screen and idle, replace swaylock/swayidle
- **config:** Bar zones, states, dock, clock, tray, hover settings
- **gallery:** Nix run .#gallery renders every state for design
- **nix:** Settings options for NixOS and home-manager
- **theme:** Colour roles and Lucide icons
- **ui:** Shared controls and patterns, views use them
- **island:** V2 sizes, screen-relative surface, dock sections
- **island:** One outline with dock lip, panel frame and tab
- **island:** One outline with dock lip, panel frame and tab
- **island:** One outline with dock lip, panel frame and tab
- **island:** Motion v2 - kinds, content rise/slide, list settle
- **island:** Caption slot in the bar instead of tooltips
- **island:** Dock input - Ctrl+Tab, scroll, badges, media auto
- **bar:** Tray overflow, mono tint, battery click, workspace scroll
- **bar:** Keyboard layout chip, window counts, urgent pulse
- **bar:** Synth as stereo dots on the bar's bottom edge
- **theme:** Adwaita fonts, sentence-case headings, GNOME shadow
- **theme:** Island.scale, sizes as theme tokens
- **theme:** Colours from GNOME, live
- **peek:** One selector, priorities, while-open and fullscreen rules
- **peek:** New look, +n, summary, hover actions, cross-fade
- **peek:** Pairing peek with answers, output and layout peeks
- **launcher:** Ranking tiers, lit-letter ranges, frecency
- **launcher:** One-line rows, lit letters, modes by first char
- **launcher:** Keys, Recent commands, key help, failure peek
- **clipboard:** Kinds, 16 MiB images, clipboard.max, uri-list
- **clipboard:** Kind leads, expanding selection, trash confirm
- **clipboard:** Keys, Delete, follow pin, key help
- **clipboard:** Paste with Shift+Insert, stock cliphist
- **framework:** Module skeleton, dependency table, tool check
- **settings:** Module key slices, unknown ids dropped one by one
- **settings:** Core keys as Keys, README key docs generated
- **framework:** Module panels from registry, dock state on views
- **framework:** Module Main.qml loaded while module on
- **packaging:** CMake install, one launcher, user unit, fonts
- **packaging:** AUR myelin/myelin-git, Debian pkg for OBS
- **network:** Drop VPN and Server rows
- **modules:** Server and vpn as the first modules
- **network:** Bluetooth.enable, pairing peek class critical
- **network:** Wi-Fi | Bluetooth tabs, wired row, Wi-Fi rows per design
  - header: segmented tabs with icons, then only the shown radio's switch;
    tab gone without its device (no adapter / bluetooth.enable off, no Wi-Fi)
  - wired row above tabs: port lead, "Connected · 1 Gb/s" (linkSpeed,
    Format.bitrate), "No cable" dimmed, "Disconnected" kept, hairline
  - rows: second line only when it says something (Enterprise, Needs nmcli
    for 802.1X, WEP · unsupported, failures in Theme.bad: ItemRow.subtitleColor)
  - hover: Forget + Connect buttons; connected row's Forget + Disconnect
    only after a click
  - order held while the pointer is on the list, re-sort on leave
  - scanWanted = panel open (forms and Bluetooth tab keep scanning)
  - empty states: Wi-Fi is off / blocked + reason, Bluetooth off / blocked
  - "Other network" button shown without nmcli too; Search + Visible under
    the Bluetooth list
  - gallery: closed + pair-list-closed gone (a tab is always open); wired
    speed, wired-disconnected, hover-saved, hover-connected added
  - PairingSource header, README fullscreen para: bluetooth.enable named
- **network:** Inline join forms + connected details under the row
  - one row opens at a time, card under it (Theme.openRow fill reaching up
    behind the lit row); the form is one item outside the rows, so a scan
    that re-sorts or drops its network keeps text + focus (dropped row kept
    while open, order held while open)
  - key form under a new Personal network (Quickshell path, works without
    nmcli): "At least 8 characters" in warn while typing, refused key kept
    + selected, "Wrong password?" on the row; Join, busy hides Join and
    makes fields read-only, Cancel
  - 802.1X under its row, "Other network" at the list's end: Name (SSID),
    Security Open / WPA2/3 / 802.1X, CA certificate; domain + anonymous id
    behind More; Segmented where the design draws dropdowns; "nmcli not
    found" + Cancel only in forms that need nmcli
  - forms keep values while the panel is closed or Wi-Fi is off/blocked
    (empty state shows); failure while closed -> low notification
  - connected row: Address, Band + channel, Speed via nmcli
    (Network.details/readDetails), none without nmcli; Forget/Disconnect in
    the card; never the public address
  - Network: joinMissing split from joinProblem, keyHint/pskHint,
    securityText; fixture mirrors; Field boxed + selectAll
  - Wi-Fi list is a Flickable of all rows; rows out of view not drawn
    (software renderer draws Shapes past the clip)
  - gallery: details, details-no-nmcli, password-shown/busy/refused,
    enterprise-more added; join scenarios updated; coverage, world details
- **controls:** Slider to/tick/1% steps/keys, Chip, FocusRing
- **network:** Bluetooth tab per design
  - rows: type icon from BlueZ's device icon (Lucide mouse, smartphone,
    speaker, gamepad-2, laptop, tablet, camera, printer added; unknown ->
    Bluetooth glyph), lit + battery + green dot only when connected
  - hover: Forget + Connect, Forget + Disconnect when connected; nothing
    while busy; Cancel kept on a pairing row
  - Paired / Nearby sections, "Paired" label only while Nearby shows;
    Nearby rows show their type as second line
  - "Pair new device": discovery + visible for up to 60 s ("Searching…");
    a Visible switch pick meanwhile keeps visibility
  - gallery: hover, hover-connected, types (+scrolled), bluetooth-disabled
- **network:** Pairing prompts in place per design
  - prompt at the top of the Bluetooth tab, open-row shape (Bluetooth
    glyph + title row lit, card under it), the list pushed down; shown on
    the Bluetooth tab only (a request still switches to it)
  - titles: "<dev> wants to pair" (confirm, authorize), "Type on <dev>",
    "Code for <dev>", "<dev> wants to connect" + service name
  - codes in the mono font at 22 px (Theme.codeFontSize/codeSpacing),
    spaced in threes; typed digits lit, rest dimmed
  - PairingPeek.code() moved to PairKinds.code(), shared by peek + prompt
    (peek renders unchanged)
  - service names: PairKinds.services (A2DP, AVRCP, HSP/HFP, HID/HOGP, PAN,
    PBAP, MAP, OPP/FTP from BlueZ uuid.h); unknown UUID -> no line;
    Bluez.requestUuid exposes PairingAgent.uuid
  - Code field (boxed FormRow): passkey refuses typed non-digits, max 6;
    PIN keeps 1-16 printable ASCII (BlueZ legacy PIN, counts bytes)
  - gallery: pair-* updated, pair-service-unknown added
- **display:** Own Display panel, display.min floor
- **display:** Linked chip, ddc debounce, keys default focused
  - Linked chip on Other displays: first row leads, others keep offsets
    (held ends get them back); moving another row unlinks; keys follow it
  - DDC writes go out 250 ms after the last change, value reads … until
    the monitor answered
  - hot-plug rows fade 100 ms (rowMove token), Up/Down between rows and
    chip, Left/Right by display.step
  - brightness.keys default focused, PLAN Decided updated
  - Segmented: Left/Right + focus ring; LevelRow step and control
- **sound:** Output chip, app icons, boost, keys
- **media:** Current player by use/start stamps, media.ignore, media.players
- **media:** One card, footer chips, +n Players list
- **media:** Seek hover time, LIVE, can't dims, keys, art raise
- **sound:** Mic row, volume ipc, play on
- **wallpaper:** Wallpaper.fill, perScreen default on, setAll
- **wallpaper:** Strip picker, lazy thumbs, key help, preview on
- **wallpaper:** Screen control for more than one monitor
- **media:** Red LIVE tag, hold length through metadata drop-outs
- **media:** Art click focuses player window; smaller LIVE tag
- **media:** Title scrolls while cut; radio at its length shows LIVE
- **wallpaper:** Moving sets it, opens on all screens; portrait frames turned
- **notifications:** History rows and groups per design
- **notifications:** Selected entry, keys, peek click selects
- **notifications:** Moon for do not disturb, dnd.duration
- **network:** Lists 3.5 rows high, rows one height
- **network:** 802.1X optional fields shown, forms close with the panel
- **network:** Browse… picks the CA file with zenity
  - CaPicker: zenity --file-selection (portal env), picked path into the
    field, focus back; stopped whenever the panel stops showing or a
    pairing request comes; a late pick for a hidden field is dropped
  - panels lend the keyboard (IslandView/IslandBody.lendsKeyboard): island
    not drawn, empty mask, no keyboard, no catcher, no auto-close
  - Focus.island() before and after the pick
  - zenity: optional package dep (deps.json, Deps.qml, README, AUR, Debian)
- **sound:** App mute button beside its slider, always shown
- **display:** Keyboard light as steps up to display.keyboardSteps
- **bar:** Synth off with the media module
- **notifications:** Cards per app, DND row with step buttons
- **power:** Battery line, profile icons, Awake tile, six actions
- **notifications:** DND minus, mark on keys, even header padding
- **power:** Power.actions picks the tiles and their order
- **power:** Power.confirm hold|twice|off, keys
- **bar:** Mic glyph in the tray while an app records
- **battery:** Critical notice when a laptop battery runs low
- **lists:** Scroll ahead in keyboard-moved lists
- **modules:** Module bar parts
- **settings:** Overrides.json as the last layer
- **settings:** Write overrides (setOverride, reset, IPC)
- **controls:** Stepper; ItemRow mark and mono subtitle
- **settings:** Entries, issues, groups and steps for the page
- **settings:** The settings page
- **dock:** The settings gear between the bell and power
- **vpn:** VPN panel with a command source
- **vpn:** NetworkManager profiles
- **vpn:** Tailscale exit nodes
- **server:** Server panel with local and command sources
- **server:** Prometheus and node_exporter sources
- **server:** Glances and uptime kuma sources
- **idle:** Dim lifts in 150 ms
- **plugin:** Myelin.Keyboard caps lock
- **lock:** Prompt, caps, success states
- **lock:** Lock.input, font units
- **lock:** GDM field and ring glyph
- **lock:** Leave motion, island to rest
- **idle:** Countdown peek with the hole
- **lock:** Give up on a stuck password check
- **icons:** Text, app-window, panel-top, arrow-left, folder-open
- **theme:** Sys2Scales values
  - heights: chipHeight, iconButtonSize -> controlHeight 22; keyRowHeight
    -> headerHeight 24; fieldHeight, mutedRowHeight -> rowHeight 34;
    groupHeaderHeight from controlHeight; switchHeight -> pillHeight
  - corners: peekPictureRadius -> smallRadius 4; fieldRadius, segmentRadius
    -> controlRadius 6; segmentTrackRadius = segment + inset; previewRadius,
    pictureRadius -> rowRadius 10; trackRadius half the track (a pill)
  - gaps: segmentInset, liveTagPaddingY 3 -> 2; buttonIconGap 5 -> 4;
    liveTagPadding 5 -> 6; sectionGapBelow 6 -> 2; sectionGapAbove,
    panelGap, mutedGap -> sectionLabelGap 8; gapWide (unread) goes; the
    named spaces on the ramp point at its steps
  - fills: four strengths (alphaFaint .06, alphaSoft .08, alphaMedium .12,
    alphaStrong .15): fillSubtle .05, fill .07, border .09, track .10,
    openRow .10, separatorHairline .14 move to them
  - icons: iconSmall 12 and iconMedium 14 written, not from the button;
    buttonIconSize 11 -> iconSmall; trayIconSize, tileIconSize 15 -> iconSize
  - new: menuRowHeight 30; msStep 10, msStepLong 100 from msStepLongFrom 1000
- **controls:** S2a controls to the v2.2 sets
  - NumberField (new): a value that takes typing; Enter clamps and snaps,
    Esc or focus loss reverts, type(text) for tests
  - Stepper: quiet IconButtons around a NumberField; held, 400 ms, every
    100 ms, ten at a time from 2 s (counted repeats)
  - IconButton: quiet at rest, kind plain/active/danger, confirm Button
    made only with confirm
  - Chip: control height, chevron + opened(), menuOpen lit
  - Segmented: size row/form, tabs, fits hook for the A12 fallback
  - Slider: steps with ticks that snap, length main/list
  - Field: search line on the row grid, backTo as a quiet back button,
    boxed at formHeight, browse
  - Button size form; HoverFill pressed level; Track a pill on track
  - tests/controls: pieces and hold phases, 38 mutations
- **patterns:** Menu, ScrollBox, Box, Divider, FoldRow, panel header/footer, Missing
- **pieces:** Text fits, row hover rule, section and empty layout
- **theme:** S2 token requests
- **island:** Panels with a header, one scrolling body and a footer
- **registry:** A panel modules add sections to
- **island:** Menus as their own island surface
- **island:** Key help as a page of the panel
- **listen:** Sound and media on the v2.2 pieces
- **listen:** Type a level's value
- **find:** Launcher and clipboard to the Find board
  - launcher: back button (Field backTo), action rows without a lead,
    Divider over Apps under a calculation, body gaps from Dividers only,
    "No apps found" with its reason
  - clipboard: HoverSelect (pointer move selects, keeps the key), actions
    on the selected row, text glyph lead, thumbnail in the lead column,
    open image keeps its first line, large preview corners, Divider
    between Pinned and History, new EmptyState wordings; no leadSlot
  - gallery: chip-hover on the back button, hover scenes move, new
    clipboard/open-image-confirm-clear and launcher/hover-chevron
  - tests/view-find: pointer, empty, escape, back, divider, lead, open;
    22 mutations
- **connect:** Network, vpn, server on the Connect board
- **pieces:** S4 piece round
- **look:** Display and wallpaper as sections of the Look panel
  - WallpaperSection (pinned lead), KeyboardSection, DisplaySection replace
    WallpaperView and DisplayView; Module.qml sections at orders 10/20/30
  - per-display link button replaces the Linked chip (Links.js shared with
    the gallery fixture); keyboard steps as ticks; screen Chip + Menu;
    caption line; Missing with the path given way in the middle; typing
  - peeks open look; gallery view() reaches look.<section>; scenarios and
    coverage moved to look, new look/* scenes
  - tests/view-look; fixtures moved off the real sections' orders
- **system:** Notifications, power, settings on the System board
- **lock:** Lock in screen units, one face, outline hole (S5)
- **island:** Bar keeps zone gap, tray menu in island Menu, wrapping peek actions
  - bar: tray folds first, then clock elides; barGroupGap kept; caption value whole
  - workspace caption: name carries workspace name, value the windows
  - dock: press shade over the disc
  - peeks: status label drops first (textFit/valueFit), long actions wrap under text
  - tray: TrayMenu via QsMenuOpener, submenus, one triggered per pick; align end in list
  - gallery: bar/dock-pressed, peek/over-fullscreen-critical, tray/menu; fixture calls
  - tests: view-bar suite (37 mutations) in tests-views
- **settings:** Advanced row, needs, shown units
- **theme:** Cut the palette, theme.source and the classic look
  - Theme: one colour set, Adwaita's shadow constants
  - Settings page: no palette row; rows carry one key
  - dconf dependency wording (deps.json, Deps.qml, PKGBUILDs, .SRCINFO)
  - tests/settings: colour cases on wallpaper.color, one per format; cut-keys
    case; tests/services: gn-off/gn-toggle/gn-stale gone
  - gallery: classic look, settings/palette, sound/look-classic gone;
    shell.qml literals in place of palette reads
  - README key docs, colour roles table, "Colours from GNOME"
- **notifications:** Cut notifications.dedupeWindow, 3 s fixed
- **island:** Island.minHeight, the smallest panel
- **settings:** Launcher.hide, sound.hide, wallpaper.pick
  - launcher.hide: desktop ids the launcher never lists (any case); Apps
    rebuilds when it changes
  - sound.hide: outputs left out of the output Menu and Play on, by node
    name or shown name; the one in use stays (Sinks.shown)
  - wallpaper.pick "move" | "preview" | "enter" replaces wallpaper.confirm
    and wallpaper.preview (both unknown now)
  - tests: view-find hide, view-listen hide, view-look pick (wallpaper
    fixture records sets and previews); cut-keys grows
- **settings:** Drop launcher.rows, vpn.rows, network.rows, network.rowsFixed
- **launcher:** Launcher.terminal is a shell command line
- **views:** Key help in sound, media, vpn, tray and server
- **vpn:** The password box is temporary and shows its field
- **clipboard:** Only a key or a click opens a row
- **ipc:** One naming scheme for the IPC targets and functions
    island mode               -> island get
    island views              -> island list
    lock isLocked             -> lock get
    idle get                  (new: whether keep awake holds)
    settings changes          -> settings list
    volume up/down/set        -> sound up/down/set
    volume mute               -> sound toggle
    brightness up/down/set/get -> display up/down/set/get
    brightness kbdUp          -> display keyboardUp
    brightness kbdDown        -> display keyboardDown
    notifications dnd         -> notifications toggle
    notifications dndStatus   -> notifications get
    notifications dndOn       -> notifications on
    notifications dndOff      -> notifications off
    notifications dismissLatest -> notifications dismiss
    notifications invokeLatest  -> notifications invoke
    notifications open        removed (island open notifications)
    bluetooth accept          -> network acceptPairing
    bluetooth reject          -> network rejectPairing
    bluetooth submit          -> network submitPairing
- **island:** Hide the notch from a keybind
- **theme:** Material You colours from matugen
- **gallery:** Material You scenes from fixture schemes
- **controls:** Greyed segments in Segmented
- **theme:** Theme panel next to Look
- **theme:** Export the island's colours to apps
- **theme:** Export section in the Theme panel
- **settings:** Theme.export keys under Advanced
- **lock:** Size from screen height / 84 times lock.scale
- **display:** Backlight levels span its floor to max
- **ui:** Uniform layout from shared pieces (pass 3)
  - rows: one ItemRow with end slot, two-line entries, Section spaces rows
  - header: two rows with status, no line over empty body, 9 px over line
  - bar: one part gap, BarPart owns hit area; dock glyphs, VRule, Badge
  - peek: one sheet holding a row; pairing answers are form buttons
  - lock: text roles in one unit, clock scaled to prompt; first key at
    rest only shows the prompt
  - server, vpn, theme, settings, network, display rebuilt on shared rows
  - lib: Place.js, LockUnit.js, Ancestor.js; Brightness LevelStep.js
  - lint: layout check incl. Layout sizes, size:, gap scale outside Theme
  - tests: old mutation gaps closed, theme export race fixed

### Fixed

- **outputs:** Rebuild island when main output changes
- **media:** Peek tracks only when player isn't focused
- **island:** Return focus to previous output on close
- **lock:** Locktest and console recovery reach the shell
- **brightness:** Re-read DDC after the open morph, one monitor at a time
- **bar:** Tray tint in the accent colour, really coloured
- **bar:** Synth dots at the design's brightness
- **bar:** Fades on the first silent frame
- **packaging:** Restage shell on removed or renamed files
- **packaging:** -git pkgver below first tag, one srcinfo cmd
- **lib:** Supervised end decides nothing after a handler's restart()
- **clipboard:** Password offer landing mid-paste cleared from PRIMARY
- **wallpaper:** Wallpapers idle while module off
  - state file prepared and read only once the module is on; timed
    rotation and login pick gated on Settings.moduleOn("wallpaper")
  - README: module off leaves picks alone; removing a module drops its
    unused deps.json entries (update-deps, update-packaging)
- **modules:** IPC refusal gives the current reason
- **controls:** Chip ignores auto-repeat of Enter/Space
- **network:** Nmcli join survives connect, out-of-range key form, refocus
  - 802.1X/hidden form: NM reports connected before the modify step ends;
    closeRow() cancelled the join and deleted its profile. nmcli forms now
    close on joinFinished only.
  - key form whose network a scan dropped: Join dimmed, "Out of range" hint
    (submit passed null before).
  - form shown again (Wi-Fi back on, tab picked again) gets the focus back,
    also after another field (pairing code) took it.
- **network:** Visible outlasts a running search, one BT state table
  - Visible on before "Pair new device": its 3 min timer fired mid-search
    and hid the machine while "Searching…" ran; now the search's end
    turns it off
  - busy()/stateText() rules moved to BtState.js; real Bluez and the
    gallery fixture only map their device into its flags
  - comments: Nearby = devices not paired that BlueZ knows
- **network:** Visible through BlueZ timeout mid-search, open shows request tab
  - BlueZ's DiscoverableTimeout (180 s default) hid the machine during a
    search started late in a Visible period; while a search runs on the
    shell's visibility, a drop is turned back on (adapter left untouched
    if the shell dies)
  - opening the panel with a pairing request open selects the Bluetooth
    tab (peek click, reopen; a passkey/PIN prompt could hide on Wi-Fi)
- **display:** Linked shift from lead's reachable level, fading last row
  - lead(): shift clamps to the lead's own range (floor..100), a held lead
    re-anchors before it leads, so a step never moves others backwards
  - last other display fading out keeps list and label (live row count,
    height from the rows)
  - Outputs.onOutputOrFirst shared by Brightness and DisplayView
- **sound:** Apps list keeps Up/Down, sound.max rule once
- **media:** Players list closes when nothing is behind +n
- **sound:** Play on by serial, mic row skips meters
- **wallpaper:** Frames fit panel max height, WheelSteps shared
- **levelrow:** Hidden row skips title share, no layout loop
- **media:** Hide playerctld proxy, control real player
- **icon:** Draw through svg, translucent stroke blends once
- **media:** Hold a dropped length for the whole track; stream ends when back inside
- **icon:** Percent-encode svg data url, drop deprecated Qt.btoa
- **settings:** No write of the text overrides.json holds
- **vpn,server:** Review fixes
- **side:** Hover, click, scroll; no binding loop
- **lock,idle:** Review fixes
  - sleep, lost lock: cancel a waiting unlock (woke up unlocked)
  - countdown peek holds until the dim lifts
  - one Shake, one hit-area size, initial computed once
  - docs: lock scales, countdown is a status peek
- **settings:** Review fixes
  - Stepper and value text: unit after a space, "%" glued
    (Format.unitText); one stepping function (Steps.stepped)
  - peek.fullscreenWait steps by 30 s (integer); server.background by
    10 s; docs check: every number key has integer or step
  - settings.overrides false: dot and Reset from what overrides.json
    holds; broken overrides.json: the reason (not JSON, not an object,
    permission denied, not a file) in the lock line and refusals
  - row unit/step on the row; one path walk (valueIn) in holdsIn and
    withoutFileOnly; Esc help per escape rule; launcher.escape doc
- **gallery:** One coverage check, docs point to the source
- **gallery:** Coverage names the hover bug, not a report
- **gallery:** Coverage rows under their view, claims match the renders
- **tests:** Stop kills the shell, failed phases fail, review fixes
  - inhome execs, called only in a subshell: $! is quickshell, stop ends it
  - summary and run.sh fail on processes left running with the work folder
  - job/track/bgwait: a background phase that exits non-zero is a FAIL
  - qmllog fails a log without the test's own asserts
  - launcher copy rewritten every run; fakes copied per run, python
    shebangs set to the run's python3, copies out of the store writable
  - fake links committed as links
  - one env block and fail regex for boot-check and tests
    (nix/boot-check/shellenv.sh)
  - secret_check fails on a missing path or a grep error
  - packages.tests: git, findutils, coreutils, procps; no inotify-tools
  - selftest suite: stop, Runner, jobs, secrets, fakes, PAM and a private
    D-Bus in the build sandbox; in checks.tests-settings
- **settings:** Re-read once after a change settles
- **tests:** Pam other service, review fixes
- **tests:** Cap concurrent shells
- **tests:** Catch the missing settings re-read without load
- **lock:** A reset or sleep ends a running check
- **tests:** One counted edit, slot.py fails fast
- **tests:** Re-anchor lock-sleep-no-cancel on code
- **tests:** Reap orphans
- **lock:** Keep trying when the lock is lost
- **tests:** Changed mutations from a chosen base
- **island:** S3 review fixes
- **island:** Menu review fixes
- **connect:** Cancel ends the attempt; no backend output in logs
- **gallery:** Dock scenes name the look panel
- **look:** Peeks open look on their section
- **notifications:** DND and action folds use the island menu
- **power:** Low battery line red, charging glyph green
- **bar:** Tray menus don't take over; clock part sizes to its elided width
  - TrayMenu drops its wish when another menu opens: late entries no
    longer replace that menu. Gallery tray fixture: menusPending/feedMenus.
  - BarPart.naturalWidth; Zone.naturalWidth/roomAt: folding and the side
    budget count natural widths, the clock part takes its elided width, so
    [clock, tray] in the centre keeps barGroupGap at 853.
  - view-bar: late-entries and narrow centre-tray steps, three mutations.
- **controls:** Tab skips a shown number; the focus ring comes back
- **account:** Full name through getent passwd
- **controls:** Read the focus reason through T.Control
- Review findings on the standards round
  - release-versions checks only aur/myelin's pkgver (myelin-git's comes
    from its pkgver())
  - an answer that still divides by zero (2*(1/0) -> 2 / 0) is no result
  - the gallery's Calculator takes its missing text from Exit.notFound
  - README's suite list: no Keyboard phase; Account and Calculator in
    services-real
- **controls:** Press outside a typing NumberField ends typing
- **media:** Defer keep() to break holding binding loop
- **launcher,patterns:** Catch =/$ before field shows it; wheel scroll selects row under pointer
- **patterns:** One highlight in pointer-following lists, no selection fade
- **network:** Boxes open below at panel max, rows above stay put
- **network:** Empty state and its room stay while a box opens below
- **nix:** Settings-good fixture without removed launcher.rows
- **patterns:** Hover pick after a scroll counted the scroll twice
- **theme:** Empty list as tall as two rows; drop hover trace
- **wheel:** Slider follows natural scrolling; peek on WheelSteps
- **synth:** Log curve and lower cava sensitivity, so loud music pins the top less
- **vpn:** Opening the panel keeps a password field's focus
- **notifications:** A history file that isn't one keeps its images
- **theme:** Stale matugen result tested, source doc names the kept scheme
- **theme:** Panel auto-closes, hex field commits on a move
- **settings:** Theme.scheme among the Look rows
- **theme:** Export reruns matugen until a run succeeds
- **theme:** Hyprland line tolerates a missing export file
- **media:** LIVE only while a titled track plays
- **patterns:** Empty list as tall as two of its own rows
- **display:** DDC row shows its level, no waiting mark
- **patterns:** ScrollBox settle re-lays its column first
- **patterns:** FormRow line ends at its items
- **patterns:** ButtonLine and FormActions keep their items together

### Faster

- **display:** DDC follows a drag, skips ddcutil's per-run checks

### Changed inside

- **island:** One view registry drives states, dock, settings
- **island:** Focus handling into island/Focus.qml
- **lib:** Format, Markup, Log singletons in shell/lib
- **lib:** Paths and StateFile, launcher state through them
- **lib:** Job and Supervised; Spectrum, GnomeTheme on them
- **island:** Peek sources, pairing peek off core
- **island:** Bus providers, level/status peeks from PeekSpecs
  - services/Bus: typed WallpaperSource/MediaSource providers; Idle and
    LockContent read Bus only (lock without provider: ground alone)
  - WallpaperProvider/MediaProvider in shell.qml next to their IPC
    handlers; gallery and locktest shells get the wallpaper one
  - PeekSpec.present: event facts -> look { icon, value, muted, text };
    PeekKinds.core holds volume/brightness/keyboard/output/layout
  - levelPeeks, targets, rank, fullscreen class derived from the specs;
    Peeks.statusPeeks and PeekView per-kind code gone; Peeks warns once
    on an icon name Icons lacks
  - Peeks.level: peek.hold.level fallback for kinds without an old key
  - gallery patch.py finds clip-swap files by name
- **checks:** Core lists read from shell/, move hotspots out
  - nix/core.nix reads core views, ids, states, IPC targets from shell/;
    flake drops coreViews/coreTargets/statesV1 literals and "known:" list
  - boot check: no windowFiles count; offscreen.py fails on any PanelWindow
    left outside comments, or none swapped
  - modules-bad: core-id example tray, probe4 targets notifications/island
  - checkPeekTargets: module peek opening an absent panel stays silent
  - island.states doc generic; look fields only in PeekSpec.present,
    provider recipe only in Bus, Peeks header generic
- **media:** Media as a module
  - shell/modules/media: Media, MediaView, MediaProvider, Main.qml (media
    IPC + Bus provider, live only while media.enable), gallery fixture
  - media.enable declared (true), doc from design minus the synth
  - core loses Views entry, IslandBody static view, shell.qml IPC/provider
  - dock.media, bar.synth, idle.inhibitWhenPlaying stay core
  - README/PLAN: media target and idle hold only while module on
- **wallpaper:** Wallpaper as a module
  - shell/modules/wallpaper: Wallpapers, WallpaperWindow, WallpaperView,
    WallpaperProvider; Main.qml holds the per-screen windows, the Bus
    provider and the `wallpaper` IPC target
  - manifest owns wallpaper.* keys: enable declared (true, design wording),
    wallpaper.dir rename moved too; lock.background stays core
  - core drops the view entry, IslandBody instance, shell.qml wiring, keys
  - gallery fixture registers its own provider; gallery and locktest shells
    name no module (locktest lock shows the ground colour)
  - module off (enable false, or island.states without it): no drawing,
    picker or IPC; lock's wallpaper background shows the ground colour
  - README/PLAN paths and notes; generated files and key docs regenerated
- **sound,display:** Sound and display as modules
  - modules/display: Brightness, brightness IPC in Main.qml, display.*
    and brightness.* keys (old names kept), brightness/keyboard peeks,
    display.enable declared, deps ddcutil
  - modules/sound: Audio, SoundView, Audio peeks in Main.qml,
    volume/output peeks, sound.enable declared, needs display
  - SoundView touches Brightness only while display is on; Brightness
    scans, detects and polls only while live
  - core loses sound view entry, IslandBody SoundView, PeekKinds
    volume/brightness/keyboard/output, CoreSettings keys, shell.qml wiring
  - gallery fixtures in the modules' gallery/; README key docs
    regenerated, dock.sections and open-states docs name no core/module split
- **sound:** One displayOn guard in SoundView, dock doc wording
  - SoundView: displayOn property feeds every Brightness guard
  - dock.sections doc: each view in its group at its order
- **modules:** Panel views exist only while module on
  - gen.py writes each module view in Panels.qml as
    Repeater { model: Settings.moduleOn("<m>") ? 1 : 0 }; module off at
    start never creates the services its view reads (Audio, Wallpapers...)
  - IslandBody warns "has no view" only for enabled entries
  - Wallpapers: drop the create-while-off deferral (dead now)
  - modules-allow checks each view's gate names its module
  - PLAN/README: off at start never created; off at run time keeps
    created singletons tracking until restart
- **display:** One output-name rule, dock docs name display
- **peek:** Notification + summary as PeekContent, NotifySink on Bus
- **panels:** RowFocus shared by sound and display keys
- **peek:** Notifications as PeekSource, turn-based pick
- **peek:** One specRank lookup, turn() doc names fullscreen hold
- **notifications:** Notifications as a module
  - shell/modules/notifications: Notifications, NotificationEntry,
    NotificationStore, NotificationsView, NotificationSource,
    NotificationPeek, SummaryPeek, NotificationPeeks; Main.qml holds the
    source, the launch-failure hook, Bus's NotifySink, `notifications` IPC
  - manifest owns notifications.* keys (enable declared), the panel, the
    notification + summary PeekSpecs, deps xdg-utils + findutils; peek.*
    keys and NotificationIcon stay core
  - NotificationServer in a LazyLoader on the module: off at start the
    name is never taken; off at run time Quickshell keeps the name until a
    restart (per-process server), notifications meanwhile dropped
  - off (enable false, or v1 island.states without it): no server, source,
    peeks, view, IPC, launch or Wi-Fi join notifications
  - NixOS module: D-Bus activation only unless notifications.enable false
  - gallery: fixture in the module's gallery/, peek step data through
    Fixture.peekData, patch.py finds notification files by module
  - modules-bad probe4 drops its notifications handler; README/PLAN;
    generated files and key docs regenerated
- **network:** Join rules once in JoinRules.js; docs catch up
- **power:** Power as a module
  - shell/modules/power: Power (actions, profiles), PowerView, manifest
    (power.enable, panel system/20, deps systemd), gallery fixture
  - battery stays core: services/Battery.qml, read by the bar's part
  - off (enable false, or v1 island.states without it): no panel, no dock
    icon, no power-profiles check; bar battery stays
  - Views/IslandBody lose power; settings-removed-module names launcher
  - README/PLAN; generated files and key docs regenerated
- **island:** ListPanel and ListBox shared by launcher and clipboard
- **launcher:** The launcher as a module
- **clipboard:** The clipboard as a module
- **bar:** Bar split into parts
- **tray:** The tray as a module
- **settings:** Old keys and island.states removed
- **settings:** Keys cut and renamed to the design's names
- **lib:** Job input and environment, Nmcli helpers, Paths.expand
- **compositor:** StepWorkspace shared
- **theme:** Token names and label roles
  - small + inkMuted: Field note, EmptyState reason, ItemRow detail,
    SettingsRow count and value, SettingsView lock notice, Notifications
    count and muted row, Server service state, Sound battery, Wallpaper count
  - small + a colour by state: Button, Chip text and detail, Segmented, Tile,
    BatteryPart, LayoutPart, PeekView title, LockField layout, Network form
    label and form hint, Server state, Vpn note and row detail, ItemRow
    subtitle, TitleBlock subtitle
  - small + ink: KeyHelp text, LevelRow title
  - tiny: PeekView line (inkDim), Pill, SeekBar bubble, Media LIVE tag
  - exceptions: DockItem badge, lock clock, date, ring sizes, pairing code
    (codeFontSize), Section caps, TitleBlock title, Media title
    (ScrollingLabel), LockAvatar initial
  - not a Label: Field input, Font/TextMetrics in KeyHelp, LevelRow,
    TrayPart, LockContent
- **settings:** One read path, renamed keys
  - launcher.escape -> island.escape, read once by ListPanel
  - peek.notifications, collapse, click, whileOpen, fullscreenWait ->
    notifications.peek, collapse, peekClick, whileOpen, fullscreenWait
  - bar.tray.tint, max -> tray.tint, max
  - dock.media -> media.dock; media.ignore -> media.hide
- **settings:** Modules read Settings.values too
  - the 17 Settings.valueAt reads left in shell/modules (gallery fixtures
    included) read Settings.values.<m>.<key>; their `?? default` guards go:
    a module's keys are in the schema whenever its code is, and no module
    reads another module's keys
  - Sinks.js takes the values (sound.max, sound.step, sound.mic) instead of
    Settings; Audio and the gallery's Audio pass them
  - nix/qmllint.sh fails on valueAt( in shell/modules and shell/island/views,
    SettingsView and SettingsRow excepted
  - PLAN, README and Settings.qml: a bar part's keys carry the module's
    prefix; the schema's bar.<part>.* ownership stays, unused by any module
    (the settings-modules probes test it)
- **patterns:** FormField and Choice override piece
- **island:** Shared panel on the new frame
- Nothing declared twice
- One action order for peek and history, plain tray labels, toShown on any value
  - History.js actionOrder/actionKind: default action first, then app order;
    primary is index 0. Peek and history rows share it (history rows gain
    "else first")
  - TrayMenu: QsMenuEntry.text already drops the mnemonic "_"; plain() gone
  - Settings.toShown(key, v: var) passes non-numbers through; rows call it
    instead of their own shown()
- One hide-list matcher (lib/Hide.js) for media, tray, sound, launcher
- Drop IslandState.menuOpen and dead checks
- **lock:** Drop the unused leave delay and its success state
- Inline Morph for the island's shape animations; one gallery ClippingRectangle swap
- One-shot commands through Job and Paths.prepare
  - Settings.mkdir: Settings must not use lib/ (the settings check loads
    it without lib/)
  - NotificationStore.prepare: two folders, Paths.prepare makes one
  - Network.step, CaPicker.chooser, Calculator.qalc: stopped mid-run
  - Network's stopper, addressReader, linkReader: a start while running
    is a no-op that Job would queue as a re-run
  - Paths.preparer, Launch.watcher, Clipboard.existsJob: per-call instances
  - Clipboard.wtype: its stderr is read line by line while it runs
  - Clipboard.watcher: Supervised keeps the last non-empty stderr line and
    restarts on its own rules; the warning text would change
- Pragma ComponentBehavior: Bound in every QML file, checked by lint
- **icons:** Lucide SVG files drawn by ColorImage
- **tests:** Find pieces by QML type, drop piece property
- **tests:** Suites via xargs -P, drop the shell slots
- **controls:** Switch on T.Switch, focus ring from visualFocus
- **controls:** Button family on Qt templates
- **controls:** Field and NumberField on T.TextField
- **controls:** Segmented on T.Control with a ButtonGroup
- **controls:** Stepper buttons repeat with Qt's autoRepeat
- **controls:** Slider on T.Slider, FocusRing on visualFocus only
- **patterns:** ScrollLane on a non-attached T.ScrollBar
- **patterns:** Menu on T.Menu, rows on T.MenuItem
- **modules:** Hand-written module lists replace gen.py
- **packaging:** Hand-written dependency lists replace deps.json
- **display:** Brightnessctl writes backlight and keyboard light
- **launcher:** Calculator through qalc only
- **lib:** State folder from Quickshell's StateDir pragma
- **lock:** Caps Lock from the keyboard LEDs
- **network:** BarsIcon names what it returns
- **modulelist:** A section's order only in its SectionSpec
- **shell:** Drop unused Pill.icon, LevelRow.titleInline, Section.first
- **modules:** Drop unused needsPassword, agentActive, broken flags
- **notifications:** One clickTarget and styledText
- **controls:** Drop Chip.opens
- **lib:** Exit.failText for missing, timeout and exit-code texts
- **tests:** Share gallery runner helpers and suite preamble
- **panel:** One sizing rule for the body's lists
- **network:** Wi-Fi and Bluetooth lists sized by the panel
- **lib:** One wording for a missing command, "<cmd> not found"
- **tools:** Look up commands with StandardPaths.findExecutable
- Durations on Quickshell's ElapsedTimer
- **lib:** File URLs, JSON reads and XDG folders in lib; HTML 4 entities
- **settings:** Folders and the private state folder from Paths
- **wallpaper:** State on StateFile, checks on Job, URLs from Paths
- **notifications:** Files on StateFile, cleanup on Job, folders from Paths
- **clipboard:** Watcher on Supervised, file check on Job
- **gnome:** Ask Tools for dconf
- **display,network:** One-shots on Job; join UUIDs from the kernel
- Drop dead code; tests read ListPanel.listBox
- **notifications:** Reveal through ScrollBox.revealBy
- **island:** IslandState.menuAt(item) for "its menu shows"
- **media:** PlayDisc on T.Button like every other button
- **patterns:** FoldHeader under Section and notification groups
- **gallery:** Fixtures use the real tray and sound rules
- **panel:** PanelView.innerMaxHeight for the wallpaper frames
- **island:** Key help glue declared once in PanelView
- **settings:** One shortening of a refusal for rows
- **theme:** Theme folder, wallpaper path, export key once
- **patterns:** LevelRow a row on T.Control padding
- **patterns:** Lists declare their row kind
- **patterns:** ItemRow draws its lead
- **patterns:** Form, FormActions and Note pieces
- **patterns:** Section owns its Divider, body has no gap
- **patterns:** EmptyState stands for its list
- **patterns:** ListBox animated; Display a ListBox
- **patterns:** Box standsFor gives the rest room
- **widgets:** AttentionDot for the tray's marks
- **patterns:** ButtonLine for lines of text buttons
- **media:** The transport is the panel's footer

### Documentation

- **lib:** State the lib import rule once, exactly
- Generic design references, tools point to Dependencies
- **media:** Idle hold needs the media module
- Regenerate key reference after the module moves
- **peek:** NotificationPeeks read by summary content and Peeks only
- **launch:** Failure notification needs the notifications module
- Wave 1 README and PLAN
- Wave 2 README and PLAN
- Bar fold order, tray menu, peek action wrap
- Settings page advanced row, needs and units; peek grows by its actions' line
  - README settings page: Advanced row, needs greying, off module shows only
    its switch, shown units (minutes, percents)
  - README suite lists name view-options
  - "never grows" clauses: a peek grows only by the line long actions take
    (README, PLAN, PeekView header)
- Dim darkness label, look and sizes in PLAN, lock scale in key docs
  - idle.dimOpacity label "Dim darkness"
  - PLAN Decided: the look is GNOME's only, panelMinHeight from
    island.minHeight, one Look item in the dock
  - island.scale and fonts.size docs: the lock screen keeps its own unit
- **settings:** Island.minHeight says the smallest panel keeps a small gap
- **readme:** MAX_SHELLS counts suites, -j mutations
- **lib:** StateFile names why it is no JsonAdapter
- **shell:** Comments say what the code does
- **registry:** Key docs
- **island,lock,services:** Comments say what the code does
- **island,lock,services:** One line where one line does
- **modules:** Comments say what the code does
- **modules:** Key docs drop README section pointers
- **modules:** Fewer comments, one line where one does
- **modules:** Comments say what the code does
- **modules:** Key docs
- **nix,packaging:** Comments say what the code does
- **tests:** Comments say what the code does
- Drop PLAN, requirements and packaging README
- **readme:** Rewrite short, for users
- Drop pointers to README sections that are gone
- **readme:** Leading-space commands; which tools the start check covers
- **modules:** Leading-space failure notice isn't saved; FileView watch only signals
- **readme:** Tagline, highlights, screenshot slot; trim feature list
- **readme:** Screenshots, short feature list, fold dependencies
- **readme:** Full-screen renders over a wallpaper, smaller in the page
- IPC names, fonts and format notes after the renames
- **tests:** Cut comments to what the code does
- **shell:** Cut comments to what the code does
- **nix:** Cut comments to what the code does
- **plugin,packaging:** Cut comments to what the code does
- Shorter key docs, gallery descs and option descriptions
- Restore facts the comment pass dropped or bent

