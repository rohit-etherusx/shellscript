pragma Singleton

import Quickshell

Singleton {
    property alias enabled: clock.enabled
    readonly property date date: clock.date ?? new Date()
    readonly property int hours: clock.hours ?? 0
    readonly property int minutes: clock.minutes ?? 0
    readonly property int seconds: clock.seconds ?? 0

    function format(fmt: string): string {
        return Qt.formatDateTime(clock.date, fmt);
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
}
