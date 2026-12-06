.pragma library
// qalc turns plain words into units ("hello world" -> a physics answer), so only send it text that
// looks like a sum or a "<number> <unit> to <unit>" conversion. The "=" prefix skips this check.

const FUNCS = /\b(sqrt|cbrt|sin|cos|tan|asin|acos|atan|log|ln|exp|abs|round|floor|ceil|mod|pi|deg|rad|e)\b/gi
const CONVERT = /^-?\d[\d.,]*\s*[a-z°$€£¥µ]+\s+(to|in)\s+[a-z°$€£¥µ]+$/i

function looksLikeMath(s) {
    const t = (s || "").trim()
    if (t.length < 2 || !/\d/.test(t)) return false
    if (CONVERT.test(t)) return true
    if (!/[+\-*\/^%()×÷√!]/.test(t)) return false
    return !/[a-z]/i.test(t.replace(FUNCS, ""))
}

function cleanResult(out, input) {
    const r = (out || "").split("\n")[0].trim().replace(/\u2212/g, "-")   // qalc prints U+2212; copy a real minus
    if (!r) return null
    if (/^(error|warning)\b/i.test(r)) return null
    if (r.replace(/\s/g, "") === (input || "").replace(/\s/g, "")) return null
    return r
}
