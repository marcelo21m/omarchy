#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

export OMARCHY_PATH="$ROOT"

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

ROOT="$ROOT" run_node_test <<'JS'
const dock = requireFromRoot('shell/plugins/dock/DockModel.js')

assertEqual(dock.normalizePosition('left'), 'left', 'dock accepts a valid position')
assertEqual(dock.normalizePosition(' Top '), 'top', 'dock reads a position loosely')
assertEqual(dock.normalizePosition('diagonal'), 'bottom', 'dock falls back to the bottom')
assertEqual(dock.normalizePosition(undefined), 'bottom', 'dock sits at the bottom by default')
assert(dock.isVertical('right') && !dock.isVertical('top'), 'dock runs vertically on the left and right')
assertEqual(dock.normalizeVisibility(undefined), 'first-app', 'dock hides once its workspace has a window by default')
assertEqual(dock.normalizeVisibility('always'), 'always', 'dock accepts a valid visibility')
assertEqual(dock.normalizeVisibility('off'), 'off', 'dock can be turned off')
assertEqual(dock.normalizeVisibility('sometimes'), 'first-app', 'dock falls back from an unknown visibility')
assertEqual(dock.normalizeVisibility(undefined, true), 'hidden', 'a config that auto-hid the dock keeps it hidden')
assertEqual(dock.normalizeVisibility('always', true), 'always', 'a visibility wins over the old auto-hide')
assertEqual(dock.normalizeBackground(undefined), 'none', 'dock background defaults to none')
assertEqual(dock.normalizeBackground(' Glassy '), 'glassy', 'dock accepts a valid background loosely')
assertEqual(dock.normalizeBackground('frosted', 'opaque'), 'opaque', 'dock falls back to its default background')
assertEqual(dock.normalizeBackground('frosted', 'invalid'), 'none', 'dock falls back to none when default background is unknown')
assertEqual(dock.runningDividerIndex([{ pinned: true }, { pinned: true }, { pinned: false }]), 2, 'divider sits between contiguous pinned apps and running apps')
assertEqual(dock.runningDividerIndex([{ pinned: true }, { pinned: true }]), -1, 'no divider when only pinned apps show')
assertEqual(dock.runningDividerIndex([{ pinned: false }, { pinned: false }]), -1, 'no divider when no pinned apps show')
assertEqual(dock.runningDividerIndex([{ pinned: true }, { pinned: false }, { pinned: true }]), -1, 'no divider when an unpinned app sits inside the pinned section')

assertEqual(dock.normalizeMagnification(undefined), false, 'dock magnification defaults to off')
assertEqual(dock.normalizeMagnification(true), true, 'dock magnification accepts boolean true')
assertEqual(dock.normalizeMagnification('on'), true, 'dock magnification accepts string on')
assertEqual(dock.normalizeMagnification('off', true), false, 'dock magnification accepts explicit off over fallback')
assertEqual(dock.normalizeMagnification('maybe', true), true, 'dock magnification falls back when value is unknown')

const exp = dock.magnificationExpansion(36, 1.55, 2.4)
assert(exp.alongHalf > 0 && exp.across === 20, 'magnificationExpansion bounds outward and sideways growth')

const restMag = dock.magnificationLayout(5, 130, 52, 36, 1.55, 2.4, 0, 2)
assertDeepEqual(restMag.scales, [1, 1, 1, 1, 1], 'magnificationLayout stays at 1x when blend is 0')
assertEqual(restMag.totalExtra, 0, 'magnificationLayout adds no width when blend is 0')

const centerMag = dock.magnificationLayout(5, 2.5 * 52, 52, 36, 1.55, 2.4, 1, 2)
assert(Math.abs(centerMag.scales[2] - 1.55) < 1e-6, 'center slot under pointer reaches peak magnification scale')
assert(Math.abs(centerMag.scales[1] - centerMag.scales[3]) < 1e-6 && centerMag.scales[1] > 1 && centerMag.scales[1] < 1.55, 'immediate neighbors scale symmetrically between 1x and peak')
assert(Math.abs(centerMag.shifts[2]) < 1e-6, 'center slot stays stationary when pointer is centered on the dock')
assert(Math.abs(centerMag.shifts[0] + centerMag.shifts[4]) < 1e-6 && centerMag.shifts[0] < 0, 'outer slots shift symmetrically away from the center')
assert(
  Math.abs((3.5 * 52 + centerMag.shifts[3]) - (2.5 * 52 + centerMag.shifts[2]) - (52 + (centerMag.extras[2] + centerMag.extras[3]) / 2)) < 1e-6,
  'adjacent magnified icons keep constant inset spacing without overlapping'
)
assert(
  Math.abs((3 * 52 + centerMag.dividerShift) - ((2.5 * 52 + centerMag.shifts[2]) + (52 + centerMag.extras[2]) / 2)) < 1e-6,
  'dividerShift tracks the exact boundary between the last pinned slot and first running slot'
)
assertEqual(dock.nearestEdge(100, 500, 1600, 1000, 'top'), 'left', 'a dock dragged near the left edge moves there')
assertEqual(dock.nearestEdge(800, 40, 1600, 1000, 'top'), 'left', "a dock dragged to the bar's edge goes to the next closest one")
assertEqual(dock.nearestEdge(800, 40, 1600, 1000, ''), 'top', 'without a bar every edge is open to the dock')

assertDeepEqual(
  dock.pinnedIds({ pinned: ['chromium', 'org.gnome.Nautilus.desktop', 'chromium', ''] }, { pinned: ['spotify'] }),
  ['chromium', 'org.gnome.Nautilus'],
  'dock pins each desktop id once, without its .desktop suffix'
)
assertDeepEqual(dock.pinnedIds({}, { pinned: ['spotify'] }), ['spotify'], 'dock falls back to the default pins')
assertDeepEqual(dock.pinnedIds({ pinned: [] }, { pinned: ['spotify'] }), [], 'dock keeps an emptied pin list empty')

const app = (key, id, extra) => Object.assign({ key, id, hasEntry: true, workspaceId: 3 }, extra)
const items = dock.buildItems(['chromium', 'Alacritty'], [
  app('signal', 1),
  app('chromium', 2),
  app('signal', 3),
  app('org.omarchy.agent', 4, { hasEntry: false }),
  app('foot', 5, { workspaceId: -98 })
])
assertDeepEqual(
  items.map(item => [item.key, item.pinned, item.windows.map(window => window.id)]),
  [
    ['chromium', true, [2]],
    ['Alacritty', true, []],
    ['signal', false, [1, 3]]
  ],
  'dock lists pinned apps first, then running apps grouped by app, leaving out helpers and special workspaces'
)

assert(!dock.isDockWindow(app('foot', 6, { workspaceId: 0 })), 'dock leaves out windows without a regular workspace')
assert(
  dock.isDockWindow(app('xeyes', 7, { hasEntry: false, workspaceId: -99, minimized: true })),
  'dock keeps a minimized window without a desktop entry, so it can come back'
)
assertEqual(dock.dropIndex(2, 0, 40, 6), 2, 'dock keeps a barely dragged app in its slot')
assertEqual(dock.dropIndex(2, 85, 40, 6), 4, 'dock lands a dragged app as many slots on as the pointer went')
assertEqual(dock.dropIndex(2, -500, 40, 6), 0, 'dock lands an app dragged past the start in the first slot')
assertEqual(dock.dropIndex(2, 500, 40, 6), 5, 'dock lands an app dragged past the end in the last slot')

const allPins = ['chromium', 'Alacritty', 'spotify-not-installed', 'signal']
const pinned = { chromium: true, Alacritty: true, signal: true }
assertDeepEqual(
  dock.pinsInOrder(['signal', 'chromium', 'Alacritty', 'slack'], pinned, allPins),
  ['signal', 'chromium', 'Alacritty', 'spotify-not-installed'],
  'dock saves pins in its order, keeping pins it does not show'
)
assertDeepEqual(
  dock.pinsInOrder(['chromium', 'slack', 'Alacritty', 'signal'], Object.assign({ slack: true }, pinned), allPins),
  ['chromium', 'slack', 'Alacritty', 'signal', 'spotify-not-installed'],
  'dock pins a running app dragged in among the pins'
)

assertDeepEqual(
  dock.orderWithKeyAt(['chromium', 'Alacritty', 'signal'], 'obsidian', 1),
  ['chromium', 'obsidian', 'Alacritty', 'signal'],
  'dock puts an app dropped from the app grid where it lands'
)
assertDeepEqual(
  dock.orderWithKeyAt(['chromium', 'Alacritty', 'signal'], 'chromium', 2),
  ['Alacritty', 'signal', 'chromium'],
  'dock moves an app it already shows to where it is dropped'
)
assertDeepEqual(
  dock.orderWithKeyAt(['chromium', 'slack', 'signal'], 'slack', 3),
  ['chromium', 'signal', 'slack'],
  'dock puts an app kept in the dock at the end'
)

const terminalEntries = [
  { id: 'nvim', execString: 'nvim %F', command: ['nvim', '%F'], runInTerminal: true },
  { id: 'HEY TUI', execString: 'xdg-terminal-exec --app-id=org.omarchy.hey -e hey tui', command: ['xdg-terminal-exec', '--app-id=org.omarchy.hey', '-e', 'hey', 'tui'], runInTerminal: false },
  { id: 'btop', execString: '/usr/bin/btop', command: ['/usr/bin/btop'], runInTerminal: true }
]
assertEqual(dock.claimingEntryId('org.omarchy.nvim', terminalEntries), 'nvim', 'dock gives Neovim launched by the TUI launcher its own entry')
assertEqual(dock.claimingEntryId('org.omarchy.btop', terminalEntries), 'btop', 'dock matches a terminal entry by its program name')

const standIns = ['omarchy-terminal', 'omarchy-browser']
assertEqual(dock.standInKey('foot', ['System', 'TerminalEmulator'], standIns), 'omarchy-terminal', 'a pinned Terminal claims the terminal it opened')
assertEqual(dock.standInKey('google-chrome', ['Network', 'WebBrowser'], standIns), 'omarchy-browser', 'a pinned Browser claims the browser it opened')
assertEqual(dock.standInKey('foot', ['TerminalEmulator'], ['foot', 'omarchy-terminal']), 'foot', 'a terminal pinned itself keeps its own windows')
assertEqual(dock.standInKey('foot', ['TerminalEmulator'], []), 'foot', 'an unpinned Terminal claims nothing')
assertEqual(dock.standInKey('YouTube', ['Network'], standIns), 'YouTube', 'a web app keeps its own windows')
assertEqual(dock.claimingEntryId('org.omarchy.hey', terminalEntries), 'HEY TUI', 'dock matches an entry that hands the terminal its app id')
assertEqual(dock.claimingEntryId('org.omarchy.agent', terminalEntries), '', 'dock leaves an app id no entry claims unclaimed')
assertEqual(dock.claimingEntryId('Alacritty', terminalEntries), '', 'dock leaves a terminal of its own to its own entry')

const webAppEntries = [
  { id: 'Zoom', startupClass: 'chrome-app.zoom.us__wc_home-Default' },
  { id: 'HEY', startupClass: 'chrome-app.hey.com__-Default' }
]
assertEqual(dock.webAppEntryId('chrome-app.hey.com__messages_new-Default', webAppEntries), 'HEY', 'dock gives a window opened further into a web app to that app')
assertEqual(dock.webAppEntryId('chrome-app.zoom.us__wc_join_123-Default', webAppEntries), 'Zoom', 'dock gives a web app window on another path to the app on its host')
assertEqual(dock.webAppEntryId('chrome-hey.com__-Default', webAppEntries), '', 'dock leaves a web app on another host unclaimed')
assertEqual(dock.webAppEntryId('google-chrome', webAppEntries), '', 'dock leaves a browser window to the browser')

assertDeepEqual(dock.iconCandidates('omarchy-agent', 'omarchy-agent'), ['omarchy-agent'], 'dock uses the claiming entry icon when it has one')
assertDeepEqual(dock.iconCandidates('', 'org.omarchy.terminal'), ['org.omarchy.terminal', 'terminal', 'omarchy'], 'dock tries the suffix then Omarchy icon for unclaimed org.omarchy windows')
assertDeepEqual(dock.iconCandidates('', 'org.omarchy.omarchy'), ['org.omarchy.omarchy', 'omarchy'], 'dock does not repeat omarchy when the suffix is omarchy')
assertDeepEqual(dock.iconCandidates('', 'Omarchy'), ['Omarchy', 'omarchy'], 'dock falls back to the omarchy icon for Omarchy windows')
assertDeepEqual(dock.iconCandidates('', 'xeyes'), ['xeyes'], 'dock leaves other unclaimed windows with their app id')
assertDeepEqual(dock.iconCandidates('', ''), [], 'dock yields no candidates for an empty key')

assertDeepEqual(
  dock.orderItems([{ key: 'chromium' }, { key: 'signal' }, { key: 'slack' }, { key: 'foot' }], ['slack', 'gone', 'chromium']).map(item => item.key),
  ['slack', 'chromium', 'signal', 'foot'],
  'dock keeps its own order, with apps that join going at the end'
)

assert(dock.orderKeepsPins(['slack', 'foot', 'chromium'], ['slack', 'chromium', 'signal']), 'dock order holds while the saved pins follow it')
assert(dock.orderKeepsPins([], ['slack', 'chromium']), 'dock without an order of its own follows the saved pins')
assert(!dock.orderKeepsPins(['slack', 'chromium'], ['chromium', 'slack']), 'dock order gives way to pins saved in another order')
assert(!dock.orderKeepsPins(['slack', 'chromium'], ['signal', 'slack', 'chromium']), 'dock order gives way to a pin saved ahead of it')
const foot = [
  { workspaceId: 2, minimized: false, activated: false },
  { workspaceId: -99, minimized: true, activated: false },
  { workspaceId: 4, minimized: false, activated: false }
]
assertEqual(dock.pickWindow(foot, 4), 2, 'dock brings forward the window on the workspace in front of the user first')
assertEqual(dock.pickWindow(foot, 3), 1, 'dock restores a minimized window before leaving for another workspace')
assertEqual(dock.pickWindow(foot.map((w, i) => Object.assign({}, w, { activated: i === 2 })), 4), 1, 'dock cycles from the window here to the minimized one')
assertEqual(dock.pickWindow([], 4), -1, 'dock has no window to pick for an app that is not running')
assertEqual(dock.pickClickWindow('', foot, 3), 1, 'a click on a running app brings a window forward')
assertEqual(dock.pickClickWindow('new', foot, 4), 1, 'a click on an app that asks for new windows restores a minimized one first')
assertEqual(dock.pickClickWindow('new', [foot[0], foot[2]], 4), -1, 'a click on an app that asks for new windows starts another')
assertEqual(dock.pickClickWindow('workspace', foot, 4), 2, 'a click on a workspace app brings forward the one on this workspace')
assertEqual(dock.pickClickWindow('workspace', foot, 3), 1, 'a click on a workspace app restores a minimized one rather than leaving for another workspace')
assertEqual(dock.pickClickWindow('workspace', [foot[0], foot[2]], 3), -1, 'a click on a workspace app opens another when none is on this workspace')

assertEqual(
  dock.parseWorkspaceMode('o.workspace_mode({ workspace = "2", mode = "floating" })\n'),
  'floating',
  'dock parses a workspace mode file'
)
assertEqual(dock.parseWorkspaceMode(''), '', 'dock returns empty mode when a workspace file is empty or missing')
assertEqual(
  dock.parseDefaultMode('o.workspace_mode({ default = "scrolling" })\n'),
  'scrolling',
  'dock parses the default workspace layout file'
)
assertEqual(
  dock.resolveWorkspaceMode('o.workspace_mode({ workspace = "1", mode = "floating" })', 'o.workspace_mode({ default = "dwindle" })', 'scrolling'),
  'floating',
  'a workspace mode file wins over default and tiledLayout'
)
assertEqual(
  dock.resolveWorkspaceMode('', 'o.workspace_mode({ default = "floating" })', 'dwindle'),
  'floating',
  'the saved default layout wins over Hyprland tiledLayout'
)
assertEqual(
  dock.resolveWorkspaceMode('', '', 'scrolling'),
  'scrolling',
  'Hyprland tiledLayout is used when no workspace layout files are saved'
)
assertEqual(
  dock.resolveWorkspaceMode('', '', ''),
  'dwindle',
  'workspace layout falls back to dwindle when no source reports a mode'
)

assertDeepEqual(
  dock.workspaceWindowState([
    { workspace: { id: 2 }, lastIpcObject: { fullscreen: 2 } },
    { workspace: { id: 1 }, lastIpcObject: { fullscreen: 1 } },
    { workspace: { id: 1 }, lastIpcObject: { fullscreen: 0 } }
  ], 1),
  { occupied: true, fullscreenMode: 1 },
  'workspaceWindowState summarizes occupied and highest fullscreen mode for the workspace in one pass'
)
assertDeepEqual(
  dock.workspaceWindowState([
    { workspace: { id: 2 }, lastIpcObject: { fullscreen: 2 } }
  ], 1),
  { occupied: false, fullscreenMode: 0 },
  'workspaceWindowState reports unoccupied when windows sit on other workspaces'
)

assertEqual(dock.iconPixelSize(36, 1.15, 1), 72, 'iconPixelSize keeps a 2x floor on 1x displays')
assertEqual(dock.iconPixelSize(36, 1.15, 2), 83, 'iconPixelSize covers peak hover scale on 2x HiDPI displays')
assertEqual(dock.iconPixelSize(36, 1.15, 3), 125, 'iconPixelSize scales cleanly on 3x HiDPI displays')
assertEqual(dock.iconPixelSize(56, 1, 2.5), 140, 'iconPixelSize scales AppGrid icons on fractional HiDPI displays')
assertEqual(dock.iconPixelSize(0, 1.15, 2), 0, 'iconPixelSize returns 0 for an empty icon size')

assertDeepEqual(
  dock.windowOrigin('bottom', 1728, 1117, 600, 110, [0, 32, 0, 0]),
  { x: 564, y: 1007 },
  'windowOrigin centers a bottom dock horizontally and aligns it to the bottom'
)
assertDeepEqual(
  dock.windowOrigin('top', 1728, 1117, 600, 110, [0, 32, 0, 0]),
  { x: 564, y: 32 },
  'windowOrigin places a top dock below the top reserved zone'
)
assertDeepEqual(
  dock.windowOrigin('left', 1728, 1117, 110, 600, [0, 32, 0, 0]),
  { x: 0, y: 275 },
  'windowOrigin centers a left dock inside the non-reserved vertical span'
)
assertDeepEqual(
  dock.windowOrigin('right', 1728, 1117, 110, 600, [0, 32, 20, 0]),
  { x: 1598, y: 275 },
  'windowOrigin aligns a right dock against the right reserved edge'
)

assertEqual(dock.normalizeLabels(undefined), true, 'normalizeLabels defaults to true')
assertEqual(dock.normalizeLabels(false), false, 'normalizeLabels honors boolean false')
assertEqual(dock.normalizeLabels('off'), false, 'normalizeLabels normalizes string off')
assertEqual(dock.normalizeLabels('on'), true, 'normalizeLabels normalizes string on')

// Multi-step 3-workspace cycle must visit every non-minimized window without ping-ponging
const multiWs = [
  { workspaceId: 1, minimized: false, activated: true },
  { workspaceId: 2, minimized: false, activated: false },
  { workspaceId: 3, minimized: false, activated: false },
  { workspaceId: 4, minimized: true, activated: false }
]
const visited = []
let activeIdx = 0
for (let step = 0; step < 3; step++) {
  const next = dock.cycleWindow(multiWs, multiWs[activeIdx].workspaceId, 1)
  visited.push(next)
  multiWs[activeIdx].activated = false
  multiWs[next].activated = true
  activeIdx = next
}
assertDeepEqual(visited, [1, 2, 0], 'cycleWindow visits all 3 workspaces in stable ring order without skipping or un-minimizing')
assertEqual(dock.cycleWindow(multiWs, 1, -1), 2, 'cycleWindow wraps backward symmetrically')
assertEqual(dock.cycleWindow([{ workspaceId: 1, minimized: true, activated: false }], 1, 1), -1, 'cycleWindow skips minimized-only windows')
assertEqual(dock.cycleWindow([], 1, 1), -1, 'cycleWindow returns -1 when no windows exist')

const fs = require('fs')
const vm = require('vm')
const dockQml = fs.readFileSync(path.join(root, 'shell/plugins/dock/Dock.qml'), 'utf8')
const bringForwardFn = dockQml.match(/function bringForward\(window\) \{[\s\S]*?\n  \}/)[0]
const dispatches = []
const unsets = []
const dockCtx = {
  Hyprland: {
    focusedMonitor: { activeWorkspace: { id: 2 } },
    dispatch(expr) { dispatches.push(expr) }
  },
  scheduleNoAnimUnset(addr) { unsets.push(addr) }
}
vm.runInNewContext(bringForwardFn, dockCtx)

let fallbackActivated = 0
dockCtx.bringForward({ address: '0x1" }); os.execute("id"); --', minimized: false, toplevel: { activate() { fallbackActivated += 1 } } })
assertEqual(dispatches.length, 0, 'dock bringForward rejects non-hex window addresses before Lua dispatch')
assertEqual(fallbackActivated, 1, 'dock bringForward falls back to toplevel.activate on invalid address')

dockCtx.bringForward({ address: 'deadbeef', minimized: false, toplevel: { activate() {} } })
assert(dispatches.length === 2 && dispatches.every(d => d.includes('address:0xdeadbeef')), 'dock bringForward dispatches valid hex addresses in-process')

dispatches.length = 0
dockCtx.bringForward({ address: '0xabcd', minimized: true, toplevel: { activate() {} } })
assertEqual(dispatches.length, 4, 'dock bringForward restores minimized windows and brings them forward in-process')
assertDeepEqual(unsets, ['0xabcd'], 'dock bringForward schedules no_anim unset after restoring a minimized window')

const appLibraryQml = fs.readFileSync(path.join(root, 'shell/services/AppLibrary.qml'), 'utf8')
const iconSourceFn = appLibraryQml.match(/function iconSource\(icon\) \{[\s\S]*?\n  \}/)[0]
const iconForFn = dockQml.match(/function iconFor\(item\) \{[\s\S]*?\n  \}/)[0]
const libState = {
  iconIndex: {
    omarchy: '/user/icons/hicolor/scalable/apps/omarchy.svg',
    cliamp: '/user/icons/hicolor/scalable/apps/cliamp.svg',
    'application-x-executable': '/user/icons/hicolor/scalable/apps/application-x-executable.svg'
  },
  themeRevision: 3,
  userIconsPath: '/user/icons/'
}
const libCtx = {
  root: libState,
  Util: { fileUrl: p => 'file://' + p },
  Quickshell: { iconPath: name => name === 'application-x-executable' ? 'image://icon/' + name : '' }
}
vm.runInNewContext(iconSourceFn, libCtx)
const iconDockCtx = {
  DockModel: dock,
  root: { appLibrary: { iconSource: libCtx.iconSource } },
  entryFor: item => item && item.key === 'omarchy-agent' ? { icon: 'omarchy-agent' } : null,
  Quickshell: libCtx.Quickshell
}
vm.runInNewContext(iconForFn, iconDockCtx)
assertEqual(
  iconDockCtx.iconFor({ key: 'org.omarchy.terminal' }),
  'file:///user/icons/hicolor/scalable/apps/omarchy.svg?theme=3',
  'dock gives an unclaimed org.omarchy.terminal window the themed omarchy icon'
)
assertEqual(
  iconDockCtx.iconFor({ key: 'org.omarchy.cliamp' }),
  'file:///user/icons/hicolor/scalable/apps/cliamp.svg?theme=3',
  'dock prefers a matching suffix icon for an unclaimed org.omarchy TUI window'
)
assertEqual(
  iconDockCtx.iconFor({ key: 'Omarchy' }),
  'file:///user/icons/hicolor/scalable/apps/omarchy.svg?theme=3',
  'dock gives an unclaimed Omarchy window the themed omarchy icon'
)
assertEqual(
  iconDockCtx.iconFor({ key: 'xeyes' }),
  'file:///user/icons/hicolor/scalable/apps/application-x-executable.svg?theme=3',
  'dock falls back to the indexed application-x-executable icon for unknown apps'
)
delete libState.iconIndex['application-x-executable']
assertEqual(
  iconDockCtx.iconFor({ key: 'xeyes' }),
  'image://icon/application-x-executable',
  'dock falls back to Quickshell.iconPath when application-x-executable is not indexed yet'
)

JS

home="$TMPDIR/home"
mkdir -p "$home/.config/omarchy"
mock_bin="$TMPDIR/bin"
mkdir -p "$mock_bin"
printf '#!/bin/bash\nexit 0\n' >"$mock_bin/omarchy-shell"
chmod +x "$mock_bin/omarchy-shell"
printf '#!/bin/bash\nprintf "reload\\n" >>"%s/hyprctl-reload.log"\n' "$TMPDIR" >"$mock_bin/omarchy-restart-hyprctl"
chmod +x "$mock_bin/omarchy-restart-hyprctl"
omarchy_dock() { HOME="$home" PATH="$mock_bin:$ROOT/bin:$PATH" omarchy-dock "$@"; }

[[ $(omarchy_dock position) == "bottom" ]] || fail "dock position defaults to bottom"
omarchy_dock position left >/dev/null
jq -e '.dock.position == "left" and .version == 1' "$home/.config/omarchy/shell.json" >/dev/null ||
  fail "dock position is saved" "$(cat "$home/.config/omarchy/shell.json")"
[[ $(omarchy_dock position) == "left" ]] || fail "dock position reads back"
if omarchy_dock position diagonal 2>/dev/null; then
  fail "dock position rejects anything but top, bottom, left, and right"
fi
pass "dock position is set and read through omarchy-dock"

[[ $(omarchy_dock visibility) == "first-app" ]] || fail "dock visibility defaults to first-app"
omarchy_dock visibility always >/dev/null
jq -e '.dock.visibility == "always"' "$home/.config/omarchy/shell.json" >/dev/null ||
  fail "dock visibility is saved" "$(cat "$home/.config/omarchy/shell.json")"
[[ $(omarchy_dock visibility) == "always" ]] || fail "dock visibility reads back"
if omarchy_dock visibility sometimes 2>/dev/null; then
  fail "dock visibility rejects anything but always, first-app, hidden, and off"
fi
omarchy_dock visibility first-app >/dev/null
pass "dock visibility is set and read through omarchy-dock"

dock_glass_toggle="$home/.local/state/omarchy/toggles/hypr/dock-glassy.lua"
[[ $(omarchy_dock background) == "none" ]] || fail "dock background defaults to none"
: >"$TMPDIR/hyprctl-reload.log"
omarchy_dock background glassy >/dev/null
jq -e '.dock.background == "glassy"' "$home/.config/omarchy/shell.json" >/dev/null ||
  fail "dock background glassy is saved" "$(cat "$home/.config/omarchy/shell.json")"
[[ $(omarchy_dock background) == "glassy" ]] || fail "dock background reads back glassy"
[[ -f $dock_glass_toggle ]] || fail "a glassy dock installs the dock-glassy Hyprland toggle"
[[ -s $TMPDIR/hyprctl-reload.log ]] || fail "a glassy dock reloads Hyprland"
: >"$TMPDIR/hyprctl-reload.log"
omarchy_dock background glassy >/dev/null
[[ ! -s $TMPDIR/hyprctl-reload.log ]] || fail "setting the same glassy dock background does not reload Hyprland again"
omarchy_dock background opaque >/dev/null
[[ $(omarchy_dock background) == "opaque" && ! -f $dock_glass_toggle ]] || fail "an opaque dock removes the dock-glassy toggle"
: >"$TMPDIR/hyprctl-reload.log"
omarchy_dock background none >/dev/null
[[ $(omarchy_dock background) == "none" && ! -s $TMPDIR/hyprctl-reload.log ]] || fail "changing between opaque and none does not reload Hyprland"
seen=()
for _ in 1 2 3; do
  omarchy_dock background cycle >/dev/null
  seen+=("$(omarchy_dock background)")
done
[[ ${seen[*]} == "glassy opaque none" ]] || fail "dock background cycles none -> glassy -> opaque -> none" "${seen[*]}"
if omarchy_dock background frosted 2>/dev/null; then
  fail "dock background rejects unknown values"
fi
jq '.dock.background = " Glassy "' "$home/.config/omarchy/shell.json" >"$TMPDIR/edited.json" &&
  mv "$TMPDIR/edited.json" "$home/.config/omarchy/shell.json"
[[ $(omarchy_dock background) == "glassy" ]] || fail "dock background normalizes case and whitespace like QML"
omarchy_dock sync-glass
[[ -f $dock_glass_toggle ]] || fail "sync-glass installs dock-glassy when shell.json is edited directly"
omarchy_dock background none >/dev/null
pass "dock background is set, cycled, and synced with Hyprland blur through omarchy-dock"

[[ $(omarchy_dock magnification) == "off" ]] || fail "dock magnification defaults to off"
omarchy_dock magnification on >/dev/null
jq -e '.dock.magnification == true' "$home/.config/omarchy/shell.json" >/dev/null ||
  fail "dock magnification on is saved" "$(cat "$home/.config/omarchy/shell.json")"
[[ $(omarchy_dock magnification) == "on" ]] || fail "dock magnification reads back on"
omarchy_dock magnification toggle >/dev/null
[[ $(omarchy_dock magnification) == "off" ]] || fail "dock magnification toggle disables when on"
omarchy_dock magnification toggle >/dev/null
[[ $(omarchy_dock magnification) == "on" ]] || fail "dock magnification toggle enables when off"
if omarchy_dock magnification huge 2>/dev/null; then
  fail "dock magnification rejects unknown values"
fi
jq '.dock.magnification = "on"' "$home/.config/omarchy/shell.json" >"$home/.config/omarchy/shell.json.tmp" &&
  mv "$home/.config/omarchy/shell.json.tmp" "$home/.config/omarchy/shell.json"
[[ $(omarchy_dock magnification) == "on" ]] || fail "dock magnification normalizes string 'on' consistently with QML"
omarchy_dock magnification toggle >/dev/null
[[ $(omarchy_dock magnification) == "off" ]] || fail "dock magnification toggle disables string 'on'"
jq -e '.dock.magnification == false' "$home/.config/omarchy/shell.json" >/dev/null || fail "dock magnification toggle writes boolean false"
pass "dock magnification is set, toggled, and read through omarchy-dock"

[[ $(omarchy_dock labels) == "on" ]] || fail "dock labels default to on"
omarchy_dock labels off >/dev/null
jq -e '.dock.labels == false' "$home/.config/omarchy/shell.json" >/dev/null ||
  fail "dock labels off is saved" "$(cat "$home/.config/omarchy/shell.json")"
[[ $(omarchy_dock labels) == "off" ]] || fail "dock labels reads back off"
omarchy_dock labels toggle >/dev/null
[[ $(omarchy_dock labels) == "on" ]] || fail "dock labels toggle enables when off"
if omarchy_dock labels always 2>/dev/null; then
  fail "dock labels rejects unknown values"
fi
jq '.dock.labels = "off"' "$home/.config/omarchy/shell.json" >"$home/.config/omarchy/shell.json.tmp" &&
  mv "$home/.config/omarchy/shell.json.tmp" "$home/.config/omarchy/shell.json"
[[ $(omarchy_dock labels) == "off" ]] || fail "dock labels normalizes string 'off' consistently with QML"
omarchy_dock labels toggle >/dev/null
[[ $(omarchy_dock labels) == "on" ]] || fail "dock labels toggle enables string 'off'"
jq -e '.dock.labels == true' "$home/.config/omarchy/shell.json" >/dev/null || fail "dock labels toggle writes boolean true"
pass "dock labels is set, toggled, and read through omarchy-dock"

default_pins=$(jq -r '.dock.pinned[]' "$ROOT/config/omarchy/shell.json" | paste -sd " ")
[[ -n $default_pins && $(omarchy_dock pinned | paste -sd " ") == "$default_pins" ]] || fail "dock pins start from the defaults"
omarchy_dock unpin spotify >/dev/null
omarchy_dock pin com.example.App.desktop >/dev/null
omarchy_dock pin com.example.App >/dev/null
jq -e '
  .dock.pinned[-1] == "com.example.App" and
  (.dock.pinned | index("spotify")) == null and
  (.dock.pinned | map(select(. == "com.example.App")) | length) == 1 and
  .dock.position == "left"
' "$home/.config/omarchy/shell.json" >/dev/null ||
  fail "dock pins and unpins apps once each" "$(cat "$home/.config/omarchy/shell.json")"
pass "dock pins and unpins apps through omarchy-dock"

omarchy_dock pinned signal chromium.desktop signal >/dev/null
[[ $(omarchy_dock pinned | paste -sd ' ') == "signal chromium" ]] ||
  fail "dock pin order is set in one go" "$(cat "$home/.config/omarchy/shell.json")"
pass "dock pin order is set through omarchy-dock pinned"

dotfiles="$TMPDIR/dotfiles"
mkdir -p "$dotfiles"
mv "$home/.config/omarchy/shell.json" "$dotfiles/shell.json"
ln -s "$dotfiles/shell.json" "$home/.config/omarchy/shell.json"
omarchy_dock position right >/dev/null
[[ -L $home/.config/omarchy/shell.json ]] || fail "a linked shell.json stays a link"
jq -e '.dock.position == "right"' "$dotfiles/shell.json" >/dev/null ||
  fail "a linked shell.json is written where it points" "$(cat "$dotfiles/shell.json")"
rm "$home/.config/omarchy/shell.json"
mv "$dotfiles/shell.json" "$home/.config/omarchy/shell.json"
pass "dock settings write through a linked shell.json"

omarchy_dock visibility always >/dev/null
HOME="$home" PATH="$mock_bin:$ROOT/bin:$PATH" OMARCHY_PATH="$ROOT" omarchy-refresh-dock >/dev/null
jq -e --slurpfile defaults "$ROOT/config/omarchy/shell.json" '.dock == $defaults[0].dock' "$home/.config/omarchy/shell.json" >/dev/null ||
  fail "dock refresh restores the default dock" "$(cat "$home/.config/omarchy/shell.json")"
[[ $(omarchy_dock position) == "bottom" && $(omarchy_dock visibility) == "first-app" && $(omarchy_dock pinned | paste -sd " ") == "$default_pins" ]] ||
  fail "dock refresh restores position, visibility, and pins"
compgen -G "$home/.config/omarchy/shell.json.bak.*" >/dev/null || fail "dock refresh backs up the previous shell.json"
pass "dock settings and pins are restored through omarchy-refresh-dock"

# Minimizing moves a window to the dock's hidden workspace without following
# it, then focuses the workspace it left, so the next window opens there and
# not beside the minimized one.
cat >"$mock_bin/hyprctl" <<STUB
#!/bin/bash
case "\$1" in
  clients) printf '[{"address":"0xabc","workspace":{"id":3}}]\n' ;;
  activewindow) printf '{"address":"0xdef","workspace":{"id":5}}\n' ;;
  dispatch) printf '%s\n' "\$2" >>"$TMPDIR/hyprctl.log" ;;
esac
STUB
chmod +x "$mock_bin/hyprctl"
minimize() { HOME="$home" PATH="$mock_bin:$ROOT/bin:$PATH" omarchy-hyprland-window-minimize "$@"; }

minimize 0xabc
grep -qxF 'hl.dsp.window.tag({ tag = "+omarchy-minimized-from-3", window = "address:0xabc" })' "$TMPDIR/hyprctl.log" ||
  fail "minimize remembers the workspace the window left" "$(cat "$TMPDIR/hyprctl.log")"
grep -qxF 'hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:0xabc" })' "$TMPDIR/hyprctl.log" ||
  fail "minimize moves the window to the dock's hidden workspace" "$(cat "$TMPDIR/hyprctl.log")"
[[ $(tail -1 "$TMPDIR/hyprctl.log") == 'hl.dsp.focus({ workspace = "3" })' ]] ||
  fail "minimize focuses the workspace the window left" "$(cat "$TMPDIR/hyprctl.log")"
: >"$TMPDIR/hyprctl.log"
minimize
grep -qF 'hl.dsp.window.tag({ tag = "+omarchy-minimized-from-5", window = "address:0xdef" })' "$TMPDIR/hyprctl.log" &&
  grep -qF 'address:0xdef' "$TMPDIR/hyprctl.log" && [[ $(tail -1 "$TMPDIR/hyprctl.log") == 'hl.dsp.focus({ workspace = "5" })' ]] ||
  fail "minimize takes the active window when given none" "$(cat "$TMPDIR/hyprctl.log")"
pass "minimize sends a window to the dock and keeps focus on its workspace"

cat >"$mock_bin/hyprctl" <<STUB
#!/bin/bash
case "\$1" in
  clients) printf '[{"address":"0xabc","workspace":{"id":7},"tags":["omarchy-minimized-from-3"]}]\n' ;;
  dispatch) printf '%s\n' "\$2" >>"$TMPDIR/hyprctl.log" ;;
esac
STUB
: >"$TMPDIR/hyprctl.log"
minimize 0xabc
grep -qxF 'hl.dsp.window.tag({ tag = "-omarchy-minimized-from-3", window = "address:0xabc" })' "$TMPDIR/hyprctl.log" ||
  fail "minimize forgets the previous workspace" "$(cat "$TMPDIR/hyprctl.log")"
grep -qxF 'hl.dsp.window.tag({ tag = "+omarchy-minimized-from-7", window = "address:0xabc" })' "$TMPDIR/hyprctl.log" ||
  fail "minimize remembers the workspace it leaves this time" "$(cat "$TMPDIR/hyprctl.log")"
pass "minimize remembers only the workspace the window is leaving"

# With the dock off there is nowhere to bring a window back from, so nothing is
# minimized.
cat >"$mock_bin/hyprctl" <<STUB
#!/bin/bash
case "\$1" in
  activewindow) printf '{"address":"0x999","workspace":{"id":9}}\n' ;;
  dispatch) printf '%s\n' "\$2" >>"$TMPDIR/hyprctl.log" ;;
esac
STUB
: >"$TMPDIR/hyprctl.log"
minimize
grep -qxF 'hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:0x999" })' "$TMPDIR/hyprctl.log" ||
  fail "minimize sends a window to the dock while it is on" "$(cat "$TMPDIR/hyprctl.log")"
omarchy_dock visibility off >/dev/null
: >"$TMPDIR/hyprctl.log"
minimize
[[ ! -s $TMPDIR/hyprctl.log ]] || fail "minimize leaves windows alone while the dock is off" "$(cat "$TMPDIR/hyprctl.log")"
omarchy_dock visibility first-app >/dev/null
pass "minimize works only while the dock is on"

cat >"$mock_bin/hyprctl" <<STUB
#!/bin/bash
case "\$1" in
  clients) printf '[{"address":"0xabc","workspace":{"name":"special:minimized"},"tags":["omarchy-minimized-from-3"]},{"address":"0xdef","workspace":{"name":"2"},"tags":[]}]\n' ;;
  dispatch) printf '%s\n' "\$2" >>"$TMPDIR/hyprctl.log" ;;
esac
STUB
: >"$TMPDIR/hyprctl.log"
omarchy_dock visibility off >/dev/null
[[ $(cat "$TMPDIR/hyprctl.log") == 'hl.dsp.window.move({ workspace = "3", follow = false, window = "address:0xabc" })' ]] ||
  fail "turning the dock off returns minimized windows to their workspaces" "$(cat "$TMPDIR/hyprctl.log")"
omarchy_dock visibility first-app >/dev/null
pass "turning the dock off brings minimized windows back"

require_quickshell "app grid context menu test"
qml_fixture_scratch
trap 'qml_fixture_cleanup; rm -rf "$TMPDIR"' EXIT
run_qml_fixture dock-menu "clicking another app dismisses the open context menu without launching" Ui Commons
run_qml_fixture launch-panel "a bar panel opening ends the launch OSD and the dock pulse" Ui Commons
