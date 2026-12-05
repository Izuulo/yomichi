.pragma library
// Merges every provider's results into what the panel shows: a Top Hit, then one section per group.
// groups: [{ plugin, section, order, weight, items: [{ id, title, score, noTop?, ... }] }]
// returns { items, rows, top }: items = flat selectable list (copies, + plugin, + top on the top hit);
// rows = [{ kind: "header", title } | { kind: "item", index }] with index into items; top = index or -1.
// The Top Hit is the first row, with no header above it (it is obvious what it is).

function merge(groups, opts) {
    const perSection = opts && opts.perSection ? opts.perSection : 5
    const minTop = opts && opts.minTop !== undefined ? opts.minTop : 0.5
    // A plugin's bad score (NaN, undefined, a string) must not poison sorting or the top hit: drop the row.
    groups = (groups || []).map(g => Object.assign({}, g, { items: (g.items || []).filter(it => it && Number.isFinite(it.score)) }))
    const sorted = groups.slice().sort((a, b) => (a.order === undefined ? 50 : a.order) - (b.order === undefined ? 50 : b.order))

    let best = null
    for (const g of sorted) for (const it of g.items || []) {
        const s = it.score * (g.weight || 1)
        if (!it.noTop && s >= minTop && (!best || s > best.s)) best = { g: g, it: it, s: s }
    }

    const items = [], rows = []
    let top = -1
    if (best) {
        top = 0
        items.push(Object.assign({}, best.it, { plugin: best.g.plugin, top: true }))
        rows.push({ kind: "item", index: 0 })
    }
    for (const g of sorted) {
        const list = (g.items || []).filter(it => !best || it !== best.it)
            .sort((a, b) => b.score - a.score).slice(0, perSection)
        if (!list.length) continue
        rows.push({ kind: "header", title: g.section })
        for (const it of list) {
            rows.push({ kind: "item", index: items.length })
            items.push(Object.assign({}, it, { plugin: g.plugin }))
        }
    }
    return { items: items, rows: rows, top: top }
}
