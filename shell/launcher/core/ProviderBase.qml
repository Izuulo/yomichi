// Base type for plugins/<id>/Provider.qml.
// Override search(term, prefixed) and activate(item); report results with publish(term, items).
// The core only calls search() when there is something to look for (a term, or this plugin's prefix).
import QtQuick
import Quickshell

Scope {
    id: base
    property string pluginId: ""
    property var manifest: ({})
    property var api: null
    property string term: ""          // set by the core before search()
    property bool prefixed: false
    // The term plus the query mode: "=pi" and "pi" have the same term but different keys, so a result
    // computed for one can never be shown for the other. Plugins whose output differs between the
    // prefixed and plain modes should pass queryKey (not term) to their job and to publish().
    readonly property string queryKey: (prefixed ? "\u0001" : "") + term
    property var results: []          // what this provider found for `resultsFor`
    property string resultsFor: ""    // the queryKey the results belong to

    function search(term, prefixed) { publish(term, []) }
    function activate(item) {}
    // Pass the term (or queryKey) you searched for: late results for an older query are dropped.
    // A plain term is accepted for the current term in either mode (backward compatible).
    function publish(forTerm, items) {
        if (forTerm !== base.queryKey && forTerm !== base.term) return
        base.resultsFor = base.queryKey
        base.results = items
    }
}
