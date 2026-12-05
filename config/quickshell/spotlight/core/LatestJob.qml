// Runs a command for the newest query only. A newer request kills the run in progress (the newest
// request wins) and then runs. Every run is also capped by `timeout` (limit seconds), so a runaway qalc or a
// `head` on a FIFO cannot hold the job. The term is printed as the first output line, together with a
// generation number, so a result can never be paired with the wrong term, and the output of a run that
// was killed or superseded is never emitted.
import QtQuick
import Quickshell.Io

Process {
    id: job
    signal result(string term, string output)
    property int limit: 3          // seconds
    property string pendingTerm: ""
    property var pendingArgv: null
    property int gen: 0               // generation of the run in progress / last started

    function request(term, argv) {
        pendingTerm = term
        pendingArgv = argv
        if (running) { gen++; running = false }   // onExited starts the newest request
        else next()
    }
    // Forget anything queued and discard the running job's output.
    function cancel() {
        pendingArgv = null
        gen++
        if (running) running = false
    }
    function next() {
        if (!pendingArgv) return
        const argv = pendingArgv
        pendingArgv = null
        gen++
        command = ["sh", "-c", 'printf "%s\\n" "$1:$2"; shift 2; exec timeout -k 1 "$@"', "sh", String(gen), pendingTerm,
                   String(limit)].concat(argv)
        running = true
    }
    stdout: StdioCollector {
        onStreamFinished: {
            const nl = text.indexOf("\n")
            const head = nl < 0 ? text : text.slice(0, nl)
            const colon = head.indexOf(":")
            if (colon < 0 || Number(head.slice(0, colon)) !== job.gen) return   // killed or superseded run
            job.result(head.slice(colon + 1), nl < 0 ? "" : text.slice(nl + 1))
        }
    }
    onExited: next()
}
