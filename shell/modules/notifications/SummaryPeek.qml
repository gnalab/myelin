pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.lib

// Summary peek content (kind "summary"): "4 new · App, App" over NotificationPeeks.collapsible,
// and the newest one's "Summary: body".
PeekContent {
    readonly property var collapsed: NotificationPeeks.collapsible
    readonly property NotificationEntry newest: NotificationPeeks.newest
    readonly property var apps: collapsed.map(e => e.appName).filter((a, i, all) => a !== "" && all.indexOf(a) === i)

    title: [collapsed.length + " new"].concat(apps.length > 0 ? [apps.join(", ")] : []).join(" · ")
    tabularTitle: true
    line: newest ? [newest.summary, Markup.plain(newest.body)].filter(t => t !== "").join(": ") : ""
    slotShown: false
}
