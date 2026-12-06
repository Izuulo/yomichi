.pragma library
// "github.com" -> "https://github.com"; "rust traits" -> "" (search it instead).

function toUrl(text) {
    const t = (text || "").trim()
    if (!t || /\s/.test(t)) return ""
    if (/^[a-z][a-z0-9+.-]*:\/\/\S+$/i.test(t)) return t
    // local servers: plain http
    if (/^(localhost|\d{1,3}(\.\d{1,3}){3})(:\d+)?(\/\S*)?$/i.test(t)) return "http://" + t
    // a dotted name ending in a 2+ letter TLD, optional port and path
    if (/^([a-z0-9-]+\.)+[a-z]{2,}(:\d+)?(\/\S*)?$/i.test(t)) return "https://" + t
    return ""
}
