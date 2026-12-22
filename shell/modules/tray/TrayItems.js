// What the tray shows of its items, for Tray.qml and its gallery fixture. `firstLine` is
// Markup.firstLine: tooltips are markup.
.pragma library
.import "../../lib/Hide.js" as Hide

// The items whose id or title (any case) is not in `hide`. `all` is any list (the typed list has no
// JS array methods). Nothing hidden: titles aren't read (a title change would rebuild every icon and
// close an open tray menu).
function visible(all, hide) {
    if (hide.length === 0)
        return Array.from(all);
    return Array.from(all).filter(i => !Hide.named(hide, [i.id, i.title]));
}

// The title, else the tooltip title's first line, else the id
function name(item, firstLine) {
    return item.title || firstLine(item.tooltipTitle) || item.id;
}

// The tooltip description's first line, else a tooltip title that differs from name()
function detail(item, firstLine) {
    const line = firstLine(item.tooltipDescription);
    if (line !== "")
        return line;
    const titleLine = firstLine(item.tooltipTitle);
    return titleLine !== name(item, firstLine) ? titleLine : "";
}
