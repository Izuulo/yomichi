// Pokémon party: owns the game state for as long as the Spotlight daemon runs (the only writer of the save).
// Loads ~/.local/state/yoru/party.json ($PARTY_STATE), syncs GitHub contributions every 15 min with `gh api graphql`,
// saves atomically with a daily backup (last 7), notifies level-ups / evolutions / badges, and publishes Pokédex and
// team rows. Every rule is in party.js; the face reaches this object through api.provider("party").
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "../../lib/match.js" as Match
import "party.js" as Party
import "dex.js" as Dex

ProviderBase {
    id: party
    readonly property string home: Quickshell.env("HOME")
    readonly property string savePath: Quickshell.env("PARTY_STATE") || home + "/.local/state/yoru/party.json"
    readonly property string saveDir: savePath.slice(0, savePath.lastIndexOf("/"))
    readonly property string backupDir: saveDir + "/party-backups"
    readonly property string cache: Quickshell.env("PARTY_CACHE") || home + "/.cache/yoru/pokemon"
    readonly property string fetchScript: Qt.resolvedUrl("scripts/party-fetch.mjs").toString().replace(/^file:\/\//, "")

    property var state: null
    property string status: "loading"          // loading | empty | ok | newer | broken
    property var dex: ({})
    readonly property bool hasDex: Object.keys(dex).length > 0
    property var days: ({})                     // the last calendar GitHub gave
    property int streak: 0
    property bool syncing: false
    property bool fetching: false
    property string fetchLine: ""
    property string notice: ""                  // a one-off message for the status line (restored backup, ...)
    property double now: Date.now()
    property double lastSyncMs: 0
    property bool authNotified: false
    property string lastBackup: ""
    property var pendingStart: null             // species waiting for today's baseline

    signal changed()                            // after every save (the face repaints)

    function today() { return Qt.formatDate(new Date(), "yyyy-MM-dd") }
    function name(m) { return Party.displayName(m, dex) }
    property var stills: ({})                   // ids whose sprite is only a .png (no animation upstream)
    function spriteFile(species, shiny) {
        return cache + "/" + (shiny ? "shiny" : "sprites") + "/" + species + (stills[species] && !shiny ? ".png" : ".gif")
    }
    function todayXp() {
        if (!state) return 0
        let c = days[today()] || 0
        if (today() === state.start) c = Math.max(0, c - state.baseline)
        return Math.floor(Party.dayXp(c, streak))
    }
    function ago(ms) {
        const min = Math.floor((now - ms) / 60000)
        if (min < 1) return "just now"
        if (min < 60) return min + " min ago"
        if (min < 48 * 60) return Math.floor(min / 60) + " h ago"
        return Math.floor(min / 1440) + " days ago"
    }
    readonly property string syncText: {
        if (status === "newer") return "Saved by a newer version: read-only"
        if (!state) return ""
        const parts = []
        if (syncing) parts.push("Syncing…")
        else if (state.lastSync) parts.push("Synced " + ago(Date.parse(state.lastSync)))
        else parts.push("Not synced yet")
        if (state.lastError) parts.push(state.lastError)
        else if (state.lastSync) parts.push("+" + todayXp().toLocaleString(Qt.locale("en_US"), "f", 0) + " XP today")
        parts.push("Exp. Share " + (state.expShare ? "on" : "off"))
        if (notice) parts.push(notice)
        return parts.join(" · ")
    }

    // ---- loading ----
    Component.onCompleted: mkdir.running = true
    Process {
        id: mkdir
        // FileView reports nothing for a file that isn't there, so ask first: no save is a new player.
        command: ["sh", "-c", 'mkdir -p -- "$1"; test -s "$2" && echo yes', "sh", party.saveDir, party.savePath]
        stdout: StdioCollector { onStreamFinished: if (text.trim() === "yes") saveFile.path = party.savePath; else party.loadText("") }
    }
    FileView {
        id: saveFile
        // path is set once the file is known to exist (or by the first save); saving sets it too.
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: party.loadText(text())
        onLoadFailed: err => party.loadText("")       // no file yet: a new player
    }
    function newSeed() { return Math.floor(Math.random() * 4294967296) }
    function loadText(text) {
        const r = Party.fromText(text, today(), Date.now(), newSeed())
        if (r.status === "broken") { status = "broken"; rescue.running = true; return }
        // A save from before the idle game: keep the v1 file next to it before the first v2 write replaces it.
        if (r.migrated) { keepV1.running = true; notice = "Save moved to version 2 (the old one is kept)" }
        status = r.status
        state = r.state
        changed()
        // Shinies whose sprite isn't fetched yet (the fetch skips the ones it has).
        const shinies = r.state ? r.state.team.concat(r.state.box).filter(m => m.shiny).map(m => m.species) : []
        if (shinies.length) { shinyProc.command = ["node", fetchScript, "--shiny", shinies.join(",")]; shinyProc.running = true }
    }
    Process {
        id: keepV1
        command: ["sh", "-c", 'cp -n -- "$1" "$1.v1-$(date +%s)"', "sh", party.savePath]
    }
    // A broken save is kept aside and the newest backup comes back.
    Process {
        id: rescue
        command: ["sh", "-c", 'cp -- "$1" "$1.broken-$(date +%s)"; ls -1t -- "$2"/party-*.json 2>/dev/null | head -n 1',
                  "sh", party.savePath, party.backupDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const file = text.trim()
                if (!file) { party.notify("Party", "The save was broken and there's no backup. It's kept as party.json.broken-*."); return }
                backupFile.path = file
            }
        }
    }
    FileView {
        id: backupFile
        blockLoading: true
        printErrors: false
        onLoaded: {
            const r = Party.fromText(text(), party.today(), Date.now(), party.newSeed())
            if (r.status !== "ok") { party.notify("Party", "The save and its newest backup are broken."); return }
            party.status = "ok"
            party.notice = "Restored the backup " + path.replace(/^.*party-|\.json$/g, "")
            party.notify("Party", "The save was broken; restored the backup from " + path.replace(/^.*party-|\.json$/g, "") + ".")
            party.save(r.state, [])
        }
    }

    FileView {
        id: dexFile
        path: party.cache + "/dex.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { party.dex = JSON.parse(text()) } catch (e) { party.dex = ({}) }
            stillsProc.running = true
        }
        onLoadFailed: err => party.dex = ({})
    }

    Process {
        id: stillsProc
        command: ["sh", "-c", 'cd -- "$1" 2>/dev/null && ls -1 -- *.png 2>/dev/null', "sh", party.cache + "/sprites"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = {}
                for (const f of text.split("\n")) if (f) s[parseInt(f)] = true
                party.stills = s
            }
        }
    }

    // ---- saving ----
    function save(next, events) {
        state = next
        if (status === "empty") status = "ok"
        if (status === "ok") {
            if (saveFile.path !== savePath) saveFile.path = savePath
            saveFile.setText(JSON.stringify(next, null, 1))
            if (lastBackup !== today()) {
                lastBackup = today()
                backup.running = false
                backup.running = true
            }
        }
        changed()
        if (events && events.length) announce(events)
        const shinies = []
        for (const e of events || []) {
            const m = memberByUid(e.uid)
            if (m && m.shiny && (e.type === "joined" || e.type === "evolved")) shinies.push(m.species)
        }
        if (shinies.length) { shinyProc.command = ["node", fetchScript, "--shiny", shinies.join(",")]; shinyProc.running = true }
    }
    Process {
        id: backup
        command: ["sh", "-c", 'mkdir -p -- "$1" && cp -- "$2" "$1/party-$3.json" && ls -1t -- "$1"/party-*.json | tail -n +8 | xargs -r rm --',
                  "sh", party.backupDir, party.savePath, party.today()]
    }
    Process {
        id: shinyProc
        environment: ({ PARTY_CACHE: party.cache })
        onExited: party.changed()
    }

    function memberByUid(uid) {
        if (!state) return null
        const f = Party.find(state, uid)
        return f ? state[f.where][f.index] : null
    }

    // ---- notifications: one per batch of events ----
    function notify(title, body, icon) {
        Quickshell.execDetached(["notify-send", "-a", "Party"].concat(icon ? ["-i", icon] : []).concat([title, body]))
    }
    function announce(events) {
        const lines = []
        const top = {}
        let icon = ""
        for (const e of events) if (e.type === "level") top[e.uid] = Math.max(top[e.uid] || 0, e.to)
        for (const e of events) {
            const m = memberByUid(e.uid)
            if (m && !icon) icon = spriteFile(m.species, false)
            if (e.type === "joined") lines.push((e.shiny ? "✨ A shiny " : "") + Party.speciesName(dex, e.species)
                                                + (e.shiny ? "" : " ") + " joined " + (e.where === "box" ? "(to the box)" : "the team") + "!")
            else if (e.type === "level" && top[e.uid] === e.to && m) lines.push(name(m) + " → Lv " + e.to)
            else if (e.type === "evolved") lines.push(Party.speciesName(dex, e.from) + " evolved into " + Party.speciesName(dex, e.to) + "!")
            else if (e.type === "canEvolve" && m) lines.push(name(m) + " is ready to evolve")
            else if (e.type === "badge") lines.push("New badge: " + e.name)
            else if (e.type === "rank") lines.push("You're now: " + e.name)
        }
        if (lines.length) notify("Party", lines.join("\n"), icon)
    }

    // ---- syncing with GitHub ----
    function syncNow() {
        if (!state || status !== "ok" || syncing) return
        syncing = true
        ghProc.command = ["timeout", "30", "gh", "api", "graphql", "-f", "query=" + Party.contributionQuery(state.start, today())]
        ghProc.running = true
    }
    function onFaceOpened() { if (now - lastSyncMs > 60000) syncNow() }
    function errorText(code, err) {
        if (code === 127) return "Install gh to earn XP"
        if (/auth login|401|Bad credentials|not logged/i.test(err)) return "Log in with gh auth login to earn XP"
        return "GitHub didn't answer"
    }
    Process {
        id: ghProc
        property string out: ""
        property string err: ""
        stdout: StdioCollector { onStreamFinished: ghProc.out = text }
        stderr: StdioCollector { onStreamFinished: ghProc.err = text }
        onExited: (code, st) => Qt.callLater(party.synced, code, ghProc.out, ghProc.err)
    }
    function synced(code, out, err) {
        syncing = false
        lastSyncMs = Date.now()
        if (!state || status !== "ok") return
        const cal = code === 0 ? Party.parseCalendar(out) : null
        if (!cal) {
            const msg = errorText(code, err)
            if (msg.indexOf("gh") >= 0 && !authNotified) { authNotified = true; notify("Party", msg + ".") }
            const s = JSON.parse(JSON.stringify(state))
            s.lastError = msg
            save(s, [])
            return
        }
        days = cal
        streak = Party.currentStreak(cal, state.start, today())
        const r = Party.sync(state, cal, dex, today())
        r.state.lastSync = new Date().toISOString()
        r.state.lastError = ""
        notice = ""
        save(r.state, r.events)
    }
    Timer { interval: 10000; running: party.status === "ok"; onTriggered: party.syncNow() }
    Timer { interval: 15 * 60000; running: party.status === "ok"; repeat: true; onTriggered: party.syncNow() }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: party.now = Date.now() }

    // ---- starting and joining ----
    // The first Pokémon: today's contributions so far are the baseline (they don't count). Without GitHub it's 0.
    function start(species) {
        if (state) return join(species)
        if (!Dex.canJoin(dex, species)) return Party.join({ team: [], box: [], seen: [], caught: [], nextUid: 1 }, species, dex, {}, today()).error || "Can't join"
        if (baseProc.running) return ""
        pendingStart = species
        baseProc.command = ["timeout", "20", "gh", "api", "graphql", "-f", "query=" + Party.contributionQuery(today(), today())]
        baseProc.running = true
        return ""
    }
    Process {
        id: baseProc
        property string out: ""
        stdout: StdioCollector { onStreamFinished: baseProc.out = text }
        onExited: (code, st) => Qt.callLater(party.started, code, baseProc.out)
    }
    function started(code, out) {
        const cal = code === 0 ? Party.parseCalendar(out) : null
        const species = pendingStart
        pendingStart = null
        if (species === null || state) return
        const r = Party.newGame(today(), cal ? (cal[today()] || 0) : 0, species, Party.roll(Math.random), dex, Date.now(), newSeed())
        if (r.error) { notice = r.error; return }
        status = "ok"
        save(r.state, r.events)
        syncNow()
    }
    function join(species) {
        if (!state) return start(species)
        if (status !== "ok") return "The save is read-only"
        const r = Party.join(state, species, dex, Party.roll(Math.random), today())
        if (r.error) return r.error
        save(r.state, r.events)
        return ""
    }
    // The face's actions: evolve, moveSlot, makeLeader, toBox, fromBox, rename, setExpShare. Returns an error or "".
    function act(fn, a, b) {
        if (!state) return "No team yet"
        if (status !== "ok") return "The save is read-only"
        let r
        if (fn === "evolve") r = Party.evolve(state, a, b, dex)
        else if (fn === "moveSlot") r = Party.moveSlot(state, a, b)
        else if (fn === "makeLeader") r = Party.makeLeader(state, a)
        else if (fn === "toBox") r = Party.toBox(state, a)
        else if (fn === "fromBox") r = Party.fromBox(state, a)
        else if (fn === "rename") r = Party.rename(state, a, b)
        else if (fn === "setExpShare") r = Party.setExpShare(state, a)
        else return "Unknown action"
        if (r.error) return r.error
        save(r.state, r.events)
        return ""
    }

    // ---- downloading the Pokédex ----
    function fetchData() {
        if (fetching) return
        fetching = true
        fetchLine = "Starting…"
        fetchProc.running = true
    }
    Process {
        id: fetchProc
        command: ["node", party.fetchScript]
        environment: ({ PARTY_CACHE: party.cache })
        stdout: SplitParser { onRead: line => party.fetchLine = line }
        onExited: (code, st) => {
            party.fetching = false
            if (code !== 0 && party.fetchLine.indexOf("missing") < 0) party.fetchLine = "The download failed (no network?). Enter tries again."
            dexFile.reload()
        }
    }

    // ---- Spotlight results ----
    function where(id) {
        if (!state) return Dex.canJoin(dex, id) ? "can join" : ""
        if (state.team.some(m => m.species === id)) return "in your team"
        if (state.box.some(m => m.species === id)) return "in your box"
        const e = dex[id]
        if (e && e.from) return "evolves from " + Dex.name(dex, e.from)
        return "can join"
    }
    function typesText(id) {
        const e = dex[id]
        return e ? e.types.map(t => t.charAt(0).toUpperCase() + t.slice(1)).join(" · ") : ""
    }
    function memberRow(m, i, score) {
        return { id: "party:m:" + m.uid, title: name(m), icon: spriteFile(m.species, m.shiny), score: score,
                 subtitle: "Lv " + m.level + " · " + typesText(m.species) + (i === 0 ? " · leader" : i < 0 ? " · box" : ""),
                 face: "party", faceArg: (i < 0 ? "box:" : "team:") + m.uid, uid: m.uid, species: m.species }
    }
    function dexRow(id, score, extra) {
        return Object.assign({ id: "party:dex:" + id, title: Dex.name(dex, id), icon: spriteFile(id, false),
                               subtitle: Dex.number(id) + " · " + typesText(id) + (where(id) ? " · " + where(id) : ""),
                               score: score, face: "party", faceArg: "dex:" + id, species: id }, extra || {})
    }
    function search(term, prefixed) {
        const q = term.trim()
        const out = []
        if (prefixed && !q) {
            if (!state) out.push({ id: "party:start", title: "Choose your first Pokémon", subtitle: "Start your party",
                                   glyph: String.fromCodePoint(0xF041D), score: 1, face: "party", faceArg: "dex" })
            else state.team.forEach((m, i) => out.push(memberRow(m, i, 1 - i * 0.01)))
            publish(queryKey, out)
            return
        }
        // ":fire": members of that type, then the Pokédex's, before the name matches
        const type = prefixed ? Dex.typeOf(q) : ""
        if (type) {
            if (state) {
                const has = m => (dex[m.species] ? dex[m.species].types : []).indexOf(type) >= 0
                state.team.forEach((m, i) => { if (has(m)) out.push(memberRow(m, i, 0.96 - i * 0.001)) })
                state.box.forEach((m, i) => { if (has(m)) out.push(memberRow(m, -1, 0.95 - i * 0.001)) })
            }
            const shownT = out.map(r => r.species)
            Dex.byType(dex, type, 40).forEach((r, i) => { if (shownT.indexOf(r.id) < 0) out.push(dexRow(r.id, 0.9 - i * 0.001)) })
            publish(queryKey, out)
            return
        }
        if (prefixed && state) {
            state.team.forEach((m, i) => {
                const s = Match.best(q, [m.nickname, Dex.name(dex, m.species)])
                if (s > 0.5) out.push(memberRow(m, i, Math.min(1, s + 0.02)))
            })
            state.box.forEach(m => {
                const s = Match.best(q, [m.nickname, Dex.name(dex, m.species)])
                if (s > 0.5) out.push(memberRow(m, -1, s))
            })
        }
        const shown = out.map(r => r.species)          // a matched member stands for its species
        for (const r of Dex.search(dex, q, prefixed ? 12 : 3)) {
            if (shown.indexOf(r.id) >= 0) continue
            if (prefixed) out.push(dexRow(r.id, r.score))
            else if (r.score >= 0.9) out.push(dexRow(r.id, r.score * 0.5, { noTop: true }))
        }
        publish(queryKey, out)
    }
    // Spotlight opens the face on Enter; this runs for Ctrl+Enter: a Pokédex row that may join, joins.
    function activate(item, mods) {
        if (item && item.species && !item.uid && Dex.canJoin(dex, item.species)) {
            const err = join(item.species)
            if (err) notify("Party", err)
        }
    }

    // ---- testing without the face: qs -c spotlight ipc call party <fn> ----
    IpcHandler {
        target: "party"
        function sync(): void { party.syncNow() }
        function status(): string { return party.syncText }
        function start(species: int): string { return party.start(species) }
        function dump(): string {
            const s = party.state
            return JSON.stringify({
                status: party.status, hasDex: party.hasDex, syncing: party.syncing, streak: party.streak,
                team: s ? s.team.map(m => [party.name(m), m.level, m.species, m.waiting]) : [],
                box: s ? s.box.length : 0, xpHanded: s ? s.xpHanded : 0, contributions: s ? s.contributions : 0,
                lastSync: s ? s.lastSync : "", lastError: s ? s.lastError : "", save: party.savePath
            })
        }
    }
}
