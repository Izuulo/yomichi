// Pokémon party: owns the game state for as long as the Spotlight daemon runs (the only writer of the save).
// The idle game (idle.js) advances it every minute while Spotlight runs; shop.js and gym.js are the face's actions.
// Loads ~/.local/state/yomichi/party.json ($PARTY_STATE), syncs GitHub contributions every 15 min with `gh api graphql`,
// saves atomically with a daily backup (last 7), notifies level-ups / evolutions / badges, and publishes Pokédex and
// team rows. Every rule is in party.js; the face reaches this object through api.provider("party").
// Two saves: the real one and a test one (party-test.json, with cheats from cheats.js, no GitHub, no backups). The
// active one is kept in party-slot next to the save; while it's "test", savePath is never the real file.
// Battles (milestone B1): moves.json next to dex.json, turn logs in party-fights.json / party-test-fights.json (fights.js).
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "../../lib/match.js" as Match
import "party.js" as Party
import "box.js" as Box
import "dex.js" as Dex
import "idle.js" as Idle
import "shop.js" as Shop
import "gym.js" as Gym
import "routes.js" as Routes
import "cheats.js" as Cheats
import "tactics.js" as Tactics
import "fights.js" as Fights
import "moves.js" as Moves

ProviderBase {
    id: party
    readonly property string home: Quickshell.env("HOME")
    readonly property string realPath: Quickshell.env("PARTY_STATE") || home + "/.local/state/yomichi/party.json"
    readonly property string saveDir: realPath.slice(0, realPath.lastIndexOf("/"))
    property string slot: "real"                // real | test (party-slot, read before the first load)
    readonly property bool isTest: slot === "test"
    readonly property string savePath: Party.slotPath(realPath, slot)
    readonly property string slotPath: saveDir + "/party-slot"
    readonly property string archiveDir: saveDir + "/party-archive"
    readonly property string backupDir: saveDir + "/party-backups"
    readonly property string cache: Quickshell.env("PARTY_CACHE") || home + "/.cache/yomichi/pokemon"
    readonly property string fetchScript: Qt.resolvedUrl("scripts/party-fetch.mjs").toString().replace(/^file:\/\//, "")

    property var state: null
    property string status: "loading"          // loading | empty | ok | newer | broken
    property var dex: ({})
    readonly property bool hasDex: Object.keys(dex).length > 0
    property var moves: ({})                    // moves.json: { id: { name, type, cat, power, acc, pp, … } }
    property var fights: ({})                   // the fights file (fights.js): turn logs for the match view
    readonly property string fightsPath: savePath.replace(/\.json$/, "-fights.json")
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
    property var lastEvent: null                // the newest encounter / catch / egg of the last tick (the bar's scene)
    property var lastBattle: null               // the last gym battle's journal entry (the Battle tab)
    property double lastTickRun: 0
    property int loadGen: 0                     // counts loads: a GitHub answer for an earlier load is dropped
    property var archives: []                   // copies of the real save in party-archive/: { file, stamp, level, lead }, newest first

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
    // The slot comes first: the first load must already read the right file.
    Component.onCompleted: slotRead.running = true
    Process {
        id: slotRead
        command: ["cat", party.slotPath]
        stdout: StdioCollector {
            onStreamFinished: {
                party.slot = Party.parseSlot(text)
                mkdir.running = true
                if (!party.isTest) party.refreshArchives()
            }
        }
    }
    Process {
        id: mkdir
        // FileView reports nothing for a file that isn't there, so ask first: no save is a new player.
        command: ["sh", "-c", 'mkdir -p -- "$1"; test -s "$2" && echo yes', "sh", party.saveDir, party.savePath]
        stdout: StdioCollector { onStreamFinished: if (text.trim() === "yes") saveFile.path = party.savePath; else party.loadText("") }
    }
    FileView {
        id: saveFile
        // path is set once the file is known to exist (or by the first save); saving sets it too.
        // Writes block, so none is still pending when the slot changes or a save is deleted.
        blockLoading: true
        blockWrites: true
        printErrors: false
        atomicWrites: true
        // Only the active save's file counts (path is "" while switching).
        onLoaded: if (path && path === party.savePath) party.loadText(text())
        onLoadFailed: err => { if (path && path === party.savePath) party.loadText("") }   // no file yet: a new player
    }
    function newSeed() { return Math.floor(Math.random() * 4294967296) }
    function loadText(text) {
        const r = Party.fromText(text, today(), Date.now(), newSeed())
        if (r.status === "broken") {
            status = "broken"
            // The test save never gets a real backup: it's kept aside and starts empty.
            if (isTest) { testBroken.gen = loadGen; testBroken.command = ["sh", "-c", 'cp -- "$1" "$1.broken-$(date +%s)" && rm -f -- "$1"', "sh", savePath]; testBroken.running = true }
            else rescue.running = true
            return
        }
        // A save from before the idle game: keep the v1 file next to it before the first v2 write replaces it.
        if (r.migrated) { keepV1.running = true; notice = "Save moved to version 4 (the old one is kept)" }
        status = r.status
        state = r.state
        changed()
        Qt.callLater(tick)
        // Shinies whose sprite isn't fetched yet (the fetch skips the ones it has).
        const shinies = r.state ? Party.members(r.state).filter(m => m.shiny).map(m => m.species) : []
        if (shinies.length) { shinyProc.command = ["node", fetchScript, "--shiny", shinies.join(",")]; shinyProc.running = true }
    }
    Process {
        id: keepV1
        command: ["sh", "-c", 'cp -n -- "$1" "$1.old-$(date +%s)"', "sh", party.savePath]
    }
    Process {
        id: testBroken
        property int gen: 0
        onExited: (code, st) => {
            if (gen !== party.loadGen || !party.isTest) return
            if (code !== 0) { party.notify("Party", "The test save is broken and couldn't be kept aside. Reset it in the Saves tab."); return }
            party.loadText("")
            party.notify("Party", "The test save was broken; it's kept aside and the test save starts empty.")
        }
    }
    // A broken real save is kept aside and the newest backup comes back (never for the test save).
    Process {
        id: rescue
        command: ["sh", "-c", 'cp -- "$1" "$1.broken-$(date +%s)"; ls -1t -- "$2"/party-*.json 2>/dev/null | head -n 1',
                  "sh", party.realPath, party.backupDir]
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
            if (party.isTest || party.status !== "broken") return      // switched away meanwhile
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
            Qt.callLater(party.tick)
        }
        onLoadFailed: err => party.dex = ({})
    }
    FileView {
        id: movesFile
        path: party.cache + "/moves.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { party.moves = JSON.parse(text()) } catch (e) { party.moves = ({}) }
            Qt.callLater(party.tick)
        }
        onLoadFailed: err => party.moves = ({})
    }
    // The turn logs. Loaded with the save's path (the test save has its own); writes block like the save's.
    FileView {
        id: fightsFile
        path: party.fightsPath
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
        onLoaded: party.fights = Fights.parse(text())
        onLoadFailed: err => party.fights = ({})
    }
    function addFights(list) {
        if (!list || !list.length) return
        fights = Fights.add(fights, list)
        fightsFile.setText(JSON.stringify(fights))
    }
    function fightById(id) { return Fights.get(fights, id) }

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
            if (!isTest && lastBackup !== today()) {     // only the real save has backups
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
                  "sh", party.backupDir, party.realPath, party.today()]
    }
    Process {
        id: shinyProc
        environment: ({ PARTY_CACHE: party.cache })
        onExited: party.changed()
    }

    function memberByUid(uid) {
        if (!state) return null
        return Party.at(state, Party.find(state, uid))
    }

    // ---- notifications: one per batch of events ----
    function notify(title, body, icon) {
        Quickshell.execDetached(["notify-send", "-a", "Party"].concat(icon ? ["-i", icon] : []).concat([(isTest ? "Test · " : "") + title, body]))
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
                                                + (e.shiny ? "" : " ") + " joined " + (e.where === "box" ? "(" + boxText(e) + ")" : "the team") + "!")
            else if (e.type === "level" && top[e.uid] === e.to && m) lines.push(name(m) + " → Lv " + e.to)
            else if (e.type === "evolved") lines.push(Party.speciesName(dex, e.from) + " evolved into " + Party.speciesName(dex, e.to) + "!")
            else if (e.type === "canEvolve" && m) lines.push(name(m) + " is ready to evolve")
            else if (e.type === "badge") lines.push("New badge: " + (e.route ? routeName(e.route) + " Badge" : e.name))
            else if (e.type === "caught" && e.shiny) lines.push("✨ Caught a shiny " + Party.speciesName(dex, e.species) + "!")
            else if (e.type === "hatched") lines.push((e.shiny ? "✨ A shiny " : "") + Party.speciesName(dex, e.species) + " hatched from an egg!")
            else if (e.type === "rank") lines.push("You're now: " + e.name)
        }
        if (lines.length) notify("Party", lines.join("\n"), icon)
    }

    // ---- the idle game: the team walks its route a minute at a time (idle.js) ----
    function tzOffset() { return -new Date().getTimezoneOffset() }
    function routeName(id) { const r = Routes.route(id); return r ? r.name : id }
    // Runs the minutes since the last tick. Saves when something happened, or every 5 min of quiet walking
    // (so the save isn't rewritten every minute for nothing; the dice are per minute, so re-running is the same).
    function tick() {
        if (!state || status !== "ok" || !hasDex) return
        lastTickRun = Date.now()
        const r = Idle.advance(state, Date.now(), dex, tzOffset(), moves)
        if (!r.ticks) return
        addFights(r.fights)
        const shown = r.events.filter(e => ["encounter", "caught", "fled", "egg", "hatched"].indexOf(e.type) >= 0)
        if (shown.length) lastEvent = shown[shown.length - 1]
        if (r.events.length || r.state.lastTick - (state.lastTick || 0) >= 300000)
            save(r.state, r.events.filter(e => e.type !== "level" || r.events.length < 40))
    }
    Timer { interval: 60000; running: party.status === "ok"; repeat: true; onTriggered: party.tick() }
    // The "While you were away" row and the Log tab have shown everything up to now.
    function markSeen() {
        if (!state || status !== "ok" || !state.journal || !state.journal.length) return
        const last = state.journal[state.journal.length - 1].t
        if ((state.seenUntil || 0) >= last) return
        const s = JSON.parse(JSON.stringify(state))
        s.seenUntil = last
        save(s, [])
    }
    function moveName(id) { const m = Moves.info(moves, id); return m ? m.name : "move #" + id }
    function money(n) { return "₽ " + Math.round(n || 0).toLocaleString(Qt.locale("en_US"), "f", 0) }
    function clock(ms) { return Qt.formatTime(new Date(ms), "HH:mm") }
    function awayText(sm) {
        const parts = []
        if (sm.encounters) parts.push(sm.encounters + (sm.encounters === 1 ? " encounter" : " encounters") + ", " + sm.wins + (sm.wins === 1 ? " win" : " wins"))
        for (const c of sm.caught.slice(0, 3)) parts.push("caught " + Party.speciesName(dex, c.species) + (c.shiny ? " ✨" : ""))
        if (sm.caught.length > 3) parts.push("+" + (sm.caught.length - 3) + " more caught")
        if (sm.eggs) parts.push(sm.eggs + (sm.eggs === 1 ? " egg" : " eggs") + " found")
        for (const h of sm.hatched) parts.push(Party.speciesName(dex, h.species) + (h.shiny ? " ✨" : "") + " hatched")
        if (sm.money) parts.push("+" + money(sm.money))
        return "Since " + clock(sm.since) + ": " + parts.join(", ")
    }
    // Where a joined / caught / hatched event put the Pokémon: "to Box 3" (old journal entries have no box).
    function boxText(e) { return typeof e.box === "number" ? "to Box " + (e.box + 1) : "to the box" }
    // One journal entry in words (the Log tab).
    function journalText(e) {
        const sp = id => Party.speciesName(dex, id)
        const m = e.uid ? memberByUid(e.uid) : null
        const who = m ? name(m) : e.species ? sp(e.species) : ""
        switch (e.type) {
        case "encounter": return (e.won ? "Beat" : "Lost to") + " a wild " + sp(e.species) + " Lv " + e.level + (e.money ? " · +" + money(e.money) : "")
                                 + (e.fainted && e.fainted.length ? " · " + e.fainted.map(u => { const f = memberByUid(u); return f ? name(f) : "one" }).join(", ") + " fainted" : "")
        case "learned": return who + " learned " + moveName(e.move) + (e.forgot ? " and forgot " + moveName(e.forgot) : "")
        case "resting": return "Everyone fainted: the team rests until someone is back at half HP"
        case "caught": return (e.shiny ? "✨ " : "") + "Caught " + sp(e.species) + " Lv " + e.level + " (" + (e.where === "box" ? boxText(e) : "joined the team") + ")"
        case "fled": return sp(e.species) + " broke free of the " + (Shop.ITEMS[e.ball] ? Shop.ITEMS[e.ball].name : "ball")
        case "noThrow": return e.why === "box" ? "The boxes are full: no more catching" : "Out of Poké Balls: buy some in the Bag"
        case "egg": return e.kept ? "Found an egg" : "Found an egg but can't carry more: sold for " + money(e.money)
        case "hatched": return (e.shiny ? "✨ " : "") + sp(e.species) + " hatched (" + (e.where === "box" ? boxText(e) : "joined the team") + ")"
        case "level": return who + " grew to Lv " + e.to
        case "evolved": return sp(e.from) + " evolved into " + sp(e.to)
        case "canEvolve": return who + " is ready to evolve"
        case "badge": return "Won the " + routeName(e.route) + " Badge!"
        case "gymLost": return "Lost at the " + routeName(e.route) + " Gym (open again at " + clock(e.until) + ")"
        }
        return e.type
    }

    // ---- syncing with GitHub ----
    function syncNow() {
        if (!state || status !== "ok" || syncing) return
        if (isTest) return                           // the test save doesn't sync GitHub
        syncing = true
        ghProc.gen = loadGen
        ghProc.command = ["timeout", "30", "gh", "api", "graphql", "-f", "query=" + Party.contributionQuery(state.start, today())]
        ghProc.running = true
    }
    function onFaceOpened() { tick(); if (now - lastSyncMs > 60000) syncNow() }
    function errorText(code, err) {
        if (code === 127) return "Install gh to earn XP"
        if (/auth login|401|Bad credentials|not logged/i.test(err)) return "Log in with gh auth login to earn XP"
        return "GitHub didn't answer"
    }
    Process {
        id: ghProc
        property string out: ""
        property string err: ""
        property int gen: 0
        stdout: StdioCollector { onStreamFinished: ghProc.out = text }
        stderr: StdioCollector { onStreamFinished: ghProc.err = text }
        onExited: (code, st) => Qt.callLater(party.synced, code, ghProc.out, ghProc.err, ghProc.gen)
    }
    function synced(code, out, err, gen) {
        syncing = false
        lastSyncMs = Date.now()
        if (gen !== loadGen || isTest) return        // the answer is for a save that isn't loaded anymore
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
        if (status === "loading") return "Still loading"
        if (!Dex.canJoin(dex, species)) return Party.join({ team: [], box: [], seen: [], caught: [], nextUid: 1 }, species, dex, {}, today()).error || "Can't join"
        // The test save has no GitHub: baseline 0.
        if (isTest) { pendingStart = species; Qt.callLater(started, 1, ""); return "" }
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
        if (species === null || state || status === "loading") return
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
    // The face's actions: evolve, moveSlot, makeLeader, move, wall, toBox, fromBox, rename, setExpShare, tactics:order|bench|style|ban|switch,
    // buy, battle, cheat:<name>. Returns an error or "". Fights they produce go to the fights file.
    // move: a uid, b the target ({ where: "team", index } or { where: "box", box, slot }, or that as JSON text from IPC).
    function act(fn, a, b) {
        if (!state) return "No team yet"
        if (status !== "ok") return "The save is read-only"
        let r
        tick()                                       // act on the state as of now
        // Cheats refuse by themselves outside the test save (cheats.js gets the slot).
        if (fn.indexOf("cheat:") === 0) r = Cheats.run(fn.slice(6), state, slot, a, b, { dex: dex, nowMs: Date.now(), today: today(), tz: tzOffset(), moves: moves })
        else if (fn === "tactics:order") r = Tactics.setOrder(state, a, b)
        else if (fn === "tactics:bench") r = Tactics.toggleBench(state, a)
        else if (fn === "tactics:style") r = Tactics.setStyle(state, a, b || Tactics.nextStyle(Tactics.styleOf(state, a)))
        else if (fn === "tactics:ban") r = Tactics.toggleBan(state, a, b)
        else if (fn === "tactics:switch") r = Tactics.setSwitch(state, a, b)
        else if (fn === "evolve") r = Party.evolve(state, a, b, dex)
        else if (fn === "moveSlot") r = Party.moveSlot(state, a, b)
        else if (fn === "makeLeader") r = Party.makeLeader(state, a)
        else if (fn === "move") {
            let t = b
            if (typeof t === "string") { try { t = JSON.parse(t) } catch (e) { return "No such slot" } }
            r = Party.move(state, a, t)
        }
        else if (fn === "wall") r = Party.setWall(state, a, b)
        else if (fn === "toBox") r = Party.toBox(state, a, typeof b === "number" ? b : 0)
        else if (fn === "fromBox") r = Party.fromBox(state, a)
        else if (fn === "rename") r = Party.rename(state, a, b)
        else if (fn === "setExpShare") r = Party.setExpShare(state, a)
        else if (fn === "buy") r = Shop.buy(state, a, b || 1, Date.now(), dex, Math.random, eggPool())
        else if (fn === "buySpecies") r = Shop.buySpecies(state, a, dex, Party.roll(Math.random), today())
        else if (fn === "candy") r = Shop.useCandy(state, a, dex)
        else if (fn === "release") r = Shop.release(state, a)
        else if (fn === "route") r = setRoute(a)
        else if (fn === "catchRule") r = setCatchRule(a)
        else if (fn === "battle") {
            r = Gym.battle(state, a, Date.now(), dex, moves)
            if (!r.error) lastBattle = r.events[0]
        }
        else return "Unknown action"
        if (r.error) return r.error
        save(r.state, r.events)
        addFights(r.fights || (r.fight ? [r.fight] : []))
        return ""
    }

    function eggPool() {
        let out = []
        for (const r of Routes.unlocked(state)) out = out.concat(Routes.pool(dex, r.id))
        return out
    }
    function setRoute(id) {
        const r = Routes.route(id)
        if (!r) return { error: "No such route" }
        if (r.badges > state.badges.length) return { error: r.name + " needs " + r.badges + (r.badges === 1 ? " badge" : " badges") }
        const s = JSON.parse(JSON.stringify(state))
        s.route = id
        return { state: s, events: [] }
    }
    readonly property var catchRules: ["new", "always", "off"]
    function setCatchRule(rule) {
        if (catchRules.indexOf(rule) < 0) return { error: "No such rule" }
        const s = JSON.parse(JSON.stringify(state))
        s.catchRule = rule
        return { state: s, events: [] }
    }
    // The Pokédex lacks catch rates or base stats (downloaded before them): the red bar offers the top-up.
    readonly property bool needsTopUp: hasDex && Dex.needsTopUp(dex, moves)
    // nobody in the lineup can fight: the team rests (idle.js heals them over time) and the bar's scene says so
    readonly property bool resting: {
        if (!state) return false
        const team = Tactics.lineup(state).map(uid => Tactics.onTeam(state, uid)).filter(m => !!m)
        return team.length > 0 && !team.some(m => Tactics.canFight(m))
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
            movesFile.reload()
        }
    }

    // ---- Spotlight results ----
    function where(id) {
        if (!state) return Dex.canJoin(dex, id) ? "can join" : ""
        if (state.team.some(m => m.species === id)) return "in your team"
        if (Box.members(state).some(m => m.species === id)) return "in your box"
        if (state.seen.indexOf(id) < 0) return "not seen yet"
        const price = Shop.speciesPrice(dex, id)
        return price ? "can buy for " + money(price) : "can't be bought"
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
        if (prefixed && Date.now() - lastTickRun > 10000) tick()
        if (prefixed && !q) {
            const sm = state ? Idle.summary(state) : null
            if (sm) out.push({ id: "party:away", title: "While you were away", subtitle: awayText(sm), score: 1,
                               glyph: String.fromCodePoint(0xF0954), face: "party", faceArg: "log" })
            if (!state) out.push({ id: "party:start", title: "Choose your first Pokémon", subtitle: "Start your party",
                                   glyph: String.fromCodePoint(0xF041D), score: 1, face: "party", faceArg: "dex" })
            else state.team.forEach((m, i) => out.push(memberRow(m, i, 0.99 - i * 0.01)))
            publish(queryKey, out)
            return
        }
        // ":fire": members of that type, then the Pokédex's, before the name matches
        const type = prefixed ? Dex.typeOf(q) : ""
        if (type) {
            if (state) {
                const has = m => (dex[m.species] ? dex[m.species].types : []).indexOf(type) >= 0
                state.team.forEach((m, i) => { if (has(m)) out.push(memberRow(m, i, 0.96 - i * 0.001)) })
                Box.members(state).forEach((m, i) => { if (has(m)) out.push(memberRow(m, -1, 0.95 - i * 0.001)) })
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
            Box.members(state).forEach(m => {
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
        if (item && item.id === "party:away") { markSeen(); return }
        if (!item || !item.species || item.uid) return
        const err = !state ? (Dex.canJoin(dex, item.species) ? start(item.species) : "") : act("buySpecies", item.species)
        if (err) notify("Party", err)
    }

    // ---- the saves: switching, resetting, the real save's archives ----
    // Drops the loaded game and loads savePath again. state is null and status "loading" first, so no tick, sync
    // answer or save can write the old game into the new file.
    function reload() {
        loadGen++
        state = null
        status = "loading"
        lastEvent = null
        lastBattle = null
        fights = ({})                                // fightsFile follows savePath and loads the other save's
        notice = ""
        pendingStart = null
        days = ({})                                  // the calendar was the other save's (the real one syncs again)
        streak = 0
        saveFile.path = ""
        changed()
        mkdir.running = false
        mkdir.running = true                         // its command follows savePath
    }
    // "" or the error. The slot is written to party-slot, then the other save loads.
    function setSlot(s) {
        if (s !== "real" && s !== "test") return "No such save: " + s
        if (s === slot) return ""
        if (status === "loading") return "Still loading"
        status = "loading"                           // nothing writes from here until the new save is loaded
        state = null
        slotWrite.command = ["sh", "-c", 'mkdir -p -- "${1%/*}" && printf "%s\\n" "$2" > "$1"', "sh", slotPath, s]
        slotWrite.running = true
        slot = s
        reload()
        notify("Party", "Now on the " + s + " save")
        if (!isTest) refreshArchives()
        return ""
    }
    Process { id: slotWrite }
    // The lead Pokémon's name: what resetReal wants typed.
    function leadName() { return state && state.team.length ? name(state.team[0]) : "" }

    // The test save: its file is deleted and it starts empty.
    function resetTest() {
        if (!isTest) return "Switch to the test save first"
        if (status === "loading") return "Still loading"
        if (savePath === realPath) return "The test save has no file of its own"
        status = "loading"
        resetTestProc.command = ["rm", "-f", "--", savePath]
        resetTestProc.running = true
        return ""
    }
    Process {
        id: resetTestProc
        onExited: (code, st) => { party.reload(); party.notify("Party", "Reset the test save") }
    }

    // The real save: only with the lead's name typed (nickname or species), and only deleted once a copy is in
    // party-archive/. Never from the test slot.
    readonly property string archiveName: 'f="$D/party-$(date +%Y-%m-%d-%H%M%S).json"; while [ -e "$f" ]; do sleep 1; f="$D/party-$(date +%Y-%m-%d-%H%M%S).json"; done; '
    function resetReal(typed) {
        if (isTest) return "Switch to the real save first"
        if (status !== "ok" || !state || !state.team.length) return "There's no real save to reset"
        const lead = state.team[0]
        const names = [lead.nickname, Party.speciesName(dex, lead.species)].filter(n => !!n).map(n => String(n).toLowerCase())
        const t = String(typed || "").trim().toLowerCase()
        if (!t || names.indexOf(t) < 0) return "Type " + leadName() + " to reset"
        status = "loading"
        resetRealProc.command = ["sh", "-c", 'D="$2"; mkdir -p -- "$D" || exit 1; ' + archiveName + 'cp -- "$1" "$f" && rm -- "$1"',
                                 "sh", realPath, archiveDir]
        resetRealProc.running = true
        return ""
    }
    Process {
        id: resetRealProc
        onExited: (code, st) => {
            if (code === 0) {
                party.reload()
                party.refreshArchives()
                party.notify("Party", "Reset the real save; the old one is in party-archive/")
            } else {
                party.status = "ok"                  // nothing was deleted: the loaded game stays
                party.notify("Party", "Couldn't archive the real save, so it wasn't reset.")
            }
        }
    }

    // Lists party-archive/ newest first, with each copy's team level and lead.
    readonly property string archiveScript: `
        const fs = require("fs"), dir = process.argv[1]
        let names = []
        try { names = fs.readdirSync(dir).filter(n => /^party-\\d{4}-\\d{2}-\\d{2}-\\d{6}\\.json$/.test(n)).sort().reverse() } catch (e) {}
        for (const n of names) {
            const m = n.match(/^party-(\\d{4}-\\d{2}-\\d{2})-(\\d{2})(\\d{2})(\\d{2})/)
            let level = 0, lead = "?"
            try {
                const s = JSON.parse(fs.readFileSync(dir + "/" + n, "utf8"))
                const team = Array.isArray(s.team) ? s.team : []
                level = team.reduce((a, t) => a + (Number(t && t.level) || 0), 0)
                if (team[0]) lead = team[0].nickname || "#" + team[0].species
            } catch (e) {}
            console.log(JSON.stringify({ file: dir + "/" + n, stamp: m[1] + " " + m[2] + ":" + m[3] + ":" + m[4], level, lead }))
        }`
    function refreshArchives() {
        archivesProc.running = false
        archivesProc.running = true
    }
    Process {
        id: archivesProc
        command: ["node", "-e", party.archiveScript, party.archiveDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of text.split("\n")) {
                    if (!line.trim()) continue
                    try { out.push(JSON.parse(line)) } catch (e) {}
                }
                party.archives = out
            }
        }
    }

    // Puts an archive back as the real save; the current real save is archived first (when there is one).
    function restoreArchive(file) {
        if (isTest) return "Switch to the real save first"
        if (status === "loading" || status === "broken") return "Still loading"
        if (!archives.some(x => x.file === file)) return "No such archive"
        restoreProc.prev = status
        restoreProc.stamp = archives.find(x => x.file === file).stamp
        status = "loading"
        restoreProc.command = ["sh", "-c", 'D="$2"; mkdir -p -- "$D" || exit 1; { test ! -s "$1" || { ' + archiveName + 'cp -- "$1" "$f"; }; } && cp -- "$3" "$1.tmp" && mv -- "$1.tmp" "$1"',
                               "sh", realPath, archiveDir, file]
        restoreProc.running = true
        return ""
    }
    Process {
        id: restoreProc
        property string prev: ""
        property string stamp: ""
        onExited: (code, st) => {
            if (code === 0) {
                party.reload()
                party.refreshArchives()
                party.notify("Party", "Restored the save from " + restoreProc.stamp + "; the one before it is in party-archive/")
            } else {
                party.status = restoreProc.prev
                party.notify("Party", "Couldn't restore the save from " + restoreProc.stamp + ".")
            }
        }
    }

    // ---- the walking leader (Walker.qml): on/off kept next to the save, not in it ----
    readonly property string leaderPath: Quickshell.env("PARTY_LEADER") || saveDir + "/party-leader"
    property bool leaderOn: true
    readonly property var leaderMember: state && state.team.length ? state.team[0] : null
    function setLeader(on) {
        leaderOn = on
        leaderWrite.command = ["sh", "-c", 'mkdir -p -- "${1%/*}" && printf "%s\\n" "$2" > "$1"', "sh", leaderPath, on ? "on" : "off"]
        leaderWrite.running = true
    }
    Process { id: leaderWrite }
    Process {
        running: true
        command: ["cat", party.leaderPath]
        stdout: StdioCollector { onStreamFinished: party.leaderOn = text.trim() !== "off" }
    }
    LazyLoader {
        id: walkerLoader
        active: party.leaderOn && !!party.leaderMember && party.hasDex
        Walker {
            cache: party.cache
            species: party.leaderMember ? party.leaderMember.species : 0
            shiny: !!(party.leaderMember && party.leaderMember.shiny)
            onPicked: Quickshell.execDetached(["qs", "-c", "spotlight", "ipc", "call", "spotlight", "open", ":"])
        }
    }

    // ---- testing without the face: qs -c spotlight ipc call party <fn> ----
    IpcHandler {
        target: "party"
        function sync(): void { party.syncNow() }
        function status(): string { return party.syncText }
        function start(species: int): string { return party.start(species) }
        function tick(): void { party.tick() }
        // leader("on" | "off" | "toggle" | "dump"): the walking leader; returns its state as JSON
        function leader(cmd: string): string {
            if (cmd === "on" || cmd === "off") party.setLeader(cmd === "on")
            else if (cmd === "toggle") party.setLeader(!party.leaderOn)
            const w = walkerLoader.item
            return JSON.stringify({ on: party.leaderOn, walker: w ? w.dump() : null })
        }
        // act("route", "woods"), act("buy", "poke", "5"), act("battle", "meadow"): "" or the error
        function act(fn: string, a: string, b: string): string {
            const v = x => /^[0-9]+$/.test(x) ? Number(x) : x === "true" ? true : x === "false" ? false : x
            return party.act(fn, v(a), v(b))
        }
        // slot("") → the active save; slot("real" | "test" | "toggle") switches. Returns the error or the slot now.
        function slot(cmd: string): string {
            if (cmd === "") return party.slot
            const err = party.setSlot(cmd === "toggle" ? (party.isTest ? "real" : "test") : cmd)
            return err || party.slot
        }
        // reset("test"): the real save only resets from the face, with the lead's name typed.
        function reset(which: string): string {
            if (which !== "test") return "Only the test save resets from IPC"
            return party.resetTest()
        }
        // fight("<id>") → the stored fight's result and its last lines; fight("") → the newest ids
        function fight(id: string): string {
            if (!id) return JSON.stringify(Object.keys(party.fights).sort((x, y) => party.fights[y].t - party.fights[x].t).slice(0, 10))
            const f = party.fightById(id)
            return f ? JSON.stringify({ kind: f.kind, winner: f.winner, turns: f.turns.length, last: f.turns.slice(-3).map(t => t.text) }) : "No such fight"
        }
        function journal(n: int): string {
            const j = party.state ? party.state.journal : []
            return j.slice(-Math.max(1, n)).map(e => party.clock(e.t) + " " + party.journalText(e)).join("\n")
        }
        function dump(): string {
            const s = party.state
            return JSON.stringify({
                status: party.status, slot: party.slot, hasDex: party.hasDex, syncing: party.syncing, streak: party.streak,
                team: s ? s.team.map(m => [party.name(m), m.level, m.species, m.waiting]) : [],
                box: s ? Box.count(s) : 0, xpHanded: s ? s.xpHanded : 0, contributions: s ? s.contributions : 0,
                lastSync: s ? s.lastSync : "", lastError: s ? s.lastError : "", save: party.savePath,
                wallet: s ? s.wallet : 0, bag: s ? s.bag : {}, route: s ? s.route : "", eggs: s ? s.eggs : [],
                badges: s ? s.badges : [], journal: s ? s.journal.length : 0, lastTick: s ? s.lastTick : 0,
                hp: s ? s.team.map(m => [m.hp === undefined ? 1 : m.hp, m.status || "", !!m.fainted]) : [],
                moves: s ? s.team.map(m => (m.moves || []).map(x => party.moveName(x.id))) : [],
                tactics: s ? Tactics.normalize(s) : null, fights: Object.keys(party.fights).length,
                needsTopUp: party.needsTopUp, seen: s ? s.seen.length : 0, caught: s ? s.caught.length : 0
            })
        }
    }
}
