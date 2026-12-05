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
    property var results: []          // what this provider found for `resultsFor`
    property string resultsFor: ""

    function search(term, prefixed) { publish(term, []) }
    function activate(item) {}
    // Pass the term you searched for: late results for an older term are dropped.
    function publish(forTerm, items) {
        if (forTerm !== base.term) return
        base.resultsFor = forTerm
        base.results = items
    }
}
