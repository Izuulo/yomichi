// Bluetooth: 󰂯 (off: 󰂲, connected: 󰂱 + battery %). Hidden without an adapter. Right click = power on/off.
import QtQuick
import qs.services
import qs.core

Pill {
    shown: Bt.present
    fg: Bt.connected.length ? Config.colors.primary : Config.colors.on_surface_variant
    onRightClicked: Bt.setOn(!Bt.on)
    Label {
        text: String.fromCodePoint(!Bt.on ? 0xF00B2 : Bt.connected.length ? 0xF00B1 : 0xF00AF) + (Bt.battery >= 0 ? "\u2002\u2009" + Bt.battery + "%" : "")
        color: parent.parent.fg
    }
}
