// Web: which browser opens links and web searches (shortcuts too), and which search engine "Search the web" uses.
import QtQuick
import "../../lib/settings.js" as Settings

FocusScope {
    id: tab
    property var face: null
    readonly property var c: face ? face.c : ({})
    readonly property string font: face ? face.font : ""
    readonly property var web: face && face.settings ? face.settings.web : ({ browser: "", engine: "" })
    readonly property var browsers: Settings.browsers()
    readonly property var engines: Settings.engines()
    readonly property int browserPreset: browsers.findIndex(b => b.cmd === web.browser)
    readonly property int enginePreset: engines.findIndex(e => e.url === web.engine)
    property bool customBrowser: false
    property bool customEngine: false
    Component.onCompleted: {
        customBrowser = browserPreset < 0
        customEngine = enginePreset < 0
        bField.text = web.browser
        eField.text = web.engine
    }
    readonly property int browserIdx: customBrowser ? browsers.length : browserPreset
    readonly property int engineIdx: customEngine ? engines.length : enginePreset
    readonly property var rows: ["browser"].concat(customBrowser ? ["browserCmd"] : [], ["engine"], customEngine ? ["engineUrl"] : [])
    property int current: 0
    readonly property string row: rows[Math.min(current, rows.length - 1)]
    property string browserError: ""
    property string engineError: ""

    function focusRow(i) {
        current = (i + rows.length) % rows.length
        const r = rows[current]
        if (r === "browserCmd") bField.focusIn()
        else if (r === "engineUrl") eField.focusIn()
        else tab.forceActiveFocus()
    }
    function pickBrowser(i) {
        if (i < browsers.length) { customBrowser = false; browserError = ""; face.set("web.browser", browsers[i].cmd) }
        else { customBrowser = true; bField.text = web.browser }
    }
    function pickEngine(i) {
        if (i < engines.length) { customEngine = false; engineError = ""; face.set("web.engine", engines[i].url) }
        else { customEngine = true; eField.text = web.engine }
    }
    function saveBrowser() {
        const t = bField.text.trim()
        if (!t) { browserError = "Enter the command that opens a URL, e.g. flatpak run org.mozilla.firefox"; return false }
        browserError = ""
        face.set("web.browser", t)
        return true
    }
    function saveEngine() {
        const t = eField.text.trim()
        if (!/^https?:\/\//.test(t) || t.indexOf("{query}") < 0) { engineError = "Needs to start with http(s):// and contain {query}"; return false }
        engineError = ""
        face.set("web.engine", t)
        return true
    }
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Down || (k === Qt.Key_Tab && !event.modifiers)) focusRow(current + 1)
        else if (k === Qt.Key_Up) focusRow(current - 1)
        else if (k === Qt.Key_Left || k === Qt.Key_Right) {
            const d = k === Qt.Key_Left ? -1 : 1
            if (row === "browser") pickBrowser((browserIdx + d + browsers.length + 1) % (browsers.length + 1))
            else if (row === "engine") pickEngine((engineIdx + d + engines.length + 1) % (engines.length + 1))
            else return
        } else return
        event.accepted = true
    }

    Column {
        width: parent.width
        spacing: 6
        SettingRow {
            width: parent.width; c: tab.c; font: tab.font
            on: tab.row === "browser"
            label: "Browser"
            note: "Opens shortcuts, URLs and web searches"
            onClicked: tab.focusRow(0)
            Choice {
                c: tab.c; font: tab.font
                options: tab.browsers.map(b => b.name).concat(["Custom"])
                index: tab.browserIdx
                onPicked: i => { tab.focusRow(0); tab.pickBrowser(i) }
            }
        }
        Field {
            id: bField
            visible: tab.customBrowser
            width: parent.width; c: tab.c; font: tab.font
            label: "Command"; placeholder: "flatpak run org.mozilla.firefox   (Enter saves)"
            onFocused: tab.current = tab.rows.indexOf("browserCmd")
            onSubmit: if (tab.saveBrowser()) tab.focusRow(tab.current + 1)
            onNavigate: d => { tab.saveBrowser(); tab.focusRow(tab.current + d) }
            onTabbed: { tab.saveBrowser(); tab.focusRow(tab.current + 1) }
            onCancel: { text = tab.web.browser; tab.browserError = ""; tab.forceActiveFocus() }
        }
        Text {
            visible: !!tab.browserError
            leftPadding: 14
            text: tab.browserError
            color: tab.c.error
            font.family: tab.font
            font.pixelSize: 12
        }
        SettingRow {
            width: parent.width; c: tab.c; font: tab.font
            on: tab.row === "engine"
            label: "Search engine"
            note: "For “Search the web” and the ! prefix"
            onClicked: tab.focusRow(tab.rows.indexOf("engine"))
            Choice {
                c: tab.c; font: tab.font
                options: ["Brave", "DuckDuckGo", "Google", "Kagi", "Custom"]
                index: tab.engineIdx
                onPicked: i => { tab.focusRow(tab.rows.indexOf("engine")); tab.pickEngine(i) }
            }
        }
        Field {
            id: eField
            visible: tab.customEngine
            width: parent.width; c: tab.c; font: tab.font
            label: "Search URL"; placeholder: "https://example.com/search?q={query}   (Enter saves)"
            onFocused: tab.current = tab.rows.indexOf("engineUrl")
            onSubmit: if (tab.saveEngine()) tab.focusRow(tab.current + 1)
            onNavigate: d => { tab.saveEngine(); tab.focusRow(tab.current + d) }
            onTabbed: { tab.saveEngine(); tab.focusRow(tab.current + 1) }
            onCancel: { text = tab.web.engine; tab.engineError = ""; tab.forceActiveFocus() }
        }
        Text {
            visible: !!tab.engineError
            leftPadding: 14
            text: tab.engineError
            color: tab.c.error
            font.family: tab.font
            font.pixelSize: 12
        }
        Text {
            width: parent.width
            leftPadding: 14
            topPadding: 8
            wrapMode: Text.WordWrap
            text: "Now: " + tab.web.browser + "  →  " + Settings.engineName(tab.web.engine)
            color: Qt.alpha(tab.c.on_surface_variant, 0.8)
            font.family: tab.font
            font.pixelSize: 11
        }
    }
}
