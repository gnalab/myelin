pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "Oklab.js" as Oklab

// Look and motion: every colour, size and duration the views and controls use, never a literal.
// Colours follow theme.source: GNOME's style and accent (GnomeTheme), or Material You's scheme of the
// wallpaper or a colour (Matugen); the style follows theme.mode; fonts and variants follow Settings.
// Sizes come in three kinds: font units (multiples of `unit`, for everything that holds text), logical px
// (radii, gaps, borders, insets; radii times island.radius) and fractions of the output (limits only).
// island.scale multiplies the first two through px(); 1 px lines stay 1 px at any scale.
Singleton {
    // Colour roles, libadwaita's colours in GNOME's light or dark style, or Material You's. No role name
    // starts with "on": QML reads a property on<Name> beside a property <name> as a signal handler and
    // it stays black.
    // GNOME's color-scheme "default" and "prefer-light" are light; "prefer-dark" and unset are dark.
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
    // GNOME's accent; unset or unknown is blue
    readonly property string gnomeAccent: gnomeAccents[GnomeTheme.accentColor] ?? gnomeAccents.blue
    // libadwaita 1.10 per style: header bar (surface), secondary sidebar (ground), text colour and the
    // alphas of ink, inkDim and inkMuted (light: the least that keep 7:1 and 4.5:1 on both grounds), and
    // the status fills good, warn and bad are made from.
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

    // Material You's scheme for the style (each role's "#rrggbb" by name) while theme.source is
    // "wallpaper" or "custom" and matugen gave one; null: GNOME's colours
    readonly property var material: Settings.values.theme.source !== "gnome" && Matugen.scheme ? Matugen.scheme[light ? "light" : "dark"] : null
    // The colours the roles below are made of: libadwaita's (GNOME's accent, white on the accent and on
    // the error fill) or Material You's (the grounds a step apart: container and surface on dark,
    // lowest container and container on light)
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

    // A colour as libadwaita makes it stand alone on its style's background (accent_color, success_color):
    // OKLab lightness at least 0.85 on dark, at most 0.5 on light
    function standalone(c: color, dark: bool): color {
        const s = Oklab.standalone(c.r, c.g, c.b, dark);
        return Qt.rgba(s[0], s[1], s[2], c.a);
    }

    // Grounds: surface for the bar, peeks and dock; sunken for panels and the rest notch; the solid ones
    // for the lock screen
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
    // An open row's card
    readonly property color openRow: Qt.alpha(roles.text, alphaMedium)
    readonly property color border: Qt.alpha(roles.text, alphaSoft)
    // Text and icons: what matters; secondary values and icons; hints and labels
    readonly property color ink: roles.ink
    readonly property color inkDim: roles.inkDim
    readonly property color inkMuted: roles.inkMuted
    // The accent as a fill (a switch that is on, a filled track, a primary button, a badge)
    readonly property color accent: roles.accent
    // The accent as text, glyphs, lines and dots on a surface
    readonly property color accentInk: roles.accentInk
    readonly property color inkOnAccent: roles.inkOnAccent
    // A switch's knob when off: white on both styles, as libadwaita's (on: inkOnAccent)
    readonly property color knob: "#ffffff"
    // A lit icon button or chip; a lit tile (under accentInk)
    readonly property color accentSoft: Qt.alpha(accent, 0.16)
    readonly property color accentLit: Qt.alpha(accent, 0.28)
    // Status: charging or connected; a warning; something down or failed. good and warn are libadwaita's
    // on every source: Material You has no such roles.
    readonly property color good: standalone(adwaita.success, !light)
    readonly property color warn: standalone(adwaita.warning, !light)
    readonly property color bad: roles.bad
    // The error fill under text (a LIVE tag), and that text
    readonly property color badFill: roles.badFill
    readonly property color inkOnBad: roles.inkOnBad
    // Overlays: ink at a fixed alpha, so they follow the style by themselves
    readonly property color fill: Qt.alpha(ink, alphaSoft)
    readonly property color fillStrong: Qt.alpha(ink, alphaStrong)
    readonly property color fillSubtle: Qt.alpha(ink, alphaFaint)
    readonly property color track: Qt.alpha(ink, alphaMedium)
    readonly property color divider: Qt.alpha(ink, alphaMedium)
    readonly property color hairline: Qt.alpha(ink, alphaSoft)
    readonly property color dotIdle: Qt.alpha(ink, 0.36)
    // The line between bar and dock (island.separator): the hairline, or the groove's dark line and the
    // lighter one under it
    readonly property color separatorHairline: Qt.alpha(ink, alphaMedium)
    readonly property color grooveDark: light ? Qt.rgba(0, 0, 0, 0.15) : Qt.rgba(0, 0, 0, 0.5)
    readonly property color grooveLight: light ? Qt.rgba(1, 1, 1, 0.9) : Qt.alpha(ink, 0.07)
    // island.separator with "auto" resolved: the groove on a dark surface, the hairline on a light one
    readonly property string separator: Settings.values.island.separator !== "auto" ? Settings.values.island.separator : surfaceSolid.hslLightness > ink.hslLightness ? "hairline" : "groove"
    // A segmented track's border; the hover fill of every control and row and the press shade over it;
    // a danger button's fill and border
    readonly property color fillBorder: Qt.alpha(ink, alphaFaint)
    readonly property color lift: Qt.alpha(ink, alphaFaint)
    readonly property color pressShade: Qt.rgba(0, 0, 0, 0.15)
    readonly property color badSoft: Qt.alpha(bad, 0.12)
    readonly property color badBorder: Qt.alpha(bad, 0.30)

    // Fonts (fonts.ui, fonts.mono, fonts.size): `monoFont` only for code, commands and keys. Sizes of body,
    // secondary and caption text.
    readonly property string font: Settings.values.fonts.ui
    readonly property string monoFont: Settings.values.fonts.mono
    // Tabular digits, all as wide as "0", for a number that changes (Label's `tabular`)
    readonly property var tabularDigits: ({
            "tnum": 1
        })
    readonly property int fontSize: px(unit)
    readonly property int smallFontSize: px(unit - 1)
    readonly property int tinyFontSize: px(unit - 2)
    // A title over a line of detail (Label's "title" role)
    readonly property int titleFontSize: px(unit + 1)
    readonly property int badgeFontSize: px(7)
    // The font unit: a size of k units is px(k * unit)
    readonly property int unit: Settings.values.fonts.size
    // theme.labels "caps": section labels in small letter-spaced capitals, else sentence-case bold
    readonly property bool capsLabels: Settings.values.theme.labels === "caps"

    // island.radius: every corner radius of the island is its px value times this
    readonly property real radiusScale: Settings.values.island.radius

    // island.scale, on top of the output's scale (1.15 gives Adwaita's 39 px rows and 14 px text).
    // A size written here as a number (or k units) goes through px() once, rounded to whole px; a size
    // made of other sizes never does, or it would be scaled twice. Not scaled: fractions of the output,
    // the side monitors' notch and the rest notch (its edgeFillet is).
    readonly property real sizeScale: Settings.values.island.scale
    function px(n: real): int {
        return Math.round(n * sizeScale);
    }

    // The island's output in logical px, set by Island.qml (the gallery by its fixture); 0 means 1920 x 1080
    property int outputWidth: 0
    property int outputHeight: 0
    readonly property int screenWidth: outputWidth > 0 ? outputWidth : 1920
    readonly property int screenHeight: outputHeight > 0 ? outputHeight : 1080

    // Layer surface: as wide as the output, as tall as the tallest state plus room for the shadow
    readonly property int shadowMargin: px(48)
    readonly property int surfaceHeight: floatGap + barHeight + dockHeight + 2 * dockMargin + panelMaxHeight + frameInset + shadowMargin
    // The island's shadow (island.shadow): Adwaita's popover shadow, 0 4 14 black 45 % and a 1 px outline
    // in black 35 %
    readonly property int shadowOffset: px(4)
    readonly property int shadowBlur: px(14)
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.45)
    readonly property color shadowOutline: Qt.rgba(0, 0, 0, 0.35)

    // Rest: a thin notch at the top edge that reserves no space; restEmptyWidth without workspaces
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
    // The dot under the pointer grows by this
    readonly property real sideDotHoverScale: 1.5

    // Floating states hang this far below the top edge
    readonly property int floatGap: px(8)
    readonly property int barHeight: px(3 * unit)
    readonly property int barRadius: px(12 * radiusScale)
    // The bar is wide enough that a panel's lip leaves its bottom corners and the lip's shoulders their
    // full curve, so it never widens when a panel opens
    readonly property int lipClearance: 2 * (barRadius + lipShoulderWidth)
    readonly property int barMinWidth: Math.max(px(520), panelWidth + 2 * frameInset + lipClearance)
    // 60 % of the output: the tray folds its icons into a +n chip before the bar gets there; other parts
    // too wide still widen the bar
    readonly property int barMaxWidth: Math.max(barMinWidth, Math.round(0.6 * screenWidth))
    readonly property int barPadding: px(16)
    readonly property int barGroupGap: px(12)
    readonly property int barLeftSpacing: px(14)
    readonly property int barRightSpacing: px(10)
    readonly property int barDotSize: px(5)
    readonly property int barDotSpacing: px(5)
    readonly property int barDotActiveWidth: px(16)
    readonly property int trayIconSize: iconSize
    readonly property int traySpacing: barRightSpacing
    // The dot under a tray icon (or the +n chip) that asks for attention
    readonly property int attentionDot: 2 * px(2)
    readonly property int pillHeight: px(18)
    readonly property int pillPadding: px(6)
    // The line beside a status part (the battery)
    readonly property int statusDividerHeight: px(14)
    // How far around a small target a pointer still counts; around a workspace dot
    readonly property int hitMargin: px(4)
    readonly property int dotHitMargin: px(6)
    // The synth's dot grid: column and row gaps, the lowest row's inset, a dot's radius (not rounded:
    // the canvas draws fractions), the mask's ramp
    readonly property int synthColumnGap: px(5)
    readonly property int synthRowGap: px(4)
    readonly property int synthInset: px(6)
    readonly property real synthDotRadius: 1.1 * sizeScale
    readonly property int synthRamp: px(36)

    // Peek: one compact row for one event, never wider than 40 % of the output
    readonly property int peekMaxWidth: Math.round(0.4 * screenWidth)
    readonly property int peekWidth: Math.min(px(22 * unit), peekMaxWidth)
    readonly property int peekHeight: px(2.5 * unit)
    readonly property int peekRadius: px(13 * radiusScale)
    readonly property int peekPadding: px(14)
    // A notification's peek: two lines
    readonly property int notificationPeekWidth: Math.min(px(28.3 * unit), peekMaxWidth)
    readonly property int notificationPeekHeight: px(3.7 * unit)
    readonly property int notificationPeekRadius: px(16 * radiusScale)
    readonly property int notificationPeekPadding: px(12)
    // A notification peek's lead, the picture's corners, its progress bar's width
    readonly property int peekIconSize: px(24)
    readonly property int peekPictureRadius: smallRadius
    readonly property int peekProgressWidth: px(56)
    // Concave fillets where a peek or the rest notch meets the top edge; they shrink to nothing as the bar
    // floats down. One scaled value, so nothing jumps when a peek grows out of the rest notch.
    readonly property int edgeFillet: px(10)

    // The bar's centre zone (the clock) is at least this wide
    readonly property int clockWidth: px(210)

    // Dock: compact until a panel opens, then as wide as the panel. An item is a dock icon's hit target
    // and hover disc.
    readonly property int dockItemSize: px(1.85 * unit)
    readonly property int dockHeight: dockItemSize + px(4)
    // Above and below the dock inside its lip
    readonly property int dockMargin: px(2)
    readonly property int dockPadding: px(16)
    readonly property int dockIconSize: px(13)
    readonly property int dockIconSpacing: px(3)
    readonly property int dockGroupGap: px(5)
    readonly property int dockDividerHeight: px(10)
    // A count badge on a dock icon: its height and least width
    readonly property int badgeSize: px(10)

    // The island's outline (IslandShape): the dock is a lip of the bar with soft shoulders; an open panel
    // sits in a sunken frame inset in it, which rises into a tab around the panel's dock icon
    readonly property int lipShoulderWidth: px(16)
    readonly property int lipShoulderHeight: px(10)
    readonly property int lipRadius: px(14 * radiusScale)
    readonly property int frameInset: px(6)
    readonly property int frameRadius: px(9 * radiusScale)
    readonly property int framePadding: px(10)
    readonly property int tabWidth: px(28)
    readonly property int tabRadius: px(7 * radiusScale)
    readonly property int tabFillet: px(6)
    // The line between bar and dock stops this far from the lip's sides
    readonly property int separatorInset: px(10)

    // Every panel's width: 40 units, 552 px at 1.15
    readonly property int panelWidth: px(40 * unit)
    readonly property int panelRadius: px(9 * radiusScale)
    readonly property int panelPadding: framePadding
    // Between the blocks of a panel; between header, body and footer
    readonly property int panelGap: sectionLabelGap
    readonly property int bodyGap: gapMedium
    readonly property int menuPadding: gap
    readonly property int menuRowHeight: px(30)

    // Rows (ItemRow): one line, two lines. A lead of rowIconSize with rowInset above and below keeps a row
    // one line high; a taller lead makes it taller.
    readonly property int rowHeight: px(2.85 * unit)
    readonly property int rowHeightTall: px(3.85 * unit)
    readonly property int rowIconSize: px(20)
    readonly property int rowInset: Math.floor((rowHeight - rowIconSize) / 2)
    // A row's detail shrinks before the title does, down to this share of the row
    readonly property real rowDetailShare: 0.4
    // LevelRow's inline title: its share of the room left beside the slider, so a list's sliders align
    readonly property real levelTitleShare: 0.35
    readonly property int rowRadius: px(10 * radiusScale)
    // A box: an open row's card, a notification group's card
    readonly property int boxRadius: px(12 * radiusScale)
    readonly property int rowPadding: px(10)
    readonly property int rowGap: gapTight
    // An expanded row's title wraps to this many lines, at wrapLineHeight times the font's line height
    readonly property int rowExpandedLines: 3
    readonly property real wrapLineHeight: 1.5
    readonly property int sectionGapAbove: sectionLabelGap
    readonly property int sectionGapBelow: gapTight
    readonly property int sectionLabelGap: gapMedium
    // The fade at a scrolled list's cut edge
    readonly property int scrollFade: px(16)
    // A scroll bar (ScrollLane): width, thumb, thumb hovered or dragged
    readonly property int scrollBarWidth: px(3)
    readonly property color scrollThumb: Qt.alpha(ink, 0.35)
    readonly property color scrollThumbHover: Qt.alpha(ink, 0.5)
    // Rows kept in view past the selected one when keys move it (lib/Reveal); in px for one-line rows
    readonly property real scrollAhead: 1.5
    readonly property real scrollAheadOneLine: scrollAhead * (rowHeight + rowGap)
    // A notifications view's app card: corners, padding, gap between cards, inner corners, header height
    readonly property int groupRadius: boxRadius
    readonly property int groupPadding: gapSmall
    readonly property int groupGap: gap
    readonly property int groupInnerRadius: Math.max(0, groupRadius - groupPadding)
    readonly property int groupHeaderHeight: controlHeight + 2 * groupPadding
    readonly property int headerHeight: px(24)
    // An empty list (EmptyState) stands as tall as a list of two one-line rows
    readonly property int emptyHeight: 2 * rowHeight + rowGap
    // A notification body's line height in px (Text.FixedHeight): 1.3 times the font's px size. Qt's
    // proportional lineHeight would multiply the font's own line height (about 1.2 times) instead.
    readonly property int bodyLineHeight: Math.round(1.3 * smallFontSize)

    // Gaps inside a view, smallest first; the named spaces elsewhere point at these
    readonly property int gapTight: px(2)
    readonly property int gapSmall: px(4)
    readonly property int gap: px(6)
    readonly property int gapMedium: px(8)
    readonly property int gapLarge: px(12)

    // Icons: on their own (tray, tile); in a control; a field's, a level row's or a lead's glyph
    readonly property int iconSize: px(16)
    readonly property int iconSmall: px(12)
    readonly property int iconMedium: px(14)
    readonly property int notificationPictureSize: px(26)
    // A status dot; the smaller one (a list's current item, a chip's dot)
    readonly property int statusDot: px(7)
    readonly property int statusDotSmall: px(6)
    // The dot before a marked row's title (ItemRow.mark)
    readonly property int markSize: px(5)
    // Pictures: album art, a lead thumbnail, an expanded row's picture, a swatch, the wallpaper strip
    readonly property int coverSize: px(72)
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
    // The border of a selected picture
    readonly property int selectedBorder: px(2)
    readonly property int formLabelWidth: px(96)

    // Controls: buttons, icon buttons and segments are controlHeight high
    readonly property int controlHeight: px(22)
    readonly property int controlRadius: px(6 * radiusScale)
    // The least room for a stepper's value and unit between − and +
    readonly property int stepperValueWidth: px(56)
    readonly property int buttonPadding: gapMedium
    readonly property int buttonIconGap: gapSmall
    // The track's corners are the segment's plus the inset, so the two stay concentric
    readonly property int segmentTrackRadius: segmentRadius + segmentInset
    readonly property int segmentRadius: controlRadius
    readonly property int segmentInset: gapTight
    readonly property int segmentPadding: px(10)
    // An action tile (Tile): its height and glyph; its corners are rowRadius
    readonly property int tileHeight: px(5 * unit)
    readonly property int tileIconSize: iconSize
    // A tile's hold ring (power.confirm "hold"): box and stroke
    readonly property int holdRingSize: px(30)
    readonly property real holdRingWidth: 2.5 * sizeScale
    readonly property int switchWidth: px(34)
    readonly property int switchHeight: pillHeight
    // The same whole-pixel gap around the knob on every side
    readonly property int switchKnob: switchHeight - 2 * px(2)
    // A slider (its whole height is the drag target); its mark at 100 %
    readonly property int sliderWidth: px(120)
    readonly property int sliderHeight: px(30)
    readonly property int sliderTickWidth: 1
    readonly property int sliderTickHeight: px(10)
    // A seek bar's pointer target, and the line at the pointer
    readonly property int seekHeight: px(14)
    readonly property int seekCursorWidth: px(2)
    // Slider, seek and progress tracks; a track that can't be moved
    readonly property int trackHeight: px(4)
    readonly property int trackHeightThin: px(3)
    // A boxed field and the controls beside it
    readonly property int formHeight: px(28)
    readonly property int pictureRadius: rowRadius
    readonly property int iconButtonSize: controlHeight
    // The media panel's play/pause disc
    readonly property int playButtonSize: px(34)
    readonly property int chipPadding: px(10)
    readonly property int chipGap: gap
    // Keyboard focus ring: width and gap to the edge
    readonly property int focusRingWidth: px(2)
    readonly property int focusRingGap: gapTight
    readonly property real disabledOpacity: 0.4
    // Tallest a panel can be, padding included: 55 % of the output's height
    readonly property int panelMaxHeight: Math.round(0.55 * screenHeight)
    // Shortest: island.minHeight, never past panelMaxHeight
    readonly property int panelMinHeight: Math.min(px(Settings.values.island.minHeight), panelMaxHeight)

    // Lock screen (shell/lock/), in L: the screen's height / 60 (18 at 1080, 24 at 1440); neither
    // island.scale nor fonts.size reaches it, LockContent turns L into px. Top to bottom: clock at rest and
    // in the prompt, date, avatar and its initial, name, field (width, height, inner padding, text, layout
    // name, Caps Lock glyph), the line under it (size, line height, wrap width); lockRaise lifts the
    // column above the screen's middle.
    readonly property real lockClockSize: 8
    readonly property real lockPromptClockSize: 5
    readonly property real lockDateSize: 1.2
    readonly property real lockAvatarGap: 4
    readonly property real lockAvatarSize: 5
    readonly property real lockInitialSize: 2
    readonly property real lockNameGap: 1
    readonly property real lockNameSize: 1
    readonly property real lockFieldGap: 2
    readonly property real lockFieldWidth: 22
    readonly property real lockFieldHeight: 2.5
    readonly property real lockFieldPadding: 1
    readonly property real lockTextSize: 1
    readonly property real lockLayoutSize: 0.8
    readonly property real lockGlyphSize: 1
    readonly property real lockLineGap: 1
    readonly property real lockLineSize: 0.9
    readonly property real lockLineHeight: 1.3
    readonly property real lockLineWidth: 33
    readonly property real lockRaise: 3
    // The field's ring, the bullets' spacing; the caret's width in px
    readonly property real lockFieldBorder: 0.12
    readonly property real lockBulletSpacing: 0.15
    readonly property int lockCaretWidth: 1
    // A wrong password shakes the field this far either way
    readonly property real lockShake: motion === "full" ? 0.25 : 0
    // The veil over the wallpaper (lock.background "wallpaper"): black at 50 %, on the light style the
    // ground at 60 % for its dark text
    readonly property color lockDim: light ? Qt.alpha(ground, 0.6) : Qt.rgba(0, 0, 0, 0.5)
    // The idle dim's fade (linear) and its lift on input (OutCubic). Not changed by island.speed or
    // island.motion: the slow fade is the warning before the lock.
    readonly property int idleDimDuration: 1000
    readonly property int idleLiftDuration: 150

    // Motion, in ms: every duration is divided by island.speed; island.motion "reduced" makes the shape jump
    // and drops rise, slide, pulse and scrolling text; "off" drops the fades too. Animations use only these.
    readonly property string motion: Settings.values.island.motion
    readonly property real speed: Settings.values.island.speed

    // A duration of the shape: only with full motion
    function geometry(ms: int): int {
        return motion === "full" ? Math.round(ms / speed) : 0;
    }
    // A fade, or a small thing (dots, toggles, highlights): not with "off"
    function fade(ms: int): int {
        return motion === "off" ? 0 : Math.round(ms / speed);
    }

    // The shape opening, closing, switching panels, a peek in or resizing; following its content
    readonly property int morphOpen: geometry(200)
    readonly property int morphClose: geometry(150)
    readonly property int morphSwitch: geometry(180)
    readonly property int morphPeek: geometry(180)
    readonly property int resizeDuration: geometry(120)
    readonly property int morphEasing: Easing.OutQuart
    readonly property int morphCloseEasing: Easing.OutCubic

    // Duration and curve of one IslandState.motion kind; "swap" (a peek of the same size) and "resize"
    // take the resize timing
    function morph(kind: string): int {
        return kind === "open" ? morphOpen : kind === "close" ? morphClose : kind === "switch" ? morphSwitch : kind === "peek" ? morphPeek : resizeDuration;
    }
    function morphCurve(kind: string): int {
        return kind === "close" || kind === "resize" ? morphCloseEasing : morphEasing;
    }

    // Content during the morph: the old view fades out (linear), the new one fades in after contentDelay;
    // both move contentRise down, or contentSlide sideways on a panel switch, over contentMove
    readonly property int fadeOutDuration: fade(60)
    readonly property int fadeInDuration: fade(110)
    readonly property int contentDelay: fade(60)
    readonly property int contentMove: geometry(180)
    readonly property int contentRise: motion === "full" ? px(4) : 0
    // A same-size peek swapping content cross-fades in place
    readonly property int crossFadeDuration: fade(110)
    readonly property int contentSlide: motion === "full" ? px(12) : 0
    // The dock fades in with the bar, and out more slowly
    readonly property int dockFadeIn: fade(80)
    readonly property int dockFadeOut: fade(120)
    // Small things inside a view: dots, toggles, row highlights, a level peek's fill
    readonly property int quickDuration: fade(100)
    // Rows after one coming or going move over rowMove
    readonly property int rowMove: geometry(100)
    // A row lit to confirm its action before the island closes
    readonly property int flashDuration: fade(100)
    // The bell badge when something arrives while the island is open
    readonly property int pulseDuration: geometry(240)
    // A hover fill fades in, then out more slowly
    readonly property int hoverIn: fade(100)
    readonly property int hoverOut: fade(160)
    // The caption slot: clock and caption cross-fade with full motion only. The waits are hover intent,
    // unchanged by motion and speed: a caption after captionDelay of hover, the clock back captionReturn
    // after the hover ends.
    readonly property int captionFade: geometry(100)
    readonly property int captionDelay: 250
    readonly property int captionReturn: 400
    // Text too long for its room (ScrollingLabel) scrolls to its end and back with full motion only,
    // pausing scrollPause at each end, at scrollSpeed px a second
    readonly property bool textScroll: motion === "full"
    readonly property int scrollPause: geometry(1500)
    readonly property real scrollSpeed: px(30) * speed
    // The synth fades in when audio starts and out once silent
    readonly property int synthFadeIn: fade(400)
    readonly property int synthFadeOut: fade(1200)
    // Wheel over the dock, workspace dots or layout: one step per notch, then input is dropped for this
    // long so a fast spin or a touchpad flick doesn't race through
    readonly property int dockScrollGap: 150
    readonly property int workspaceScrollGap: dockScrollGap
    readonly property int layoutScrollGap: dockScrollGap
    // A danger button's (or power tile's) second click must come within this
    readonly property int confirmTimeout: 2000
    // A power tile held this long runs (power.confirm "hold"). A safety catch, not motion: island.speed
    // and island.motion don't change it.
    readonly property int holdTime: 600
    // The lock screen: the prompt coming up, a wrong password's shake (two shakes), the fade after unlock
    readonly property int lockPrompt: geometry(250)
    readonly property int lockPromptEasing: Easing.OutQuart
    readonly property int lockShakeDuration: geometry(320)
    readonly property int lockLeaveFade: fade(200)
}
