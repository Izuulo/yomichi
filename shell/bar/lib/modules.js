.pragma library
// The bar's modules: id, name shown in Settings, default side and whether it's on by default.
// glyph = Nerd Font codepoint (String.fromCodePoint). The order here is the default order (waybar's). Each id has modules/<id>/Pill.qml and maybe Panel.qml.

var LIST = [
    { id: "workspaces",    name: "Workspaces",    side: "left",  on: true,  glyph: 0xF056E, note: "desktops of this monitor" },
    { id: "cpu",           name: "CPU",           side: "left",  on: true,  glyph: 0xF4BC, note: "usage, temperature, top processes" },
    { id: "memory",        name: "Memory",        side: "left",  on: true,  glyph: 0xF538, note: "RAM and swap" },
    { id: "gpu",           name: "GPU",           side: "left",  on: true,  glyph: 0xF08AE, note: "temperature, load, VRAM" },
    { id: "media",         name: "Now playing",   side: "left",  on: true,  glyph: 0xF0386, note: "player controls" },
    { id: "cava",          name: "Visualizer",    side: "left",  on: true,  glyph: 0xF147D, note: "spectrum while Spotify plays" },
    { id: "tray",          name: "Tray",          side: "right", on: true,  glyph: 0xF0143, note: "app icons and their menus" },
    { id: "network",       name: "Network",       side: "right", on: true,  glyph: 0xF05A9, note: "Wi-Fi and wired" },
    { id: "volume",        name: "Volume",        side: "right", on: true,  glyph: 0xF057E, note: "devices and app volumes" },
    { id: "bluetooth",     name: "Bluetooth",     side: "right", on: true,  glyph: 0xF00AF, note: "devices, battery, pairing" },
    { id: "notifications", name: "Notifications", side: "right", on: true,  glyph: 0xF009A, note: "history and Do Not Disturb" },
    { id: "display",       name: "Display",       side: "right", on: true,  glyph: 0xF0379, note: "brightness and theme" },
    { id: "clock",         name: "Clock",         side: "right", on: true,  glyph: 0xF00ED, note: "calendar" },
    { id: "power",         name: "Power",         side: "right", on: false, glyph: 0x23FB, note: "session and power profile" }
];

function byId(id) {
    for (var i = 0; i < LIST.length; i++) if (LIST[i].id === id) return LIST[i];
    return null;
}
function ids() { return LIST.map(function (m) { return m.id; }); }
