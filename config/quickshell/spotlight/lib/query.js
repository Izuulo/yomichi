.pragma library
// "=2+2" -> { plugin: "calc", prefix: "=", term: "2+2" }; prefixes = { char: pluginId }

function parse(text, prefixes) {
    const raw = text || ""
    const first = raw.charAt(0)
    if (first && prefixes && Object.prototype.hasOwnProperty.call(prefixes, first))
        return { plugin: prefixes[first], prefix: first, term: raw.slice(1).trim() }
    return { plugin: "", prefix: "", term: raw.trim() }
}
