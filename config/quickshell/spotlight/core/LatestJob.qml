// Runs a command for the newest query only. While a run is going, newer requests wait, and only the
// newest of them runs next. The term is printed as the first output line, so a result can never be
// paired with the wrong term, whatever order Process's signals arrive in.
import QtQuick
import Quickshell.Io

Process {
    id: job
    signal result(string term, string output)
    property string pendingTerm: ""
    property var pendingArgv: null

    function request(term, argv) {
        pendingTerm = term
        pendingArgv = argv
        if (!running) next()
    }
    function next() {
        if (!pendingArgv) return
        const argv = pendingArgv
        pendingArgv = null
        command = ["sh", "-c", 'printf "%s\\n" "$1"; shift; exec "$@"', "sh", pendingTerm].concat(argv)
        running = true
    }
    stdout: StdioCollector {
        onStreamFinished: {
            const nl = text.indexOf("\n")
            job.result(nl < 0 ? text : text.slice(0, nl), nl < 0 ? "" : text.slice(nl + 1))
        }
    }
    onExited: next()
}
