.pragma library
// Fuzzy match score in [0, 1]; 0 = no match.
// exact 1 > prefix 0.9+ > word start 0.75+ > initials 0.7 > substring 0.55+ > subsequence <= 0.4

function score(query, text) {
    const q = (query || "").toLowerCase().trim()
    const t = (text || "").toLowerCase()
    if (!q || !t) return 0
    if (t === q) return 1
    if (t.startsWith(q)) return 0.9 + 0.09 * (q.length / t.length)
    const words = t.split(/[\s\-_./;,:]+/).filter(w => w)
    if (words.some(w => w.startsWith(q))) return 0.75 + 0.05 * (q.length / t.length)
    if (words.map(w => w[0]).join("").startsWith(q)) return 0.7
    if (t.indexOf(q) >= 0) return 0.55 + 0.05 * (q.length / t.length)
    let from = 0, last = -1, gaps = 0
    for (const ch of q) {
        const f = t.indexOf(ch, from)
        if (f < 0) return 0
        if (last >= 0 && f > last + 1) gaps++
        last = f
        from = f + 1
    }
    return Math.max(0.05, 0.4 - 0.05 * gaps)
}

// Best score over several fields (name first); fields after the first count 0.8.
function best(query, fields) {
    let s = 0
    for (let i = 0; i < fields.length; i++) {
        if (!fields[i]) continue
        s = Math.max(s, score(query, fields[i]) * (i === 0 ? 1 : 0.8))
    }
    return s
}
