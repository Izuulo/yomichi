// Bell: 󰂚, 󰂞 with unread ones, 󰂛 with Do Not Disturb. Right click = Do Not Disturb.
import QtQuick
import qs.services
import qs.core

Pill {
    fg: Notifs.unread > 0 ? Config.colors.primary : Config.colors.on_surface_variant
    onRightClicked: Notifs.setDnd(!Notifs.dnd)
    Label {
        text: String.fromCodePoint(Notifs.dnd ? 0xF009B : Notifs.unread > 0 ? 0xF009E : 0xF009A) + (Notifs.unread > 0 ? "\u2002\u2009" + Notifs.unread : "")
        color: parent.parent.fg
    }
}
