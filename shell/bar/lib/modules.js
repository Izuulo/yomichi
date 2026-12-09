.pragma library
// The bar's modules: id, name and note shown in the edit mode's add panel, default side and whether it's on by default.
// glyph = Nerd Font codepoint (String.fromCodePoint). sample = placeholder text for a pill preview (unused since the old Bar Settings face went; nothing reads it now). The order here is the default order (waybar's). Each id has modules/<id>/Pill.qml and maybe Panel.qml.

var LIST = [
    { id: "workspaces",    name: "Workspaces",    side: "left",  on: true,  glyph: 0xF056E, note: "desktops of this monitor", sample: "●  ●  ○  ○  ○" },
    { id: "cpu",           name: "CPU",           side: "left",  on: true,  glyph: 0xF4BC, note: "usage, temperature, top processes", sample: "12%" },
    { id: "memory",        name: "Memory",        side: "left",  on: true,  glyph: 0xF538, note: "RAM and swap", sample: "43%" },
    { id: "gpu",           name: "GPU",           side: "left",  on: true,  glyph: 0xF08AE, note: "temperature, load, VRAM", sample: "48°" },
    { id: "media",         name: "Now playing",   side: "left",  on: true,  glyph: 0xF0386, note: "player controls", sample: "Song title · Artist" },
    { id: "cava",          name: "Visualizer",    side: "left",  on: true,  glyph: 0xF147D, note: "spectrum while Spotify plays", sample: "▂▃▅▇▅▃▂▃▅▆▃▂" },
    { id: "tray",          name: "Tray",          side: "right", on: true,  glyph: 0xF0143, note: "app icons and their menus", sample: "▣ ▣ ▣" },
    { id: "network",       name: "Network",       side: "right", on: true,  glyph: 0xF05A9, note: "Wi-Fi and wired", sample: "Wi-Fi" },
    { id: "volume",        name: "Volume",        side: "right", on: true,  glyph: 0xF057E, note: "devices and app volumes", sample: "54%" },
    { id: "bluetooth",     name: "Bluetooth",     side: "right", on: true,  glyph: 0xF00AF, note: "devices, battery, pairing", sample: "" },
    { id: "notifications", name: "Notifications", side: "right", on: true,  glyph: 0xF009A, note: "history and Do Not Disturb", sample: "" },
    { id: "display",       name: "Display",       side: "right", on: true,  glyph: 0xF0379, note: "brightness and theme", sample: "" },
    { id: "claude",        name: "Claude usage",  side: "right", on: false, glyph: 0xF06A9, note: "5 hour and weekly limits as two rings", sample: "◔ ◕" },
    { id: "party",         name: "Party",         side: "right", on: false, glyph: 0xF041D, note: "your Pokémon leader", sample: "Lv 17" },
    { id: "clock",         name: "Clock",         side: "right", on: true,  glyph: 0xF00ED, note: "calendar", sample: "CLOCK" },
    { id: "power",         name: "Power",         side: "right", on: false, glyph: 0x23FB, note: "session and power profile", sample: "" }
];

// Layout pieces that aren't modules; a bar can have any number of each (KDE's panel spacers).
//   spacer: a fixed gap · stretch: an equal share of the free space (with any on the bar, the middle stops growing) · separator: a thin line
var EXTRAS = [
    { id: "spacer",    name: "Spacer",          note: "a fixed gap" },
    { id: "stretch",   name: "Flexible spacer", note: "shares the free space with other flexible spacers" },
    { id: "separator", name: "Separator",       note: "a thin vertical line" }
];
function extra(id) {
    for (var i = 0; i < EXTRAS.length; i++) if (EXTRAS[i].id === id) return EXTRAS[i];
    return null;
}

function byId(id) {
    for (var i = 0; i < LIST.length; i++) if (LIST[i].id === id) return LIST[i];
    return null;
}
function ids() { return LIST.map(function (m) { return m.id; }); }
