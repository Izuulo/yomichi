.pragma library

// Pure helpers for the minimal picker UI. No QML/Quickshell dependencies so they
// can be unit-tested in tests/qs/shell.qml.

var DEFAULT_COLORS_FILE = "~/.config/quickshell/lockscreen/colors.json"

function _bool(v, def) { return typeof v === "boolean" ? v : def }

function _clampInt(v, lo, hi, def) {
  if (typeof v !== "number" || isNaN(v)) return def
  return Math.max(lo, Math.min(hi, Math.round(v)))
}

var DEFAULT_FONT = "Adwaita Sans"   // Inter-based UI sans (ships with GNOME / adwaita-fonts)

function _keys(v, dflt) {
  if (!Array.isArray(v)) return dflt
  return v.filter(function(k) { return typeof k === "string" && /^[A-Za-z0-9_ +]+$/.test(k) && k.trim() !== "" })
          .map(function(k) { return k.trim() })
}

// Picker layouts (minimalUi.view) and the QML file that draws each.
var VIEWS = ["grid", "coverflow", "filmstrip", "slices", "hex"]
var VIEW_LABELS = { grid: "Grid", coverflow: "Coverflow", filmstrip: "Filmstrip", slices: "Slices", hex: "Hex" }
var _VIEW_FILES = { grid: "WallGrid.qml", coverflow: "CoverflowView.qml", filmstrip: "FilmstripView.qml",
                    slices: "SlicesView.qml", hex: "HexView.qml" }
function viewFile(view) { return _VIEW_FILES[view] || _VIEW_FILES.grid }

function normalizeConfig(data) {
  var d = (data && typeof data === "object") ? data : {}
  var m = (d.minimalUi && typeof d.minimalUi === "object") ? d.minimalUi : {}
  var r = (m.rail && typeof m.rail === "object") ? m.rail : {}
  var g = (m.grid && typeof m.grid === "object") ? m.grid : {}
  return {
    selectorUi: d.selectorUi === "minimal" ? "minimal" : "classic",
    colorsFile: (typeof m.colorsFile === "string" && m.colorsFile) ? m.colorsFile : DEFAULT_COLORS_FILE,
    rail: {
      side: r.side === "right" ? "right" : "left",
      // slide off the edge; hovering that screen edge brings it back
      autoHide: _bool(r.autoHide, false),
      filter: _bool(r.filter, true),
      wallhaven: _bool(r.wallhaven, true),
      steam: _bool(r.steam, true),
      random: _bool(r.random, true),
      lightDark: _bool(r.lightDark, true),
      effects: _bool(r.effects, true),
      audio: _bool(r.audio, true),
      settings: true          // always reachable, otherwise there is no way back
    },
    // hide all windows while open (Hyprland: switch to empty workspaces; elsewhere: cover the screens)
    hideWindows: _bool(m.hideWindows, _bool(m.coverOtherMonitors, true)),
    previewOnSelect: _bool(m.previewOnSelect, true),
    // after applying, keep the windows hidden until the wallfx transition has played
    waitForTransition: _bool(m.waitForTransition, false),
    // "white": fixed neutral palette, translucent white highlights (default)
    // "matugen": follow the wallpaper's matugen palette (colorsFile)
    accent: m.accent === "matugen" ? "matugen" : "white",
    // Hyprland: while open, switch to a "skwd-wall" submap that only holds the picker's
    // toggle keys, so workspace and other compositor keybinds can't act behind it
    blockKeybinds: _bool(m.blockKeybinds, true),
    toggleKeys: _keys(m.toggleKeys, ["ALT + X", "SUPER + ALT + W"]),
    font: (typeof m.font === "string" && m.font.trim()) ? m.font.trim() : DEFAULT_FONT,
    view: VIEWS.indexOf(m.view) >= 0 ? m.view : "grid",
    grid: {
      columns: _clampInt(g.columns, 2, 10, 5),
      thumbHeight: _clampInt(g.thumbHeight, 80, 400, 180)
    }
  }
}

// matugen (snake_case Material keys) -> skwd Colors.qml property names.
var _COLOR_MAP = [
  ["primary", ["primary"]],
  ["primaryText", ["on_primary"]],
  ["primaryContainer", ["primary_container"]],
  ["primaryContainerText", ["on_primary_container"]],
  ["secondary", ["secondary"]],
  ["secondaryContainer", ["secondary_container"]],
  ["tertiary", ["tertiary"]],
  ["surface", ["surface"]],
  ["surfaceText", ["on_surface"]],
  ["surfaceVariant", ["surface_variant", "surface_container_high"]],
  ["surfaceVariantText", ["on_surface_variant"]],
  ["surfaceContainer", ["surface_container"]],
  ["surfaceContainerHigh", ["surface_container_high"]],
  ["outline", ["outline"]],
  ["error", ["error"]],
  ["background", ["background", "surface"]],
  ["backgroundText", ["on_background", "on_surface"]],
  ["shadow", ["shadow"]]
]

function mapMatugen(json) {
  var out = {}
  if (!json || typeof json !== "object") return out
  for (var i = 0; i < _COLOR_MAP.length; i++) {
    var srcs = _COLOR_MAP[i][1]
    for (var j = 0; j < srcs.length; j++) {
      var v = json[srcs[j]]
      if (typeof v === "string" && v.length > 0) { out[_COLOR_MAP[i][0]] = v; break }
    }
  }
  return out
}

var PAGE_ROWS = 3

function gridNav(index, key, columns, count) {
  if (count <= 0) return -1
  var cols = Math.max(1, columns | 0)
  if (index < 0 || index >= count) return 0
  var n = index
  switch (key) {
  case "left": n = index - 1; break
  case "right": n = index + 1; break
  case "up": n = index - cols >= 0 ? index - cols : index; break
  case "down":
    // a partial last row below → its last card; already on the last row → stay
    n = index + cols < count ? index + cols
      : (Math.floor(index / cols) < Math.floor((count - 1) / cols) ? count - 1 : index)
    break
  case "home": n = 0; break
  case "end": n = count - 1; break
  case "pageup": n = index - cols * PAGE_ROWS; break
  case "pagedown": n = index + cols * PAGE_ROWS; break
  }
  return Math.max(0, Math.min(count - 1, n))
}

// One-row views (coverflow, filmstrip, slices): every arrow steps one card,
// page keys jump PAGE_STEP cards. Same contract as gridNav.
var PAGE_STEP = 5
function rowNav(index, key, count) {
  if (count <= 0) return -1
  if (index < 0 || index >= count) return 0
  var n = index
  switch (key) {
  case "left": case "up": n = index - 1; break
  case "right": case "down": n = index + 1; break
  case "home": n = 0; break
  case "end": n = count - 1; break
  case "pageup": n = index - PAGE_STEP; break
  case "pagedown": n = index + PAGE_STEP; break
  }
  return Math.max(0, Math.min(count - 1, n))
}

// Rail definition. kind: "panel" slides out beside the rail, "sheet" opens a centred
// card, "action" fires immediately.
var _RAIL = [
  { id: "filter",    icon: "\u{f0349}", label: "Library",        kind: "panel"  },
  { id: "wallhaven", icon: "\u{f01da}", label: "Wallhaven",      kind: "sheet"  },
  { id: "steam",     icon: "\u{f04d3}", label: "Steam Workshop", kind: "sheet"  },
  { id: "random",    icon: "\u{f049d}", label: "Random",         kind: "action" },
  { id: "lightDark", icon: "\u{f0594}", label: "Light / dark",   kind: "action" },
  { id: "effects",   icon: "\u{f0a0e}", label: "Effects",        kind: "sheet"  },
  { id: "audio",     icon: "\u{f057e}", label: "Audio",          kind: "panel"  }
]

function railItems(rail) {
  var r = rail || {}
  var out = []
  for (var i = 0; i < _RAIL.length; i++)
    if (r[_RAIL[i].id] !== false) out.push(_RAIL[i])
  out.push({ id: "spacer", icon: "", label: "", kind: "spacer" })
  out.push({ id: "settings", icon: "\u{f0493}", label: "Settings", kind: "sheet" })
  return out
}
