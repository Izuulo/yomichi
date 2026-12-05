// Lumen face: streams `lumen ask <question>` into Spotlight with numbered sources.
// Ctrl+Enter opens the saved chat in the Lumen window, Ctrl+C copies the answer, Enter retries after an error,
// Esc stops a running answer (SIGTERM, so it's saved as stopped) and then folds back to the search.
// lumen runs behind a small sh wrapper: Quickshell hard-kills a Process when its owner is destroyed (Spotlight
// reopening), and that kill must hit the wrapper, not lumen, so the turn still finishes and is saved.
// Everything from the web (answer, source titles and URLs) is untrusted: links open only if they are http(s),
// and source rows, the question and status lines are plain text.
import QtQuick
import QtQuick.Controls
import Quickshell.Io
import "lumen.js" as Lumen

FocusScope {
    id: face
    property var api: null
    property string arg: ""                 // the question (Spotlight hook 1)
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property string bin: api ? api.home + "/.local/bin/lumen" : "lumen"
    implicitWidth: 720
    implicitHeight: 520

    property var st: Lumen.initial()
    property bool gone: false               // it exited without a `saved` line
    property int exitCode: -1               // the wrapper's exit status (lumen's, or 127 when lumen is missing)
    property bool closing: false            // Esc while streaming: fold once saved
    property bool openWhenSaved: false      // Ctrl+Enter while streaming: open once saved
    readonly property bool streaming: proc.running && !st.saved
    readonly property bool notInstalled: gone && exitCode === 127 && st.phase === "starting"
    // Enter asks again after an error, or when the process went away without saving (not installed, crashed).
    readonly property bool canRetry: !proc.running && question !== "" && (st.phase === "error" || gone)
    // `sh -c`: $0 is lumen, $1 the question. A missing binary exits 127 with no output. setsid keeps lumen out of the
    // wrapper's session; the wrapper forwards TERM/INT, then waits until lumen is really gone and exits with its status.
    readonly property string wrapper: '[ -x "$0" ] || exit 127; setsid "$0" ask "$1" & p=$!; '
        + 'trap "kill -TERM $p" TERM INT; wait $p; s=$?; '
        + 'while kill -0 $p 2>/dev/null; do wait $p; s=$?; done; exit $s'
    readonly property string question: arg.trim()

    function ask() {
        if (!question || proc.running) return
        st = Lumen.initial(); gone = false; exitCode = -1
        proc.running = true
    }
    function stop() { if (proc.running) proc.signal(15) }
    function openInLumen() {
        if (streaming) { openWhenSaved = true; stop(); return }
        if (st.error && st.error.action === "settings") api.run([bin, "open", "--settings"])
        else if (st.conversation !== null) api.run([bin, "open", String(st.conversation)])
        else return
        api.close()
    }
    function openUrl(url) {
        if (Lumen.isWebUrl(url)) api.run(["xdg-open", url])
    }
    // A link from the rendered answer: lumen-cite:N (N is an existing source) or a web URL. Anything else is ignored.
    function openLink(link) {
        const m = /^lumen-cite:(\d+)$/.exec(link)
        if (m) {
            const n = Number(m[1])
            const s = n >= 1 ? st.sources[n - 1] : null
            if (s && typeof s === "object") openUrl(s.url)
            return
        }
        openUrl(link)
    }
    function onLine(line) {
        const ev = Lumen.parseLine(line)
        if (!ev) return
        st = Lumen.apply(st, ev)
        if (ev.type !== "saved") return
        if (closing) api.closeFace()
        else if (openWhenSaved) { openWhenSaved = false; openInLumen() }
    }

    Process {
        id: proc
        command: ["sh", "-c", face.wrapper, face.bin, face.question]
        stdout: SplitParser { onRead: data => face.onLine(data) }
        onExited: code => face.exitCode = code
        onRunningChanged: if (!running) {
            if (!face.st.saved) face.gone = true
            // Died without `saved`: there's no chat to open, so drop the pending Ctrl+Enter (the error line stays).
            if (face.openWhenSaved && face.st.conversation === null) face.openWhenSaved = false
        }
    }
    Timer { id: foldTimer; interval: 1000; onTriggered: face.api.closeFace() }
    Component.onCompleted: ask()
    // Spotlight reopening drops the face: ask lumen to stop so it's saved as stopped. Best effort only, since the
    // destruction kills the wrapper right away; lumen itself carries on and saves the turn.
    Component.onDestruction: stop()

    focus: true
    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier
        if (event.key === Qt.Key_Escape) {
            if (streaming) { closing = true; stop(); foldTimer.start() }
            else api.closeFace()
        } else if (ctrl && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            openInLumen()
        } else if (ctrl && event.key === Qt.Key_C) {
            if (st.text) api.copy(st.text)
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && canRetry) {
            if (!event.isAutoRepeat) ask()
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_PageDown) {
            flick.flick(0, -1200)
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_PageUp) {
            flick.flick(0, 1200)
        } else return
        event.accepted = true
    }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 10

        Text {
            width: parent.width
            textFormat: Text.PlainText
            text: face.question || "Type ? and a question in Spotlight to ask Lumen"
            color: face.c.on_surface
            font.family: face.font; font.pixelSize: 15; font.weight: Font.DemiBold
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
        }
        Text {
            width: parent.width
            textFormat: Text.PlainText
            visible: text !== ""
            text: face.notInstalled ? "Lumen isn't installed. Run scripts/lumen-install"
                : face.gone ? "Lumen stopped unexpectedly"
                : face.st.saved && face.st.conversation === null && face.st.phase !== "error" ? "Couldn't save this chat"
                : face.question ? Lumen.statusLine(face.st) : ""
            color: face.c.on_surface_variant
            font.family: face.font; font.pixelSize: 12
        }

        Flickable {
            id: flick
            width: parent.width
            height: parent.height - y - sourceList.height - footer.height - 2 * parent.spacing
            contentHeight: answer.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Text {
                id: answer
                width: flick.width - 12
                textFormat: face.st.phase === "error" ? Text.PlainText : Text.MarkdownText
                text: face.st.phase === "error" ? face.st.error.message
                    : Lumen.answerMarkdown(face.st.text, face.st.sources.length)
                color: face.st.phase === "error" ? face.c.on_surface_variant : face.c.on_surface
                linkColor: face.c.primary
                font.family: face.font; font.pixelSize: 13
                wrapMode: Text.Wrap
                onLinkActivated: link => face.openLink(link)
                HoverHandler { cursorShape: answer.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
            }
            // Follow the stream while the reader is at the bottom.
            onContentHeightChanged: if (face.streaming && contentY >= contentHeight - height - 60)
                contentY = Math.max(0, contentHeight - height)
        }

        Column {
            id: sourceList
            width: parent.width
            spacing: 2
            Repeater {
                model: face.st.sources.slice(0, 5)
                Text {
                    required property var modelData
                    required property int index
                    width: sourceList.width
                    textFormat: Text.PlainText
                    text: Lumen.sourceLabel(modelData, index)
                    visible: text !== ""
                    color: face.c.on_surface_variant
                    font.family: face.font; font.pixelSize: 11
                    elide: Text.ElideRight
                    MouseArea {
                        anchors.fill: parent
                        enabled: !!modelData && Lumen.isWebUrl(modelData.url)
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: face.openUrl(modelData.url)
                    }
                }
            }
        }

        Row {
            id: footer
            spacing: 14
            Text {
                id: openBtn
                readonly property bool can: face.streaming || face.st.conversation !== null
                    || (face.st.error !== null && face.st.error.action === "settings")
                visible: can
                text: (face.st.error && face.st.error.action === "settings" ? "Open Lumen settings" : "Open in Lumen") + "  Ctrl+Enter"
                color: face.c.primary
                font.family: face.font; font.pixelSize: 12
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: face.openInLumen() }
            }
            Text {
                visible: face.st.text !== ""
                text: "Copy  Ctrl+C"
                color: face.c.on_surface_variant
                font.family: face.font; font.pixelSize: 12
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: face.api.copy(face.st.text) }
            }
            Text {
                text: face.canRetry ? "Enter retry · Esc close" : "Esc close"
                color: face.c.outline
                font.family: face.font; font.pixelSize: 12
            }
        }
    }
}
