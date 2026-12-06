// 󰃭 Sat 05 Dec   17:50, like waybar's clock.
import QtQuick
import Quickshell
import qs.services
import qs.core

Pill {
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Label { text: String.fromCodePoint(0xF00ED) + "\u2002\u2009" + Qt.formatDateTime(clock.date, "ddd dd MMM   HH:mm") }
}
