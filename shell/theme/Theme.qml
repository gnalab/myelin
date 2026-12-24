pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.settings

import "Oklab.js" as Oklab

// Every colour, size and duration the views and controls use. Colours follow theme.source (GnomeTheme or
// Matugen) and theme.mode. Sizes: font units (multiples of `unit`, for text), logical px (radii times
// island.radius) and fractions of the output (limits only); px() applies island.scale to the first two;
// 1 px lines stay 1 px at any scale.
Singleton {
    id: theme

    // No role name starts with "on": QML reads a property on<Name> beside <name> as a signal handler and it
    // stays black. GNOME's color-scheme "default" and "prefer-light" are light; "prefer-dark" and unset dark.
    readonly property bool gnomeLight: GnomeTheme.colorScheme === "default" || GnomeTheme.colorScheme === "prefer-light"
    readonly property bool light: Settings.values.theme.mode === "auto" ? gnomeLight : Settings.values.theme.mode === "light"
    // GNOME's accent colours (accent_bg_color, libadwaita 1.10)
    readonly property var gnomeAccents: ({
            "blue": "#3584e4",
            "teal": "#2190a4",
            "green": "#3a944a",
            "yellow": "#c88800",
            "orange": "#ed5b00",
            "red": "#e62d42",
            "pink": "#d56199",
            "purple": "#9141ac",
            "slate": "#6f8396"
        })
    // Unset or unknown is blue
    readonly property string gnomeAccent: gnomeAccents[GnomeTheme.accentColor] ?? gnomeAccents.blue
    // libadwaita 1.10 per style: header bar (surface), secondary sidebar (ground), text, the ink alphas
    // (light: the least that keep 7:1 and 4.5:1 on both grounds) and the status fill bases
    readonly property var adwaita: light ? {
        surface: "#ffffff",
        ground: "#f3f3f5",
        text: Qt.rgba(0, 0, 6 / 255, 1),
        ink: 0.8,
        inkDim: 0.67,
        inkMuted: 0.55,
        success: "#2ec27e",
        warning: "#e5a50a",
        error: "#e01b24"
    } : {
        surface: "#2e2e32",
        ground: "#252529",
        text: Qt.rgba(1, 1, 1, 1),
        ink: 1,
        inkDim: 0.72,
        inkMuted: 0.55,
        success: "#26a269",
        warning: "#cd9309",
        error: "#c01c28"
    }

    // Each role's "#rrggbb" by name; null: GNOME's colours
    readonly property var material: Settings.values.theme.source !== "gnome" && Matugen.scheme ? Matugen.scheme[light ? "light" : "dark"] : null
    // Material You's grounds sit a step apart: container and surface on dark, lowest container and
    // container on light
    readonly property var roles: material ? {
        surface: light ? material.surface_container_lowest : material.surface_container,
        ground: light ? material.surface_container : material.surface,
        text: material.on_surface,
        ink: material.on_surface,
        inkDim: material.on_surface_variant,
        inkMuted: Qt.alpha(material.on_surface_variant, 0.85),
        accent: material.primary,
        accentInk: material.primary,
        inkOnAccent: material.on_primary,
        bad: material.error,
        badFill: material.error,
        inkOnBad: material.on_error
    } : {
        surface: adwaita.surface,
        ground: adwaita.ground,
        text: adwaita.text,
        ink: Qt.alpha(adwaita.text, adwaita.ink),
        inkDim: Qt.alpha(adwaita.text, adwaita.inkDim),
        inkMuted: Qt.alpha(adwaita.text, adwaita.inkMuted),
        accent: gnomeAccent,
        accentInk: standalone(gnomeAccent, !light),
        inkOnAccent: "#ffffff",
        bad: standalone(adwaita.error, !light),
        badFill: adwaita.error,
        inkOnBad: "#ffffff"
    }

    // As libadwaita makes a colour stand alone on its background (accent_color): OKLab lightness at least
    // 0.85 on dark, at most 0.5 on light
    function standalone(c: color, dark: bool): color {
        const s = Oklab.standalone(c.r, c.g, c.b, dark);
        return Qt.rgba(s[0], s[1], s[2], c.a);
    }

    // surface: bar, peeks, dock; sunken: panels and the rest notch; the solid ones: lock screen
    readonly property color surfaceSolid: roles.surface
    readonly property color ground: roles.ground
    readonly property color surface: Qt.alpha(surfaceSolid, Settings.values.island.opacity)
    readonly property color sunken: Qt.alpha(ground, Settings.values.island.opacity - 0.01)
    // The four ink strengths every fill and line takes
    readonly property real alphaFaint: 0.06
    readonly property real alphaSoft: 0.08
    readonly property real alphaMedium: 0.12
    readonly property real alphaStrong: 0.15
    // A selected row or raised segment; a hovered row or dock icon
    readonly property color selection: Qt.alpha(roles.text, alphaMedium)
    readonly property color hover: Qt.alpha(roles.text, alphaFaint)
    // Text and icons: primary; secondary; hints and labels
    readonly property color ink: roles.ink
    readonly property color inkDim: roles.inkDim
    readonly property color inkMuted: roles.inkMuted
    // As a fill (an on switch, a filled track, a primary button, a badge)
    readonly property color accent: roles.accent
    // As text, glyphs, lines and dots on a surface
    readonly property color accentInk: roles.accentInk
    readonly property color inkOnAccent: roles.inkOnAccent
    // An off switch's knob, white on both styles (on: inkOnAccent)
    readonly property color knob: "#ffffff"
    // A lit icon button or chip; a lit tile (under accentInk)
    readonly property color accentSoft: Qt.alpha(accent, 0.16)
    readonly property color accentLit: Qt.alpha(accent, 0.28)
    // Status: good, warn, bad. good and warn are libadwaita's on every source (Material You has none).
    readonly property color good: standalone(adwaita.success, !light)
    readonly property color warn: standalone(adwaita.warning, !light)
    readonly property color bad: roles.bad
    // The error fill under text (a LIVE tag), and that text
    readonly property color badFill: roles.badFill
    readonly property color inkOnBad: roles.inkOnBad
    // Overlays: ink at a fixed alpha, so they follow the style
    readonly property color fill: Qt.alpha(ink, alphaSoft)
    readonly property color fillStrong: Qt.alpha(ink, alphaStrong)
    readonly property color fillSubtle: Qt.alpha(ink, alphaFaint)
    readonly property color track: Qt.alpha(ink, alphaMedium)
    readonly property color divider: Qt.alpha(ink, alphaMedium)
    readonly property color hairline: Qt.alpha(ink, alphaSoft)
    readonly property color dotIdle: Qt.alpha(ink, 0.36)
    // island.separator: "hairline" draws in divider; "groove" in its dark line and the lighter one under it
    readonly property color grooveDark: light ? Qt.rgba(0, 0, 0, 0.15) : Qt.rgba(0, 0, 0, 0.5)
    readonly property color grooveLight: light ? Qt.rgba(1, 1, 1, 0.9) : Qt.alpha(ink, 0.07)
    // "auto": the groove on a dark surface, the hairline on a light one
    readonly property string separator: Settings.values.island.separator !== "auto" ? Settings.values.island.separator : surfaceSolid.hslLightness > ink.hslLightness ? "hairline" : "groove"
    // The press shade over a hover fill; a danger button's fill and border
    readonly property color pressShade: Qt.rgba(0, 0, 0, 0.15)
    readonly property color badSoft: Qt.alpha(bad, 0.12)
    readonly property color badBorder: Qt.alpha(bad, 0.30)

    // `monoFont` only for code, commands and keys
    readonly property string font: Settings.values.fonts.ui
    readonly property string monoFont: Settings.values.fonts.mono
    // Tabular digits (all as wide as "0") for a number that changes
    readonly property var tabularDigits: ({
            "tnum": 1
        })
    // A size of k units is px(k * unit)
    readonly property int unit: Settings.values.fonts.size
    // "caps": section labels in small letter-spaced capitals, else sentence-case bold
    readonly property bool capsLabels: Settings.values.theme.labels === "caps"

    // Text roles (Label.role), one look each: size, weight, ink, family, letterSpacing, lineBox, wrapBox.
    // title (a panel's name), body (a row's title), strong (body in DemiBold: the clock, a bar part's word),
    // code (body in the mono font: a command, keys), secondary (a row's second line), secondaryCode (the mono
    // font at caption size on a second line: a key, a path), control (a control's words, in full ink),
    // caption (a pill's word), heading (a section title, per theme.labels), badge (a dock icon's count, on the
    // accent; its line the ui font's alone: digits only). lineBox, a line's height
    // (Text.FixedHeight): the taller of the ui and the mono font's line at the role's size, so a line is as
    // tall whichever font draws it; a code role takes the box of the role it stands in for. wrapBox, the step
    // between wrapped lines: 1.5 lines for title and body text (an open entry), else 1.3 times the size (a
    // notification's body, a note).
    readonly property var textRoles: {
        const title = textRole(px(unit + 1), Font.Bold, ink, font, titleSans, titleMono, true);
        const body = textRole(px(unit), Font.Normal, ink, font, bodySans, bodyMono, true);
        const secondary = textRole(px(unit - 1), Font.Normal, inkDim, font, smallSans, smallMono, false);
        const caption = textRole(px(unit - 2), Font.Normal, inkMuted, font, tinySans, tinyMono, false);
        return {
            title: title,
            body: body,
            strong: textRole(body.size, Font.DemiBold, ink, font, bodySans, bodyMono, true),
            code: textRole(body.size, Font.Normal, ink, monoFont, bodySans, bodyMono, false),
            secondary: secondary,
            secondaryCode: textRole(caption.size, Font.Normal, inkDim, monoFont, smallSans, smallMono, false),
            control: textRole(secondary.size, Font.Normal, ink, font, smallSans, smallMono, false),
            caption: caption,
            heading: capsLabels ? Object.assign(textRole(caption.size, Font.DemiBold, inkMuted, font, tinySans, tinyMono, false), {
                spacing: 0.12 * caption.size
            }) : textRole(body.size, Font.Bold, inkDim, font, bodySans, bodyMono, false),
            badge: textRole(px(7), Font.Bold, inkOnAccent, font, badgeSans, badgeSans, false)
        };
    }

    // A role at `size`, its boxes from the ui (`sans`) and mono metrics of the role it stands in for
    function textRole(size: int, weight: int, ink: color, family: string, sans: FontMetrics, mono: FontMetrics, loose: bool): var {
        const box = Math.ceil(Math.max(sans.height, mono.height));
        // The whole ui line, as Text lays it out (FontMetrics is fractional at a device pixel ratio other than 1)
        const wrap = loose ? Math.round(1.5 * Math.ceil(sans.height)) : Math.round(1.3 * size);
        return {
            size: size,
            weight: weight,
            ink: ink,
            family: family,
            spacing: 0,
            lineBox: box,
            wrapBox: Math.max(box, wrap)
        };
    }

    // A role's font, for a field's text or a measure of it (TextMetrics, FontMetrics)
    function roleFont(role: string, tabular: bool): font {
        const r = textRoles[role];
        return Qt.font({
            family: r.family,
            pixelSize: r.size,
            weight: r.weight,
            letterSpacing: r.spacing,
            features: tabular ? tabularDigits : {}
        });
    }

    // The ui and mono fonts' lines at the title, body, secondary and caption sizes; the ui font's at the badge's
    FontMetrics {
        id: titleSans

        font: Qt.font({
            family: theme.font,
            pixelSize: theme.px(theme.unit + 1)
        })
    }
    FontMetrics {
        id: titleMono

        font: Qt.font({
            family: theme.monoFont,
            pixelSize: theme.px(theme.unit + 1)
        })
    }
    FontMetrics {
        id: bodySans

        font: Qt.font({
            family: theme.font,
            pixelSize: theme.px(theme.unit)
        })
    }
    FontMetrics {
        id: bodyMono

        font: Qt.font({
            family: theme.monoFont,
            pixelSize: theme.px(theme.unit)
        })
    }
    FontMetrics {
        id: smallSans

        font: Qt.font({
            family: theme.font,
            pixelSize: theme.px(theme.unit - 1)
        })
    }
    FontMetrics {
        id: smallMono

        font: Qt.font({
            family: theme.monoFont,
            pixelSize: theme.px(theme.unit - 1)
        })
    }
    FontMetrics {
        id: tinySans

        font: Qt.font({
            family: theme.font,
            pixelSize: theme.px(theme.unit - 2)
        })
    }
    FontMetrics {
        id: tinyMono

        font: Qt.font({
            family: theme.monoFont,
            pixelSize: theme.px(theme.unit - 2)
        })
    }
    FontMetrics {
        id: badgeSans

        font: Qt.font({
            family: theme.font,
            pixelSize: theme.px(7),
            weight: Font.Bold
        })
    }

    // Every corner radius is its px value times this
    readonly property real radiusScale: Settings.values.island.radius

    // island.scale, on top of the output's scale (1.15 gives Adwaita's 39 px rows and 14 px text). A number
    // (or k units) goes through px() once, rounded; a size made of other sizes never does (it would scale
    // twice). Not scaled: fractions of the output, the side notch and the rest notch (its edgeFillet is).
    readonly property real sizeScale: Settings.values.island.scale
    function px(n: real): int {
        return Math.round(n * sizeScale);
    }

    // The island's output in logical px, set by Island.qml (the gallery by its fixture); 0: 1920 x 1080
    property int outputWidth: 0
    property int outputHeight: 0
    readonly property int screenWidth: outputWidth > 0 ? outputWidth : 1920
    readonly property int screenHeight: outputHeight > 0 ? outputHeight : 1080

    // The layer surface is as tall as the tallest state plus this, for the shadow
    readonly property int shadowMargin: px(48)
    readonly property int surfaceHeight: floatGap + barHeight + dockHeight + 2 * dockMargin + panelMaxHeight + frameInset + shadowMargin
    // Adwaita's popover shadow: 0 4 14 black 45 %, a 1 px outline in black 35 %
    readonly property int shadowOffset: px(4)
    readonly property int shadowBlur: px(14)
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.45)
    readonly property color shadowOutline: Qt.rgba(0, 0, 0, 0.35)

    // Rest: a thin notch at the top edge that reserves no space
    readonly property int restHeight: 16
    readonly property int restRadius: Math.round(8 * radiusScale)
    readonly property int restPadding: 12
    readonly property int restDotSize: 5
    readonly property int restDotActiveWidth: 16
    readonly property int restDotSpacing: 7
    readonly property int restEmptyWidth: 40

    // Side monitors: a smaller, muted notch; the ground and the active dot at 85 %
    readonly property color sideBackground: Qt.alpha(ground, 0.85)
    readonly property color sideDotActive: Qt.alpha(ink, 0.85)
    readonly property int sideHeight: 12
    readonly property int sideRadius: 6
    readonly property int sidePadding: 8
    readonly property int sideDotSize: 4
    readonly property int sideDotSpacing: 4
    readonly property real sideDotHoverScale: 1.5

    // Floating states hang this far below the top edge
    readonly property int floatGap: px(8)
    readonly property int barHeight: px(3 * unit)
    readonly property int barRadius: px(12 * radiusScale)
    // Wide enough for a panel's lip and its shoulders' full curve, so the bar never widens when a panel opens
    readonly property int lipClearance: 2 * (barRadius + lipShoulderWidth)
    readonly property int barMinWidth: Math.max(px(520), panelWidth + 2 * frameInset + lipClearance)
    // The tray folds icons into a +n chip before this; other parts too wide still widen the bar
    readonly property int barMaxWidth: Math.max(barMinWidth, Math.round(0.6 * screenWidth))
    readonly property int barPadding: px(16)
    // Between the bar's parts in every zone (a status divider standing between two of them too) and around the
    // centre
    readonly property int barGap: px(12)
    readonly property int barDotSize: px(5)
    readonly property int barDotSpacing: px(5)
    readonly property int barDotActiveWidth: px(16)
    readonly property int trayIconSize: iconSize
    // Between the tray's icons, inside its part
    readonly property int trayGap: px(10)
    readonly property int attentionDot: 2 * px(2)
    readonly property int pillHeight: px(18)
    readonly property int pillPadding: px(6)
    readonly property int statusDividerHeight: px(14)
    // How far around a bar target (BarHit) and around the bar's workspace dots a pointer still counts
    readonly property int hitMargin: px(4)
    readonly property int dotHitMargin: px(6)
    // The synth's dot grid; a dot's radius is not rounded (the canvas draws fractions)
    readonly property int synthColumnGap: px(5)
    readonly property int synthRowGap: px(4)
    readonly property int synthInset: px(6)
    readonly property real synthDotRadius: 1.1 * sizeScale
    readonly property int synthRamp: px(36)

    // A peek is as high as the row it holds: its widths (level and status, wide) and their limit
    readonly property int peekMaxWidth: Math.round(0.4 * screenWidth)
    readonly property int peekWidth: Math.min(px(22 * unit), peekMaxWidth)
    readonly property int notificationPeekWidth: Math.min(px(28.3 * unit), peekMaxWidth)
    // Concave fillets where a peek or the rest notch meets the top edge, shrinking as the bar floats down.
    // One scaled value, so nothing jumps when a peek grows out of the rest notch.
    readonly property int edgeFillet: px(10)

    // The bar's centre zone (the clock) is at least this wide
    readonly property int clockWidth: px(210)

    // Dock: compact until a panel opens, then as wide as the panel; an item is an icon's hit target
    readonly property int dockItemSize: px(1.85 * unit)
    readonly property int dockHeight: dockItemSize + px(4)
    readonly property int dockMargin: px(2)
    readonly property int dockPadding: px(16)
    readonly property int dockIconSpacing: px(3)
    readonly property int dockGroupGap: px(5)
    readonly property int dockDividerHeight: px(10)
    // A dock icon's count (Badge): its height and least width, how far it rises over its icon, the room beside
    // its text (both sides together)
    readonly property int badgeSize: px(10)
    readonly property int badgeRise: gapSmall
    readonly property int badgeRoom: gapSmall

    // The outline (IslandShape): the dock is a lip of the bar with soft shoulders; an open panel sits in a
    // sunken frame that rises into a tab around its dock icon
    readonly property int lipShoulderWidth: px(16)
    readonly property int lipShoulderHeight: px(10)
    readonly property int lipRadius: px(14 * radiusScale)
    readonly property int frameInset: px(6)
    readonly property int frameRadius: px(9 * radiusScale)
    readonly property int tabWidth: px(28)
    readonly property int tabRadius: px(7 * radiusScale)
    readonly property int tabFillet: px(6)
    readonly property int separatorInset: px(10)

    // 552 px at 1.15
    readonly property int panelWidth: px(40 * unit)
    readonly property int panelRadius: px(9 * radiusScale)
    readonly property int panelPadding: px(10)
    readonly property int menuRowHeight: px(30)

    // Rows (ItemRow): a lead of rowIconSize with rowInset above and below keeps a row one line high. Each size
    // is what it centres plus twice a whole inset, so a lead or control sits on a whole pixel: rows near
    // 2.85 units (tall: 3.85), controls and switches inside a row, the form line around a control.
    readonly property int rowIconSize: px(20)
    readonly property int rowInset: Math.round((px(2.85 * unit) - rowIconSize) / 2)
    readonly property int rowHeight: rowIconSize + 2 * rowInset
    readonly property int rowHeightTall: rowHeight + 2 * Math.round((px(3.85 * unit) - rowHeight) / 2)
    // A row's detail shrinks before the title, down to this share
    readonly property real rowDetailShare: 0.4
    // LevelRow's inline title share of the room beside the slider, so a list's sliders align
    readonly property real levelTitleShare: 0.35
    readonly property int rowRadius: px(10 * radiusScale)
    readonly property int boxRadius: px(12 * radiusScale)
    readonly property int rowPadding: px(10)
    // An open row's title, in lines
    readonly property int rowExpandedLines: 3
    readonly property int scrollFade: px(16)
    // ScrollLane: width, thumb, thumb hovered or dragged
    readonly property int scrollBarWidth: px(3)
    readonly property color scrollThumb: Qt.alpha(ink, 0.35)
    readonly property color scrollThumbHover: Qt.alpha(ink, 0.5)
    // Rows kept in view past the selected one when keys move it
    readonly property real scrollAhead: 1.5
    readonly property int headerHeight: px(24)
    readonly property int emptyHeight: 2 * rowHeight + rowGap

    // The gap scale, smallest first: only Theme reads it, to build the role gaps and spaces from
    readonly property int gapTight: px(2)
    readonly property int gapSmall: px(4)
    readonly property int gap: px(6)
    readonly property int gapMedium: px(8)
    readonly property int gapLarge: px(12)
    // Between lines of one thing (a title and its second line, rows of a list); between controls in one line
    // (buttons, chips, tiles, swatches, a menu's rows and its edge); between things (a header and what
    // follows, sections, a Divider above and below, the body and the footer)
    readonly property int rowGap: gapTight
    readonly property int lineGap: gap
    readonly property int groupGap: gapMedium
    // Between a menu and its anchor, a submenu and its menu; between the key help's keys and what they do
    readonly property int menuGap: gapSmall
    readonly property int keyGap: gapLarge

    // Icons: alone (tray, tile); in a control; a field's, level row's or lead's glyph
    readonly property int iconSize: px(16)
    readonly property int iconSmall: px(12)
    readonly property int iconMedium: px(14)
    // A status dot; the smaller one (a list's current item, a chip's dot)
    readonly property int statusDot: px(7)
    readonly property int statusDotSmall: px(6)
    readonly property int markSize: px(5)
    // Pictures: album art, a lead thumbnail, an expanded row's picture, a swatch, the wallpaper strip
    readonly property int coverSize: px(72)
    // Between album art and the text beside it (MediaCard)
    readonly property int coverGap: gapLarge
    readonly property int thumbWidth: px(20)
    readonly property int thumbHeight: px(14)
    readonly property int smallRadius: px(4 * radiusScale)
    readonly property int previewHeight: px(96)
    readonly property int swatchSize: px(14)
    readonly property int swatchRadius: smallRadius
    readonly property int wallpaperFrameWidth: px(220)
    readonly property int wallpaperSideWidth: px(96)
    readonly property int wallpaperGap: gapLarge
    readonly property real wallpaperSideOpacity: 0.55
    readonly property int selectedBorder: px(2)
    readonly property int formLabelWidth: px(96)

    // Buttons, icon buttons and segments
    readonly property int controlHeight: rowHeight - 2 * px(6)
    readonly property int controlRadius: px(6 * radiusScale)
    // The least room for a stepper's value and unit
    readonly property int stepperValueWidth: px(56)
    // How far a typed number's box reaches past its text at the sides (into the row's padding)
    readonly property int typingInset: gapSmall
    readonly property int buttonPadding: gapMedium
    readonly property int buttonIconGap: gapSmall
    // Concentric with the segment
    readonly property int segmentTrackRadius: segmentRadius + segmentInset
    readonly property int segmentRadius: controlRadius
    readonly property int segmentInset: gapTight
    readonly property int segmentPadding: px(10)
    // Tile: height and glyph; corners rowRadius
    readonly property int tileHeight: px(5 * unit)
    readonly property int tileIconSize: iconSize
    // power.confirm "hold" ring: box and stroke
    readonly property int holdRingSize: px(30)
    readonly property real holdRingWidth: 2.5 * sizeScale
    readonly property int switchWidth: px(34)
    readonly property int switchHeight: rowHeight - 2 * px(8)
    readonly property int switchKnob: switchHeight - 2 * px(2)
    // The whole slider height is the drag target; its mark at 100 %
    readonly property int sliderWidth: px(120)
    readonly property int sliderHeight: px(30)
    readonly property int sliderTickWidth: 1
    readonly property int sliderTickHeight: px(10)
    readonly property int seekHeight: px(14)
    readonly property int seekCursorWidth: px(2)
    // Track: its length standing alone (a progress in a row's end slot), its height, the thin one (a seek bar not
    // seekable)
    readonly property int trackWidth: px(56)
    readonly property int trackHeight: px(4)
    readonly property int trackHeightThin: px(3)
    // A boxed field and the controls beside it
    readonly property int formHeight: controlHeight + 2 * px(3)
    readonly property int pictureRadius: rowRadius
    readonly property int iconButtonSize: controlHeight
    readonly property int playButtonSize: px(34)
    readonly property int chipPadding: px(10)
    readonly property int focusRingWidth: px(2)
    readonly property int focusRingGap: gapTight
    // The room a focus ring takes past its item: the Strip keeps it above and below its frames
    readonly property int ringRoom: focusRingWidth + focusRingGap
    readonly property real disabledOpacity: 0.4
    // Panel height, padding included: at most 55 % of the output; at least a row of tiles in the padding
    // (power with its tiles alone), or island.minHeight where that is more
    readonly property int panelMaxHeight: Math.round(0.55 * screenHeight)
    readonly property int panelMinHeight: Math.min(Math.max(2 * panelPadding + tileHeight, px(Settings.values.island.minHeight)), panelMaxHeight)

    // Lock screen, in L = screen height / 84 x lock.scale (at 1: about 12.9 at 1080, 17.1 at 1440): neither
    // island.scale nor fonts.size reaches it; lockPx() turns L into px with the unit of the lock surface
    // (LockContent.lockUnit). lockRaise lifts the column above the screen's middle; lockPromptClockSize is the
    // clock's size once prompted (lockClock scaled down to it).
    readonly property real lockPromptClockSize: 5
    readonly property real lockAvatarGap: 4
    readonly property real lockAvatarSize: 5
    readonly property real lockNameGap: 1
    readonly property real lockFieldGap: 2
    readonly property real lockFieldWidth: 22
    readonly property real lockFieldHeight: 2.5
    readonly property real lockFieldPadding: 1
    readonly property real lockGlyphSize: 1
    readonly property real lockLineGap: 1
    readonly property real lockLineHeight: 1.3
    readonly property real lockLineWidth: 33
    readonly property real lockRaise: 3
    // The field's ring; the caret's width in px
    readonly property real lockFieldBorder: 0.12
    readonly property int lockCaretWidth: 1
    // The lock's text roles (Label.role), sizes in L: lockClock (the clock at rest), lockDate, lockInitial (the
    // picture's initial, on the accent), lockName, lockBody (the field's text), lockBullets (its bullets, spaced
    // apart), lockSecondary (the line under the field, lockLineHeight a line), lockCaption (the layout's short
    // name). The lock draws only the ui font, whose own line is what lineBox measures: a role without `line`
    // keeps it.
    readonly property var lockRoles: ({
            lockClock: {
                size: 8,
                weight: Font.Bold,
                ink: ink
            },
            lockDate: {
                size: 1.2,
                weight: Font.DemiBold,
                ink: ink
            },
            lockInitial: {
                size: 2,
                weight: Font.Bold,
                ink: inkOnAccent
            },
            lockName: {
                size: 1,
                weight: Font.Bold,
                ink: ink
            },
            lockBody: {
                size: 1,
                weight: Font.Normal,
                ink: ink
            },
            lockBullets: {
                size: 1,
                weight: Font.Normal,
                ink: ink,
                spacing: 0.15
            },
            lockSecondary: {
                size: 0.9,
                weight: Font.Normal,
                ink: inkDim,
                line: lockLineHeight
            },
            lockCaption: {
                size: 0.8,
                weight: Font.Bold,
                ink: inkDim
            }
        })

    // `n` L in whole px, at the lock surface's `unit`
    function lockPx(n: real, unit: real): int {
        return Math.round(n * unit);
    }

    // A lock role's look at `unit`, in px, with the same fields as textRoles' (lineBox 0: the font's own line)
    function lockRole(role: string, unit: real): var {
        const r = lockRoles[role];
        const line = r.line ? lockPx(r.line, unit) : 0;
        return {
            size: lockPx(r.size, unit),
            weight: r.weight,
            ink: r.ink,
            family: font,
            spacing: lockPx(r.spacing ?? 0, unit),
            lineBox: line,
            wrapBox: line
        };
    }
    // A wrong password shakes the field this far either way
    readonly property real lockShake: motion === "full" ? 0.25 : 0
    // Over the wallpaper: black 50 %; on the light style the ground at 60 % for its dark text
    readonly property color lockDim: light ? Qt.alpha(ground, 0.6) : Qt.rgba(0, 0, 0, 0.5)
    // Idle dim fade (linear), brightening on input (OutCubic). Not changed by island.speed or island.motion: the
    // slow fade is the warning before the lock.
    readonly property int idleDimDuration: 1000
    readonly property int idleLiftDuration: 150

    // Motion, in ms: every duration is divided by island.speed; "reduced" makes the shape jump and drops
    // rise, slide, pulse and scrolling text; "off" drops the fades too. Animations use only these.
    readonly property string motion: Settings.values.island.motion
    readonly property real speed: Settings.values.island.speed

    // Shape durations: full motion only
    function geometry(ms: int): int {
        return motion === "full" ? Math.round(ms / speed) : 0;
    }
    // Fades and small things (dots, toggles, highlights): not with "off"
    function fade(ms: int): int {
        return motion === "off" ? 0 : Math.round(ms / speed);
    }

    readonly property int morphOpen: geometry(200)
    readonly property int morphClose: geometry(150)
    readonly property int morphSwitch: geometry(180)
    readonly property int morphPeek: geometry(180)
    readonly property int resizeDuration: geometry(120)
    readonly property int morphEasing: Easing.OutQuart
    readonly property int morphCloseEasing: Easing.OutCubic

    // "swap" (a peek of the same size) takes the resize timing
    function morph(kind: string): int {
        return kind === "open" ? morphOpen : kind === "close" ? morphClose : kind === "switch" ? morphSwitch : kind === "peek" ? morphPeek : resizeDuration;
    }
    function morphCurve(kind: string): int {
        return kind === "close" || kind === "resize" ? morphCloseEasing : morphEasing;
    }

    // The old view fades out (linear), the new one fades in after contentDelay; both move contentRise
    // down, or contentSlide sideways on a panel switch
    readonly property int fadeOutDuration: fade(60)
    readonly property int fadeInDuration: fade(110)
    readonly property int contentDelay: fade(60)
    readonly property int contentMove: geometry(180)
    readonly property int contentRise: motion === "full" ? px(4) : 0
    readonly property int crossFadeDuration: fade(110)
    readonly property int contentSlide: motion === "full" ? px(12) : 0
    readonly property int dockFadeIn: fade(80)
    readonly property int dockFadeOut: fade(120)
    // Dots, toggles, row highlights, a level peek's fill
    readonly property int quickDuration: fade(100)
    readonly property int rowMove: geometry(100)
    // A row lit to confirm its action before the island closes
    readonly property int flashDuration: fade(100)
    // The bell badge when something arrives while open
    readonly property int pulseDuration: geometry(240)
    readonly property int hoverIn: fade(100)
    readonly property int hoverOut: fade(160)
    // Clock and caption cross-fade with full motion only. The waits are hover intent, not changed by
    // motion or speed.
    readonly property int captionFade: geometry(100)
    readonly property int captionDelay: 250
    readonly property int captionReturn: 400
    // ScrollingLabel: full motion only, pausing scrollPause at each end, scrollSpeed px a second
    readonly property bool textScroll: motion === "full"
    readonly property int scrollPause: geometry(1500)
    readonly property real scrollSpeed: px(30) * speed
    readonly property int synthFadeIn: fade(400)
    readonly property int synthFadeOut: fade(1200)
    // Wheel over the dock, workspace dots or layout: one step, then input is dropped this long so a fast
    // spin or a touchpad flick doesn't race through
    readonly property int dockScrollGap: 150
    readonly property int workspaceScrollGap: dockScrollGap
    readonly property int layoutScrollGap: dockScrollGap
    // A danger button's (or power tile's) second click must come within this
    readonly property int confirmTimeout: 2000
    // power.confirm "hold": a safety catch, not motion; island.speed and island.motion don't change it
    readonly property int holdTime: 600
    // Lock: the prompt coming up, a wrong password's shake (two shakes), the fade after unlock
    readonly property int lockPrompt: geometry(250)
    readonly property int lockPromptEasing: Easing.OutQuart
    readonly property int lockShakeDuration: geometry(320)
    readonly property int lockLeaveFade: fade(200)
}
