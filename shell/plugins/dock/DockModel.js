// The dock's state that does not need Quickshell: where it sits, which apps it
// shows, and which window a click brings forward.

var POSITIONS = ["top", "bottom", "left", "right"]

function normalizePosition(value) {
  var position = String(value || "").trim().toLowerCase()
  return POSITIONS.indexOf(position) >= 0 ? position : "bottom"
}

// When the dock is out: always, until the workspace has a window, only while
// the pointer is at its edge, or never. A config from before this setting said
// autohide instead, which hid it always.
var VISIBILITIES = ["always", "first-app", "hidden", "off"]

function normalizeVisibility(value, autohide) {
  var visibility = String(value || "").trim().toLowerCase()
  if (VISIBILITIES.indexOf(visibility) >= 0) return visibility
  return autohide === true ? "hidden" : "first-app"
}

// The dock container style: bare icons over soft mist, frosted glass pill, or
// solid themed pill. Mirrors omarchy bar background.
var BACKGROUNDS = ["none", "glassy", "opaque"]

function normalizeBackground(value, fallback) {
  var background = String(value || "").trim().toLowerCase()
  if (BACKGROUNDS.indexOf(background) >= 0) return background
  var defaultBackground = String(fallback || "").trim().toLowerCase()
  return BACKGROUNDS.indexOf(defaultBackground) >= 0 ? defaultBackground : "none"
}

// Opt-in macOS-style magnification under the pointer. Default is off so
// Omarchy's restrained motion default stays untouched.
var MAGNIFICATION_SCALE = 1.55
var MAGNIFICATION_RADIUS_SLOTS = 2.4

function normalizeMagnification(value, fallback) {
  if (typeof value === "boolean") return value
  var text = String(value === undefined || value === null ? "" : value).trim().toLowerCase()
  if (text === "true" || text === "on" || text === "1") return true
  if (text === "false" || text === "off" || text === "0") return false
  return fallback === true
}

// App-name hover labels over dock icons. Default is on.
function normalizeLabels(value, fallback) {
  return normalizeMagnification(value, fallback !== false)
}

// Maximum single-side expansion along the dock axis and outward across it,
// so DockWindow can size its layer surface once without resizing during hover.
function magnificationExpansion(iconSize, maxScale, radiusSlots) {
  var icon = Math.max(0, Number(iconSize) || 0)
  var peak = Math.max(1, Number(maxScale) || 1)
  var radius = Math.max(0, Number(radiusSlots) || 0)
  if (icon === 0 || peak <= 1 || radius <= 0) return { alongHalf: 0, across: 0 }
  var delta = (peak - 1) * icon
  return {
    alongHalf: Math.ceil(((radius + 0.5) * delta) / 2),
    across: Math.ceil(delta)
  }
}

// Pure raised-cosine magnification solver. Returns per-slot GPU scale, extra
// slot extent, symmetric translate shift, total extra dock length, and the
// pinned/running divider shift (where slot 0 is AppsSlot and apps start at 1).
function magnificationLayout(slotCount, pointerPos, slotSize, iconSize, maxScale, radiusSlots, blend, dividerIndex) {
  var count = Math.max(0, Math.floor(Number(slotCount) || 0))
  var scales = []
  var extras = []
  var shifts = []
  var b = Math.max(0, Math.min(1, Number(blend) || 0))
  var sSize = Number(slotSize) || 0
  var iSize = Number(iconSize) || 0
  var peak = Math.max(1, Number(maxScale) || 1)
  var radius = Math.max(0, Number(radiusSlots) || 0) * sSize

  if (count === 0 || b <= 0 || sSize <= 0 || iSize <= 0 || peak <= 1 || radius <= 0) {
    for (var k = 0; k < count; k++) {
      scales.push(1)
      extras.push(0)
      shifts.push(0)
    }
    return { scales: scales, extras: extras, shifts: shifts, totalExtra: 0, dividerShift: 0 }
  }

  var totalExtra = 0
  for (var i = 0; i < count; i++) {
    var center = (i + 0.5) * sSize
    var dist = Math.abs(center - pointerPos)
    var weight = dist < radius ? 0.5 * (1 + Math.cos((Math.PI * dist) / radius)) : 0
    var scale = 1 + (peak - 1) * weight * b
    var extra = (scale - 1) * iSize
    scales.push(scale)
    extras.push(extra)
    totalExtra += extra
  }

  var running = 0
  var dividerShift = 0
  var divSlot = Number(dividerIndex) > 0 ? Math.floor(Number(dividerIndex)) : -1
  for (var j = 0; j < count; j++) {
    shifts.push(-totalExtra / 2 + running + extras[j] / 2)
    running += extras[j]
    if (j === divSlot) dividerShift = -totalExtra / 2 + running
  }

  return {
    scales: scales,
    extras: extras,
    shifts: shifts,
    totalExtra: totalExtra,
    dividerShift: dividerShift
  }
}

// Slot index where unpinned running apps begin after a contiguous pinned
// section, or -1 when there is no clean pinned/running boundary.
function runningDividerIndex(items) {
  var list = items || []
  var sawPinned = false
  var firstUnpinned = -1
  for (var i = 0; i < list.length; i++) {
    var pinned = !!(list[i] && list[i].pinned)
    if (pinned) {
      if (firstUnpinned >= 0) return -1
      sawPinned = true
    } else if (firstUnpinned < 0) {
      firstUnpinned = i
    }
  }
  return sawPinned && firstUnpinned > 0 ? firstUnpinned : -1
}

// The screen edge a point is closest to, for the dock dragged by its apps
// button. The bar's edge is left out: the dock would sit on top of the bar.
function nearestEdge(x, y, width, height, excluded) {
  var distances = { left: x, right: width - x, top: y, bottom: height - y }
  var best = ""
  for (var i = 0; i < POSITIONS.length; i++) {
    var edge = POSITIONS[i]
    if (edge === excluded) continue
    if (!best || distances[edge] < distances[best]) best = edge
  }
  return best
}

function isVertical(position) {
  var normalized = normalizePosition(position)
  return normalized === "left" || normalized === "right"
}

// Screen coordinates of the dock's single-edge layer surface inside the
// monitor's non-exclusive area (reserved is [left, top, right, bottom]).
function windowOrigin(position, screenWidth, screenHeight, windowWidth, windowHeight, reserved) {
  var edge = normalizePosition(position)
  var r = reserved || []
  var left = Number(r[0]) || 0
  var top = Number(r[1]) || 0
  var right = Number(r[2]) || 0
  var bottom = Number(r[3]) || 0
  var sw = Number(screenWidth) || 0
  var sh = Number(screenHeight) || 0
  var ww = Number(windowWidth) || 0
  var wh = Number(windowHeight) || 0
  var x = edge === "left" ? left
    : edge === "right" ? sw - right - ww
    : left + Math.round((sw - left - right - ww) / 2)
  var y = edge === "top" ? top
    : edge === "bottom" ? sh - bottom - wh
    : top + Math.round((sh - top - bottom - wh) / 2)
  return { x: x, y: y }
}

function normalizeId(value) {
  var id = String(value || "").trim()
  if (id.slice(-8) === ".desktop") id = id.slice(0, -8)
  return id
}

function pinnedIds(dockConfig, defaultsConfig) {
  var source = dockConfig && Array.isArray(dockConfig.pinned) ? dockConfig.pinned
    : (defaultsConfig && Array.isArray(defaultsConfig.pinned) ? defaultsConfig.pinned : [])
  var ids = []
  for (var i = 0; i < source.length; i++) {
    var id = normalizeId(source[i])
    if (id && ids.indexOf(id) === -1) ids.push(id)
  }
  return ids
}

// Only app windows on regular workspaces belong in the dock. Helpers without a
// visible desktop entry, such as the agent window, and anything parked on a
// special workspace, such as the scratchpad, stay out of it. A minimized window
// always belongs, entry or not, since the dock is the only way back to it.
function isDockWindow(window) {
  if (!window || !window.key) return false
  if (window.minimized === true) return true
  return window.hasEntry === true && window.workspaceId >= 1
}

// Minimizing moves a window to this special workspace, and the dock brings it
// back.
var MINIMIZED_WORKSPACE = "special:minimized"

function isMinimizedWorkspace(name) {
  return String(name || "") === MINIMIZED_WORKSPACE
}

// A terminal app's window carries the app id its launcher gave the terminal,
// which no desktop entry names as its class. The entry that passes that app id
// claims it, and so does a terminal entry for the command Omarchy's TUI
// launcher named it after (org.omarchy.nvim for nvim). Entries are
// { id, execString, command, runInTerminal }.
function claimingEntryId(appId, entries) {
  var id = String(appId || "")
  if (!id) return ""
  var list = entries || []
  var flag = "--app-id=" + id
  for (var i = 0; i < list.length; i++) {
    var words = String(list[i].execString || "").split(/\s+/)
    if (words.indexOf(flag) >= 0) return list[i].id
  }
  if (id.indexOf("org.omarchy.") !== 0) return ""
  var command = id.slice("org.omarchy.".length)
  for (var j = 0; j < list.length; j++) {
    var program = String((list[j].command || [])[0] || "")
    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j].id
  }
  return ""
}

// A web app's window is named after the address it opened at, and its launcher
// names only the window the app starts at. One opened further into the app,
// such as HEY's compose window from an email link or a Zoom meeting, is no
// entry's class, so the entry whose own window is on the same host claims it.
// Entries are { id, startupClass }.
function webAppEntryId(appId, entries) {
  var id = String(appId || "")
  var end = id.indexOf("__")
  if (id.indexOf("chrome-") !== 0 || end <= "chrome-".length) return ""
  var host = id.slice(0, end + 2)
  var list = entries || []
  for (var i = 0; i < list.length; i++) {
    if (String(list[i].startupClass || "").indexOf(host) === 0) return list[i].id
  }
  return ""
}

// Icon names to try for a dock slot in order, matching the titlebars plugin:
// the claiming entry's icon if it has one, else the window's app id, and for
// unclaimed Omarchy windows (org.omarchy.<name> or Omarchy) the suffix and
// then Omarchy's own icon.
function iconCandidates(entryIcon, key) {
  var icon = String(entryIcon || "").trim()
  if (icon) return [icon]
  var id = String(key || "").trim()
  if (!id) return []
  var names = [id]
  if (id.indexOf("org.omarchy.") === 0) {
    var suffix = id.slice("org.omarchy.".length)
    if (suffix && suffix !== "omarchy") names.push(suffix)
    names.push("omarchy")
  } else if (id.toLowerCase() === "omarchy" && id !== "omarchy") {
    names.push("omarchy")
  }
  return names
}

// The launcher's Terminal and Browser open the default terminal and browser,
// whose windows carry that app's own id. A pinned Terminal or Browser claims
// the windows of any app in its category, unless that app is pinned itself.
var STAND_INS = [
  { id: "omarchy-terminal", category: "TerminalEmulator" },
  { id: "omarchy-browser", category: "WebBrowser" }
]

function standInKey(key, categories, pinned) {
  var pins = pinned || []
  if (pins.indexOf(key) >= 0) return key
  for (var i = 0; i < STAND_INS.length; i++) {
    var standIn = STAND_INS[i]
    if (key !== standIn.id && pins.indexOf(standIn.id) >= 0 && (categories || []).indexOf(standIn.category) >= 0)
      return standIn.id
  }
  return key
}

// Pinned apps come first, in pin order, whether or not they run. Running apps
// that are not pinned follow in the order their first window appeared. Each
// window is { key, hasEntry, workspaceId, ... } where key is the desktop id of
// the entry that claims it.
function buildItems(pinned, windows) {
  var items = []
  var byKey = {}

  function itemFor(key, isPinned) {
    if (!byKey[key]) {
      byKey[key] = { key: key, pinned: isPinned, windows: [] }
      items.push(byKey[key])
    }
    return byKey[key]
  }

  for (var i = 0; i < (pinned || []).length; i++) {
    if (pinned[i]) itemFor(pinned[i], true)
  }

  for (var j = 0; j < (windows || []).length; j++) {
    var window = windows[j]
    if (isDockWindow(window)) itemFor(window.key, false).windows.push(window)
  }

  return items
}

// Puts the items in the dock's own order, which the dock keeps for the
// session: an app keeps its slot while it stays in the dock, and an app that
// joins goes at the end. Items the order does not know yet follow in the order
// buildItems gave them.
function orderItems(items, order) {
  var byKey = {}
  for (var i = 0; i < (items || []).length; i++) byKey[items[i].key] = items[i]
  var result = []
  var placed = {}
  for (var j = 0; j < (order || []).length; j++) {
    var key = order[j]
    if (byKey[key] && !placed[key]) {
      result.push(byKey[key])
      placed[key] = true
    }
  }
  for (var k = 0; k < (items || []).length; k++) {
    if (!placed[items[k].key]) result.push(items[k])
  }
  return result
}

// Whether the session order still shows the pins in the order they are saved
// in. Pins set from outside the dock, such as a reset to the defaults, can
// disagree with it.
function orderKeepsPins(order, pins) {
  var items = (pins || []).map(function(key) { return { key: key } })
  var shown = orderItems(items, order)
  for (var i = 0; i < shown.length; i++) {
    if (shown[i].key !== pins[i]) return false
  }
  return true
}

// The order with key moved to index, counted once key has left its old slot.
function orderWithKeyAt(order, key, index) {
  var keys = (order || []).filter(function(other) { return other !== key })
  keys.splice(Math.max(0, Math.min(keys.length, index)), 0, key)
  return keys
}

// Where a dragged icon lands: its own slot moved by however many slots the
// pointer has travelled, kept within the dock.
function dropIndex(fromIndex, offset, slotSize, count) {
  if (count <= 0 || !(slotSize > 0)) return fromIndex
  var target = fromIndex + Math.round(offset / slotSize)
  return Math.max(0, Math.min(count - 1, target))
}

// The pins to save for the dock's order: the pinned apps in that order, then
// pins the dock is not showing, because their app is not installed, as they
// were. pinned holds the pinned desktop ids as keys.
function pinsInOrder(order, pinned, allPinned) {
  var result = (order || []).filter(function(key) { return pinned[key] === true })
  for (var i = 0; i < (allPinned || []).length; i++) {
    if (result.indexOf(allPinned[i]) === -1 && (order || []).indexOf(allPinned[i]) === -1) result.push(allPinned[i])
  }
  return result
}

// The window a click on an app brings forward. Windows on the workspace in
// front of the user come first, then minimized ones, which come back to it,
// and only then those on other workspaces. Clicking again while one of them
// is focused moves on to the next in that order. Windows are
// { workspaceId, minimized, activated }.
function pickWindow(windows, workspaceId) {
  var list = windows || []
  if (list.length === 0) return -1

  function rank(window) {
    if (window.minimized) return 1
    return window.workspaceId === workspaceId ? 0 : 2
  }

  var order = list.map(function(window, index) { return index })
  order.sort(function(a, b) { return rank(list[a]) - rank(list[b]) || a - b })

  for (var i = 0; i < order.length; i++) {
    if (list[order[i]].activated) return order[(i + 1) % order.length]
  }
  return order[0]
}

// Cycle through an app's non-minimized open windows in stable index order so
// stepping across workspaces never ping-pongs when the focused workspace moves.
// When no window of the app is currently focused, prefers a window on the
// active workspace first. Returns -1 when there are no non-minimized windows.
function cycleWindow(windows, workspaceId, direction) {
  var list = windows || []
  var eligible = []
  for (var i = 0; i < list.length; i++) {
    if (!list[i].minimized) eligible.push(i)
  }
  if (eligible.length === 0) return -1

  var step = direction < 0 ? -1 : 1
  for (var j = 0; j < eligible.length; j++) {
    if (list[eligible[j]].activated) return eligible[(j + step + eligible.length) % eligible.length]
  }
  for (var k = 0; k < eligible.length; k++) {
    if (list[eligible[k]].workspaceId === workspaceId) return eligible[k]
  }
  return eligible[0]
}


// The window a click on the app brings forward, or -1 to launch it instead.
// The mode is the app's X-Omarchy-Dock-Click: "new" launches, since each
// window is wanted fresh, and "workspace" brings back a window only from the
// workspace in front of the user, since one elsewhere was opened for other
// work. Either way a minimized window comes back first, since the dock is
// the only way back to it. Any other mode picks among all the app's windows.
function pickClickWindow(mode, windows, workspaceId) {
  var list = windows || []
  if (mode !== "new" && mode !== "workspace") return pickWindow(list, workspaceId)

  var candidates = []
  for (var i = 0; i < list.length; i++) {
    if (list[i].minimized || (mode === "workspace" && list[i].workspaceId === workspaceId)) candidates.push(i)
  }
  var picked = pickWindow(candidates.map(function(index) { return list[index] }), workspaceId)
  return picked < 0 ? -1 : candidates[picked]
}

// Reads the saved layout from a workspace's mode file, as written by
// omarchy-hyprland-workspace-layout-toggle.
function parseWorkspaceMode(text) {
  var match = String(text || "").match(/mode\s*=\s*"([a-z]+)"/)
  return match ? match[1] : ""
}

// Reads the saved default layout from workspace-layouts/default.lua, as
// written by omarchy-hyprland-workspace-layout-default.
function parseDefaultMode(text) {
  var match = String(text || "").match(/default\s*=\s*"([a-z]+)"/)
  return match ? match[1] : ""
}

// A workspace's effective layout, matching omarchy-hyprland-workspace-layout-current:
// its own saved mode wins, then the saved default, then Hyprland's tiled layout
// for that workspace, and finally dwindle.
function resolveWorkspaceMode(workspaceText, defaultText, tiledLayout) {
  return parseWorkspaceMode(workspaceText)
    || parseDefaultMode(defaultText)
    || String(tiledLayout || "").trim()
    || "dwindle"
}

// Summarizes a workspace's toplevels in one pass: whether any window sits on
// it, and the highest Hyprland fullscreen mode (1 = maximized, 2/3 = fullscreen).
function workspaceWindowState(toplevels, workspaceId) {
  var occupied = false
  var fullscreenMode = 0
  var list = toplevels || []
  for (var i = 0; i < list.length; i++) {
    var toplevel = list[i]
    if (!toplevel || !toplevel.workspace || toplevel.workspace.id !== workspaceId) continue
    occupied = true
    var ipc = toplevel.lastIpcObject
    var mode = ipc && ipc.fullscreen ? ipc.fullscreen : 0
    if (mode > fullscreenMode) fullscreenMode = mode
  }
  return { occupied: occupied, fullscreenMode: fullscreenMode }
}

// Physical pixel size to decode an icon at: at least 2x logical for clean
// mipmap downsampling on 1x displays, and scaled up to cover peak hover or
// magnification on HiDPI screens without re-decoding mid-animation.
function iconPixelSize(iconSize, maxScale, devicePixelRatio) {
  var size = Math.max(0, Number(iconSize) || 0)
  if (size === 0) return 0
  var scale = Number(maxScale) > 0 ? Number(maxScale) : 1
  var dpr = Number(devicePixelRatio) > 0 ? Number(devicePixelRatio) : 1
  return Math.ceil(size * Math.max(2, scale * dpr))
}

if (typeof module !== "undefined") {
  module.exports = {
    normalizePosition: normalizePosition,
    normalizeVisibility: normalizeVisibility,
    normalizeBackground: normalizeBackground,
    MAGNIFICATION_SCALE: MAGNIFICATION_SCALE,
    MAGNIFICATION_RADIUS_SLOTS: MAGNIFICATION_RADIUS_SLOTS,
    normalizeMagnification: normalizeMagnification,
    normalizeLabels: normalizeLabels,
    magnificationExpansion: magnificationExpansion,
    magnificationLayout: magnificationLayout,
    runningDividerIndex: runningDividerIndex,
    isVertical: isVertical,
    windowOrigin: windowOrigin,
    nearestEdge: nearestEdge,
    normalizeId: normalizeId,
    pinnedIds: pinnedIds,
    isDockWindow: isDockWindow,
    isMinimizedWorkspace: isMinimizedWorkspace,
    claimingEntryId: claimingEntryId,
    webAppEntryId: webAppEntryId,
    iconCandidates: iconCandidates,
    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
    orderKeepsPins: orderKeepsPins,
    orderWithKeyAt: orderWithKeyAt,
    dropIndex: dropIndex,
    pinsInOrder: pinsInOrder,
    pickWindow: pickWindow,
    cycleWindow: cycleWindow,
    pickClickWindow: pickClickWindow,
    parseWorkspaceMode: parseWorkspaceMode,
    parseDefaultMode: parseDefaultMode,
    resolveWorkspaceMode: resolveWorkspaceMode,
    workspaceWindowState: workspaceWindowState,
    iconPixelSize: iconPixelSize
  }
}
