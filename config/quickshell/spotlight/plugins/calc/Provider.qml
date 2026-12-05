// Sums and unit conversions through qalc. Only runs on text that looks like maths (qalc turns words into
// units), unless the "=" prefix is used. Enter copies the answer.
import QtQuick
import "../../core"
import "../../lib/calc.js" as Calc

ProviderBase {
    id: calc
    function search(term, prefixed) {
        if (!term || (!prefixed && !Calc.looksLikeMath(term))) { publish(term, []); return }
        job.request(term, ["qalc", "-t", "--", term])
    }
    function activate(item) { api.copy(item.title) }

    LatestJob {
        id: job
        onResult: (term, output) => {
            const r = Calc.cleanResult(output, term)
            calc.publish(term, r === null ? [] : [{
                id: "calc:" + term, title: r, subtitle: term + " =", glyph: String.fromCodePoint(0xF00EC),
                detail: "Enter copies the result", score: 1 }])
        }
    }
}
