import QtQuick
import qs.services
import qs.core

Pill {
    fg: Net.active ? Config.colors.secondary : Config.colors.error
    Label { text: Net.label; color: parent.parent.fg }
}
