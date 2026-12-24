pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.settings

// Time and date in the clock.time and clock.date formats, and the bar's clock.bar text
Singleton {
    id: root

    // Then the clock ticks every second
    readonly property bool seconds: showsSeconds(Settings.values.clock.time) || showsSeconds(Settings.values.clock.date)

    // For "x min ago" texts: changes once a minute, also while the clock ticks seconds
    readonly property date now: seconds ? minutes.date : clock.date
    readonly property string time: Qt.formatDateTime(clock.date, Settings.values.clock.time)
    readonly property string date: Qt.formatDateTime(clock.date, Settings.values.clock.date)
    readonly property string bar: Settings.values.clock.bar.split("{time}").join(time).split("{date}").join(date)
    // The clock's caption: the full date and the ISO week
    readonly property string longDate: Qt.formatDateTime(clock.date, "dddd d MMMM")
    readonly property int week: isoWeek(clock.date)

    // ISO 8601: the week with the year's first Thursday is week 1
    function isoWeek(d: var): int {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7));
        const start = Date.UTC(t.getUTCFullYear(), 0, 1);
        return Math.ceil(((t.getTime() - start) / 86400000 + 1) / 7);
    }

    // An `s` outside quoted text (Qt prints text in single quotes as it is)
    function showsSeconds(format: string): bool {
        return format.replace(/'[^']*'/g, "").includes("s");
    }

    SystemClock {
        id: clock
        precision: root.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    // Behind `now` while the one above ticks seconds
    SystemClock {
        id: minutes
        enabled: root.seconds
        precision: SystemClock.Minutes
    }
}
