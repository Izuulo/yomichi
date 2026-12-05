// CPU, memory, GPU and temperatures, polled at waybar's rates (cpu 3 s, memory 5 s, gpu 5 s). While a dropdown
// that shows details is open (`detail` > 0), it also polls the top processes and polls a bit faster.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property int detail: 0          // open panels that want per-core numbers / process lists (ref count)
    property real cpu: 0            // 0..100
    property var cores: []          // 0..100 each
    property real cpuTemp: -1
    property real cpuMhz: 0
    property real memUsed: 0        // GiB
    property real memTotal: 0
    property real swapUsed: 0
    property real swapTotal: 0
    readonly property real memPct: memTotal > 0 ? memUsed / memTotal * 100 : 0
    property var gpu: ({ temp: -1, load: 0, memUsed: 0, memTotal: 0, power: 0, fan: 0, name: "" })
    property var topCpu: []         // [{ pid, name, value }]
    property var topMem: []

    // ---- cpu: /proc/stat deltas ----
    property var prev: []
    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const lines = text().split("\n").filter(l => /^cpu\d*\s/.test(l))
            const now = lines.map(l => {
                const v = l.trim().split(/\s+/).slice(1).map(Number)
                const idle = v[3] + (v[4] || 0)
                const total = v.reduce((a, b) => a + b, 0)
                return { idle, total }
            })
            if (root.prev.length === now.length) {
                const pct = (i) => {
                    const dt = now[i].total - root.prev[i].total, di = now[i].idle - root.prev[i].idle
                    return dt > 0 ? Math.max(0, Math.min(100, (1 - di / dt) * 100)) : 0
                }
                root.cpu = pct(0)
                const c = []
                for (let i = 1; i < now.length; i++) c.push(pct(i))
                root.cores = c
            }
            root.prev = now
        }
    }
    Timer { interval: root.detail > 0 ? 1500 : 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: { stat.reload(); temp.reload(); if (root.detail > 0) cpuinfo.reload() } }

    FileView {
        id: cpuinfo
        path: "/proc/cpuinfo"
        onLoaded: {
            const m = text().match(/cpu MHz\s*:\s*[\d.]+/g) || []
            const v = m.map(s => parseFloat(s.split(":")[1]))
            root.cpuMhz = v.length ? v.reduce((a, b) => a + b, 0) / v.length : 0
        }
    }

    // ---- cpu temperature: k10temp Tctl (the hwmon number moves between boots, so look it up once) ----
    property string tempPath: ""
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do [ \"$(cat $d/name)\" = k10temp ] && echo $d/temp1_input && break; done"]
        stdout: StdioCollector { onStreamFinished: root.tempPath = text.trim() }
    }
    FileView {
        id: temp
        path: root.tempPath
        printErrors: false
        onLoaded: { const v = parseInt(text()); if (!isNaN(v)) root.cpuTemp = v / 1000 }
    }

    // ---- memory ----
    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const g = k => { const m = text().match(new RegExp("^" + k + ":\\s+(\\d+)", "m")); return m ? parseInt(m[1]) / 1048576 : 0 }
            root.memTotal = g("MemTotal")
            root.memUsed = root.memTotal - g("MemAvailable")
            root.swapTotal = g("SwapTotal")
            root.swapUsed = root.swapTotal - g("SwapFree")
        }
    }
    Timer { interval: root.detail > 0 ? 2000 : 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: meminfo.reload() }

    // ---- gpu (nvidia-smi) ----
    Process {
        id: smi
        command: ["nvidia-smi", "--query-gpu=temperature.gpu,utilization.gpu,memory.used,memory.total,power.draw,fan.speed,name",
                  "--format=csv,noheader,nounits"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(/,\s*/)
                if (f.length < 7) return
                root.gpu = { temp: parseFloat(f[0]), load: parseFloat(f[1]), memUsed: parseFloat(f[2]) / 1024,
                             memTotal: parseFloat(f[3]) / 1024, power: parseFloat(f[4]), fan: parseFloat(f[5]),
                             name: f.slice(6).join(", ").replace(/^NVIDIA GeForce /, "") }
            }
        }
    }
    Timer { interval: root.detail > 0 ? 2000 : 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: if (!smi.running) smi.running = true }

    // ---- top processes (only while a detail panel is open). top's second sample is a real 1 s average. ----
    Process {
        id: tops
        command: ["sh", "-c", "top -b -n 2 -d 1 -o %CPU -w 200 | awk '/^ *PID/{n++; next} n==2 && c<6 {print $1\"\\t\"$9\"\\t\"$12; c++}'; echo ---; ps -eo pid,rss,comm --sort=-rss --no-headers | head -6"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [a, b] = text.split("---\n")
                root.topCpu = (a || "").trim().split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { pid: f[0], value: parseFloat(f[1]), name: f[2] } })
                root.topMem = (b || "").trim().split("\n").filter(l => l).map(l => { const f = l.trim().split(/\s+/); return { pid: f[0], value: parseInt(f[1]) / 1048576, name: f.slice(2).join(" ") } })
            }
        }
    }
    Timer { interval: 3000; running: root.detail > 0; repeat: true; triggeredOnStart: true; onTriggered: if (!tops.running) tops.running = true }

    function kill(pid) { Quickshell.execDetached(["kill", String(pid)]) }
}
