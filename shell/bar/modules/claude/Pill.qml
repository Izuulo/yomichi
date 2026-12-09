// Two small rings side by side: Claude Code's 5 hour window and its weekly window. Amber from 75%, red from 90%.
import QtQuick
import qs.services
import qs.core

Pill {
    id: pill
    function tone(base, v) { const l = Claude.level(v); return l === 2 ? Config.colors.error : l === 1 ? "#f2b84b" : base }
    opacity: Claude.hasData ? 1 : 0.5
    padL: 10; padR: 10
    Ring { value: Claude.fiveHour; tone: pill.tone(Config.colors.primary, Claude.fiveHour); anchors.verticalCenter: parent.verticalCenter }
    Ring { value: Claude.week; tone: pill.tone(Config.colors.tertiary, Claude.week); anchors.verticalCenter: parent.verticalCenter }
}
