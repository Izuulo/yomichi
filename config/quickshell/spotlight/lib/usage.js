.pragma library
// Frecency for results people open. usage = { key: { n: launches, t: lastLaunchMs } },
// saved by the core to ~/.cache/spotlight/usage.json.

function bump(usage, key, now) {
    const u = Object.assign({}, usage)
    const e = u[key] || { n: 0, t: 0 }
    u[key] = { n: e.n + 1, t: now }
    return u
}

// Added to a match score: up to 0.3, more for often and recently used.
function boost(usage, key, now) {
    const e = usage ? usage[key] : null
    if (!e) return 0
    const days = Math.max(0, (now - e.t) / 86400000)
    const recency = days < 1 ? 1 : days < 7 ? 0.6 : days < 30 ? 0.3 : 0.1
    return Math.min(0.3, (0.06 * Math.log2(1 + e.n) + 0.05) * recency)
}
