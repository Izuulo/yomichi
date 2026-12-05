// Sums and unit conversions through qalc. Only runs on text that looks like maths (qalc turns words into
// units), unless the "=" prefix is used. Enter copies the answer.
import QtQuick
import "../../core"
import "../../lib/calc.js" as Calc

ProviderBase {
    id: calc
    function search(term, prefixed) {
        if (!term || (!prefixed && !Calc.looksLikeMath(term))) {
            job.cancel()                  // a queued or running qalc for the old text is no longer wanted
            publish(calc.queryKey, [])
            return
        }
        // The job term is the queryKey, so "=pi" and "pi" never share a result.
        job.request(calc.queryKey, ["qalc", "-t", "--", term])
    }
    function activate(item) { api.copy(item.title) }

    LatestJob {
        id: job
        onResult: (key, output) => {
            const term = key.replace(/^\u0001/, "")
            // Re-check on arrival: still the current query, and still something that qualifies.
            if (key !== calc.queryKey || (!calc.prefixed && !Calc.looksLikeMath(term))) return
            const r = Calc.cleanResult(output, term)
            calc.publish(key, r === null ? [] : [{
                id: "calc:" + term, title: r, subtitle: term + " =", icon: "accessories-calculator", glyph: String.fromCodePoint(0xF00EC),
                detail: "Enter copies the result", score: 1 }])
        }
    }
}
