# Design rules

Every surface is built from shared pieces, and the layout follows one set of rules everywhere. When
something is off by a pixel, a piece answers wrongly: fix that piece, never the view. The `qmllint` check
enforces rule 1.

Sizes are in design px: `island.scale` 1.0, the number written inside `Theme.px()`. Values in brackets are
what that comes to on screen at the default scale, 1.15 (with `fonts.size` 12, its default).

## The rules

1. **A view only places pieces and gives them data and actions.** A view is every file under `modules/`
   and `panels/`, the bar parts, `BarView`, `RestView`, `PeekView`, `DockItem`, `BarPart`,
   `SharedPanelView` and `lock/LockContent`. A view contains none of these:
   - `spacing`, margins or `padding`. A delegate's `width: ListView.view.width` binding is fine.
   - `height`, `width`, `implicitHeight` or `implicitWidth`, except bindings to a child's own size; no
     `Layout.preferred*`, `Layout.maximum*` or `Layout.minimum*` size.
   - `RowLayout`, `ColumnLayout`, `Row`, `Column`, `GridLayout`, `Rectangle` or `Text`.
   - `font.*` on a Label, or `size:` on a control or piece.
   - A `component X: <layout or visual>` that draws something a piece should draw.

   A surface that is a piece of its own (the lock's column, the bar's frame, one dock icon) is an exception
   listed in `nix/qmllint.sh` with its reason.
2. **The container decides placement, size and separators.** A Form sizes its controls, a header sizes its
   tabs, and the body places Dividers between groups. Controls and Sections never ask.
3. **One design per kind.** Every drawn thing is a named piece: a vertical rule, a count badge, a state
   word, a strip frame, a play button. A one-off is a listed exception, with a reason.
4. **One grid.** At 1.15:
   - The lead box sits at `panelPadding + rowPadding` (24).
   - The text column sits at `panelPadding + rowPadding + rowIconSize + rowPadding` (59).
   - Every end value and end control ends at `panelPadding + rowPadding` from the right (24).
   - Every row piece (ItemRow, LevelRow, PanelHeader, Section title, FormRow label, MenuRow) builds its
     columns from these same tokens.
5. **One vertical rhythm.** At 1.15:
   - `panelPadding` (12) from the frame.
   - The header, then its line, then `groupGap` (9) before the body.
   - Rows `rowGap` (2) apart, and groups `groupGap` (9) apart.
   - A Divider is `groupGap`, a 1 px line, then `groupGap`.
   - A section title is `headerHeight` (28), then `rowGap` before its rows.
   - The footer comes `groupGap` (9) under the body.
6. **One list.**
   - Every list is a `ListBox`: rows, or Boxes as items.
   - The panel shares the room at rest between its lists.
   - A list is never shorter than two and a half of its items while it has that many.
   - Past its room a list takes all of it; the fade and the scroll lane show that there is more.
   - A move key goes item to item.
7. **Sizes built from what they centre.** A container's size is the thing it centres plus twice a rounded
   inset, so centring lands on a whole pixel at every scale.
8. **Text through roles.**
   - A Label gets a role, never a size or a weight.
   - A role resolves through the scale of the surface it is on: `island.scale` on the island, the lock's
     unit on the lock.
   - Every role has a fixed line box.
9. **One name per value.** There's one token per role, and no aliases.

Three more, for every panel:

- **The three gaps.** `rowGap` between lines of one thing, `lineGap` between controls in one line,
  `groupGap` between things. A piece's own padding stays the piece's (`rowPadding`, a Box's inset,
  `panelPadding`).
- **The maximum.** Every full panel is exactly `panelMaxHeight`; past its room a list takes all of the room.
- **The header edge.** Every header ends on one hairline at its bottom edge, followed by `groupGap`. A
  footer has the same line on its top edge. A body's first group never has a Divider above it.

## Values

From `shell/theme/Theme.qml`; `unit` is `fonts.size`.

| Token | Value | Notes |
|---|---|---|
| `panelPadding` | 10 (12) | from the frame |
| `rowPadding` | 10 (12) | the row's inset, both sides |
| `rowIconSize` | 20 (23) | the lead box; also a notification's picture, everywhere |
| `rowInset` | `round((px(2.85·unit) − rowIconSize) / 2)`, 7 (8) | above and below the lead |
| `rowHeight` | `rowIconSize + 2·rowInset`, 34 (39) | |
| `rowHeightTall` | `rowHeight + 2·round((px(3.85·unit) − rowHeight) / 2)`, 46 (53) | |
| `controlHeight` | `rowHeight − 2·px(6)`, 22 (25) | buttons, icon buttons, segments |
| `switchHeight` | `rowHeight − 2·px(8)`, 18 (21) | |
| `formHeight` | `controlHeight + 2·px(3)`, 28 (31) | a boxed field and the controls beside it |
| `headerHeight` | 24 (28) | a section title's line |
| `menuRowHeight` | 30 (35) | menus, denser on purpose |
| `rowGap` | 2 (2) | lines of one thing: a title and its second line, a level and its value, rows of a list |
| `lineGap` | 6 (7) | controls in one line: buttons, chips, tiles, swatches |
| `groupGap` | 8 (9) | things: a header and what follows, the parts of a card, sections, Boxes in a list, a Divider above and below, the body and the footer |
| `ringRoom` | `focusRingWidth + focusRingGap`, 4 | the Strip |
| `barGap` | 12 (14) | between the bar's parts |
| `panelMinHeight` | `max(2·panelPadding + tileHeight, px(island.minHeight))`, 80 (93) | `island.minHeight` 0 by default; never past `panelMaxHeight` |
| `panelMaxHeight` | `round(0.55 · screen height)`, 594 on 1080 | every full panel is exactly this |
| dock glyph | `iconMedium`, 14 (16) | |
