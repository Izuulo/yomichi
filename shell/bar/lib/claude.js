.pragma library
// Claude Code's rate limits, read from the statusline JSON that ari keeps in ~/.local/state/ari/sessions/<id>/usage.json.
// Pure functions (tested in tests/claude.test.mjs); services/Claude.qml polls the file and calls them.

// 0 normal, 1 amber (>= 75%), 2 red (>= 90%)
function level(v) { return v >= 0.9 ? 2 : v >= 0.75 ? 1 : 0 }

// usage.json text -> { fiveHour, week, fiveHourResets, weekResets } (used 0..1, resets in unix seconds, 0 = unknown), or null
function parse(text) {
    var rl
    try { rl = JSON.parse(text).rate_limits } catch (e) { return null }
    if (!rl) return null
    var five = rl.five_hour || {}, week = rl.seven_day || {}
    return {
        fiveHour: (five.used_percentage || 0) / 100, fiveHourResets: five.resets_at || 0,
        week: (week.used_percentage || 0) / 100, weekResets: week.resets_at || 0
    }
}

// a window whose reset time has passed starts over at 0
function current(used, resets, nowSec) { return resets && nowSec >= resets ? 0 : used }

function countdown(resets, nowSec) {
    if (!resets) return ""
    var s = resets - nowSec
    if (s <= 0) return "reset"
    var d = Math.floor(s / 86400), h = Math.floor(s / 3600) % 24, m = Math.floor(s / 60) % 60
    return d > 0 ? d + "d " + h + "h" : h > 0 ? h + "h " + m + "m" : m + "m"
}
