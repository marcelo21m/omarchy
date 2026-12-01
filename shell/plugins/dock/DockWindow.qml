import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "DockModel.js" as DockModel

// One screen's dock. Mapped only while this screen is on a workspace that has
// one, so a session with the tiled dock turned off holds no live layer surface
// and dmabuf swapchain on its tiled workspaces. Under a fullscreen window it
// stays mapped and as it was, since the compositor keeps it out of sight:
// mapping it again would bring the dock in several frames late on the way
// back to a workspace that shows it.
PanelWindow {
  id: window
  visible: window.present

  property var dock: null

  readonly property string position: dock ? dock.position : "bottom"
  readonly property bool vertical: dock ? dock.vertical : false
  readonly property string background: dock ? dock.background : "none"
  readonly property bool hasBackground: background !== "none"
  readonly property int dividerIndex: dock ? dock.dividerIndex : -1
  // Cross-fade container colors on theme switches, matching Bar.qml. Floor the
  // glassy alpha just above dock-glassy.lua's ignore_alpha (0.3) so low-alpha
  // themes keep frosted blur across the pill interior.
  property color barBackground: Commons.Color.bar.background
  Behavior on barBackground { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  readonly property color glassBackground: Qt.rgba(barBackground.r, barBackground.g, barBackground.b, Math.max(0.32, Math.min(barBackground.a, 0.35)))
  property color barText: Commons.Color.bar.text
  Behavior on barText { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  property color indicatorAccent: Commons.Color.accent
  Behavior on indicatorAccent { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property var workspace: monitor ? monitor.activeWorkspace : null
  readonly property int workspaceId: workspace ? workspace.id : -1
  readonly property var windowState: DockModel.workspaceWindowState(Hyprland.toplevels.values, workspaceId)
  // The most fullscreen window on the workspace, as Hyprland counts it: 1 is
  // maximized, and 2 or 3 fullscreen.
  readonly property int fullscreenMode: windowState.fullscreenMode

  // Whether a fullscreen window is over the dock, worked out afresh: asked in
  // the middle of a switch of workspace, the properties above may not have
  // caught up with it yet.
  function covered() {
    return DockModel.workspaceWindowState(Hyprland.toplevels.values, workspaceId).fullscreenMode >= 2
  }
  readonly property bool floating: !!dock && dock.isFloating(workspaceId)
  // Whether the workspace has a window on it. One minimized to the dock waits
  // on a workspace of its own, so it does not count.
  readonly property bool occupied: windowState.occupied
  // Whether the dock comes out over windows: tiles run to the screen edges,
  // and so does a maximized window. A floating workspace's windows go where
  // they are put, mostly clear of it.
  readonly property bool overWindows: fullscreenMode === 1 || (!floating && occupied)
  readonly property bool present: !!dock && dock.visibility !== "off" && (floating || !!workspace)
  readonly property bool shown: present && fullscreenMode < 2
  // A hidden dock waits off screen until the pointer reaches its edge, and
  // stays while the pointer, a menu, or a drag still needs it. As it comes, the
  // dock stays out on an empty workspace, where it is the way to start
  // something, and hides once the workspace has a window. It can also be set to
  // stay out always or to hide always. A maximized window hides it either way,
  // so it can still be called up.
  readonly property bool autohide: !!dock && (dock.visibility === "hidden" || fullscreenMode === 1 || (dock.visibility === "first-app" && occupied))
  property bool revealed: false
  readonly property bool menuOpen: menuItem !== null || settingsMenu
  readonly property bool tucked: autohide && !(revealed || menuOpen || dragging || movingDock || holdOpen || insertIndex >= 0)
  readonly property bool contentShown: shown && !tucked
  readonly property bool settled: body.tuck === 0

  readonly property int gap: Style.spacing.xs
  readonly property int edgeGap: hasBackground ? Style.spacing.sm : gap
  readonly property int pillPadAlong: Style.spacing.xs
  readonly property int iconSize: Math.round(36 * Style.fontScale)
  readonly property real hoverScale: 1.15
  readonly property bool magnificationActive: !!dock && dock.magnification && !Style.reduceMotion
  readonly property real maxIconScale: magnificationActive ? DockModel.MAGNIFICATION_SCALE : hoverScale
  readonly property int iconPixelSize: DockModel.iconPixelSize(window.iconSize, window.maxIconScale, window.screen ? window.screen.devicePixelRatio : 1)
  // Each app has a square slot with its icon in the middle, and the slots run
  // straight to the edge of the dock.
  readonly property int iconInset: Style.spacing.md
  readonly property int slotSize: iconSize + iconInset * 2
  // An app that is starting pulses down to this.
  readonly property real pulseOpacity: 0.7
  // Worst-case magnification expansion so the layer surface allocates room once
  // and never resizes mid-hover.
  readonly property var magExpansion: magnificationActive
    ? DockModel.magnificationExpansion(window.iconSize, window.maxIconScale, DockModel.MAGNIFICATION_RADIUS_SLOTS)
    : ({ alongHalf: 0, across: 0 })
  // Geometry shared by the tight layer surface, mist backdrop, and auto-hide
  // trigger zone. Context menus live in DockMenu (an on-demand PopupWindow),
  // so this surface never reserves room for them.
  readonly property real mistReach: window.slotSize * 0.75
  readonly property real mistDepth: window.gap + window.slotSize * 1.9
  readonly property int edgeTriggerMargin: Math.round((window.slotSize + window.edgeGap) / 2)
  readonly property int surfaceSidePad: Math.ceil(Math.max(
    window.hasBackground ? window.edgeTriggerMargin + window.pillPadAlong : mistReach,
    edgeTriggerMargin,
    window.pillPadAlong + window.magExpansion.alongHalf + Style.spacing.xs
  ))
  readonly property int surfaceDepth: Math.ceil(window.hasBackground
    ? window.edgeGap + window.slotSize + Math.max(edgeTriggerMargin, window.magExpansion.across + Style.spacing.xs)
    : Math.max(mistDepth, window.edgeGap + window.slotSize + Math.max(edgeTriggerMargin, window.magExpansion.across + Style.spacing.xs)))
  readonly property real bodyX: window.position === "left" ? window.edgeGap - body.tuck
    : window.position === "right" ? window.width - body.width - window.edgeGap + body.tuck
    : Math.round((window.width - body.width) / 2)
  readonly property real bodyY: window.position === "top" ? window.edgeGap - body.tuck
    : window.position === "bottom" ? window.height - body.height - window.edgeGap + body.tuck
    : Math.round((window.height - body.height) / 2)
  readonly property real bodyWidth: body.width
  readonly property real bodyHeight: body.height

  // Pointer position along the dock axis (in body coordinates) coalesced to
  // once per vsync frame while tracking, and a single scene blend driving
  // every slot, the pill, and the divider in lockstep.
  property real magPointer: 0
  property real pendingMagPointer: 0
  property bool magPointerDirty: false

  function updateMagPointer(bodyPoint) {
    if (!window.magnificationActive || window.dragging) return
    var pos = window.vertical ? bodyPoint.y : bodyPoint.x
    var span = window.vertical ? body.height : body.width
    var clamped = Math.max(0, Math.min(span, pos))
    if (!window.magTracking) {
      window.magPointer = clamped
      window.pendingMagPointer = clamped
      window.magPointerDirty = false
    } else if (clamped !== window.pendingMagPointer) {
      window.pendingMagPointer = clamped
      window.magPointerDirty = true
    }
  }

  FrameAnimation {
    running: window.magPointerDirty && window.magTracking
    onTriggered: {
      window.magPointer = window.pendingMagPointer
      window.magPointerDirty = false
    }
  }
  readonly property bool magTracking: window.magnificationActive && window.contentShown
    && (magHover.hovered || bodyHover.hovered)
    && !window.hoverStale && !window.dragging && !window.movingDock && !window.menuOpen && window.insertIndex < 0
  readonly property real magBlendTarget: window.magTracking ? 1 : 0
  property real magBlend: magBlendTarget
  Behavior on magBlend {
    NumberAnimation {
      duration: Style.duration(window.magBlendTarget > 0 ? 180 : 120)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }
  readonly property var magLayout: window.magnificationActive && window.magBlend > 0
    ? DockModel.magnificationLayout(appRepeater.count + 1, window.magPointer, window.slotSize, window.iconSize, window.maxIconScale, DockModel.MAGNIFICATION_RADIUS_SLOTS, window.magBlend, window.dividerIndex)
    : ({ scales: [], extras: [], shifts: [], totalExtra: 0, dividerShift: 0 })
  // Icons pop away from the screen edge and depress back toward it on press.
  readonly property int popOrigin: position === "top" ? Item.Top
    : position === "left" ? Item.Left
    : position === "right" ? Item.Right
    : Item.Bottom
  readonly property real pressOriginX: position === "left" ? 0
    : position === "right" ? iconSize
    : iconSize / 2
  readonly property real pressOriginY: position === "top" ? 0
    : position === "bottom" ? iconSize
    : iconSize / 2

  // The app being dragged along the dock, how far the pointer has taken it,
  // and the slot it would land in.
  property int dragIndex: -1
  property int dropIndex: -1
  property real dragOffset: 0
  readonly property bool dragging: dragIndex >= 0
  // Off while a drop resets the slots: they snap to where the reorder puts
  // them rather than sliding back from where they stepped aside. Set before
  // the drag state changes, so the slots never see the reset animated.
  property bool animateShifts: true
  // After a drop the slots have moved under a pointer that has not, so what
  // they think is hovered is stale until it moves again.
  property bool hoverStale: false
  property point dropPoint
  // Where an app dragged in from the app grid would land, or -1.
  property int insertIndex: -1
  // The apps button dragged toward another screen edge moves the dock there,
  // to any edge but the bar's.
  property bool movingDock: false
  // A dock that has just moved stays out a moment, auto-hide or not, so it is
  // seen to have arrived rather than vanishing as it lands.
  property bool holdOpen: false

  function holdOpenBriefly() {
    window.holdOpen = true
    holdTimer.restart()
  }

  // A move asked for here: by the drag or the Position menu. The saved
  // position lands a moment later, so the dock is held open from the request
  // and again from its arrival. A position that arrives unasked, as the saved
  // one does at startup, holds nothing open.
  property bool moveRequested: false

  function moveTo(edge) {
    window.moveRequested = true
    window.holdOpenBriefly()
    Util.execDetached("omarchy-dock position " + edge)
  }

  onPositionChanged: {
    if (!window.moveRequested) return
    window.moveRequested = false
    window.holdOpenBriefly()
  }

  Timer {
    id: holdTimer
    interval: 1000
    onTriggered: {
      window.holdOpen = false
      if (window.autohide) hideTimer.restart()
    }
  }

  // The edge the pointer is nearest while the dock is dragged, shown by the
  // outline that previews the move.
  function trackMove(point) {
    if (!window.dock) return
    window.dock.moveScreen = window.screen
    window.dock.moveLength = window.vertical ? body.height : body.width
    window.dock.moveThickness = window.slotSize
    window.dock.moveEdge = DockModel.nearestEdge(point.x, point.y, window.screen.width, window.screen.height, window.barEdge)
  }

  function endMove() {
    window.movingDock = false
    if (!window.dock) return
    window.dock.moveEdge = ""
    window.dock.moveScreen = null
  }
  // The bar's edge, which the dock keeps off. A hidden bar holds none.
  readonly property string barEdge: dock && dock.shell && dock.shell.bar && !dock.shell.bar.barHidden ? String(dock.shell.bar.position || "top") : ""

  // Where this window sits on its screen, which a point from the app grid's
  // fullscreen surface is given in: centered on its active edge, clear of the
  // space other surfaces such as the bar reserve. Hyprland lists that space as
  // left, top, right, bottom.
  function origin() {
    var reserved = monitor && monitor.lastIpcObject && monitor.lastIpcObject.reserved ? monitor.lastIpcObject.reserved : [0, 0, 0, 0]
    var at = DockModel.windowOrigin(window.position, screen.width, screen.height, window.width, window.height, reserved)
    return Qt.point(at.x, at.y)
  }

  // An app from the app grid lands where the pointer is, once it is over the
  // dock or close to it on the inward side.
  function moveExternalDrag(screenX, screenY) {
    var at = window.origin()
    var point = Qt.point(screenX - at.x - window.bodyX, screenY - at.y - window.bodyY)
    var reach = window.slotSize
    var along = window.vertical ? point.y : point.x
    var across = window.vertical ? point.x : point.y
    var length = window.vertical ? body.height : body.width
    var depth = window.vertical ? body.width : body.height
    var near = along >= -window.slotSize && along <= length + window.slotSize && across >= -reach && across <= depth + reach
    if (window.shown && window.autohide && near) window.revealed = true
    window.insertIndex = window.shown && near ? window.slotIndexAt(point) : -1
  }

  function dropExternalDrag(screenX, screenY, key) {
    window.moveExternalDrag(screenX, screenY)
    window.settleShifts()
    if (window.insertIndex >= 0 && key && window.dock) window.dock.pinAt(key, window.insertIndex)
    window.endExternalDrag()
  }

  function endExternalDrag() {
    window.insertIndex = -1
    if (window.autohide) hideTimer.restart()
  }

  // The slot a point along the dock falls before, counting from the first app,
  // which comes after the apps button.
  function slotIndexAt(point) {
    var along = window.vertical ? point.y : point.x
    var first = window.slotSize
    var count = window.dock ? window.dock.itemModel.count : 0
    return Math.max(0, Math.min(count, Math.round((along - first) / window.slotSize)))
  }
  property var menuItem: null
  property Item menuSlot: null
  // The hovered slot and its display name, shown in DockTooltip when labels are enabled.
  property Item hoveredSlot: null
  property string hoveredLabel: ""

  function setHoverSlot(slot, label) {
    window.hoveredSlot = slot
    window.hoveredLabel = label
  }

  function clearHoverSlot(slot) {
    if (window.hoveredSlot !== slot) return
    window.hoveredSlot = null
    window.hoveredLabel = ""
  }

  onContentShownChanged: {
    if (contentShown) return
    window.hoveredSlot = null
    window.hoveredLabel = ""
  }
  // The apps button's menu: where the dock sits, the layout, and when the dock
  // is out. Hosted in DockMenu as an on-demand PopupWindow.
  property bool settingsMenu: false

  // If the app slot whose menu is open disappears (for example, an unpinned
  // app's last window closes on its own), clear the menu state so an auto-hide
  // dock is not left pinned open with no popup or focus grab.
  onMenuSlotChanged: if (!menuSlot && menuOpen) closeMenu()

  onWorkspaceIdChanged: if (dock) dock.readMode(workspaceId)
  onShownChanged: {
    if (shown) return
    closeMenu()
    endMove()
    window.revealed = false
  }
  Component.onCompleted: if (dock) dock.readMode(workspaceId)

  function openMenu(item, slot) {
    window.settingsMenu = false
    window.menuItem = item
    window.menuSlot = slot
  }

  function openSettingsMenu(slot) {
    window.menuItem = null
    window.settingsMenu = true
    window.menuSlot = slot
  }

  // The layout picked here goes to the workspace the dock is on and becomes
  // the default every workspace uses, as under Appearance > Workspace Layout.
  // Other workspaces with windows on them keep the layout they have. The
  // layout commands act on the focused workspace, so a choice on another
  // screen's dock focuses that screen first. The default is saved only when
  // it changes, as saving it reloads Hyprland, and not at all for a workspace
  // that cannot take a layout, such as a named one.
  function setLayout(mode) {
    var command = "omarchy-hyprland-workspace-layout-toggle " + mode
      + " && if [[ $(omarchy-hyprland-workspace-layout-default) != \"" + mode + "\" ]]; then omarchy-hyprland-workspace-layout-default " + mode + "; fi"
    if (window.monitor && !window.monitor.focused)
      command = "hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ monitor = \"" + window.monitor.name + "\" })") + " >/dev/null && { " + command + "; }"
    Util.execDetached(command)
  }

  function settleShifts() {
    window.animateShifts = false
    Qt.callLater(function() { window.animateShifts = true })
  }

  function endDrag() {
    window.settleShifts()
    window.hoverStale = true
    window.dragIndex = -1
    window.dropIndex = -1
    window.dragOffset = 0
  }

  function closeMenu() {
    window.menuItem = null
    window.settingsMenu = false
    window.menuSlot = null
    if (window.autohide) hideTimer.restart()
  }

  color: "transparent"
  WlrLayershell.namespace: "omarchy-dock"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // Kept clear of the bar's reserved edge, without reserving one of its own:
  // floating windows go where they are put.
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0

  // Single-edge anchoring lets Hyprland center the tight layer surface within
  // the monitor's non-exclusive span instead of allocating a full-edge buffer.
  anchors {
    top: window.position === "top"
    bottom: window.position === "bottom"
    left: window.position === "left"
    right: window.position === "right"
  }

  implicitWidth: Math.max(1, window.vertical ? window.surfaceDepth : Math.ceil(body.width + window.surfaceSidePad * 2))
  implicitHeight: Math.max(1, window.vertical ? Math.ceil(body.height + window.surfaceSidePad * 2) : window.surfaceDepth)

  mask: Region {
    item: window.contentShown ? hitBounds : null

    Region { item: window.shown && window.autohide ? edgeTrigger : null }
  }

  onAutohideChanged: window.revealed = false

  Timer {
    id: hideTimer
    // Long enough to cross a gap between the edge and the icons, no longer.
    interval: 150
    onTriggered: {
      if (!bodyHover.hovered && !magHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.dragging && !window.movingDock && !window.holdOpen) window.revealed = false
    }
  }

  // The zone that brings an auto-hidden dock back and keeps it out. Tucked, it
  // is a strip along the screen edge, running past both ends of the dock so a
  // pointer aimed at the last icon still lands in it. Out, it reaches around
  // the dock by half its depth, so a pointer straying just off the icons does
  // not send the dock away.
  Item {
    id: edgeTrigger

    readonly property int margin: window.edgeTriggerMargin
    readonly property int depth: window.tucked ? (window.edgeGap + Style.spacing.xxs) * 2 : window.edgeGap + window.slotSize + margin
    readonly property int length: (window.vertical ? body.height : body.width) + margin * 2

    x: window.position === "left" ? 0 : window.position === "right" ? window.width - depth : window.bodyX - margin
    y: window.position === "top" ? 0 : window.position === "bottom" ? window.height - depth : window.bodyY - margin
    width: window.vertical ? depth : length
    height: window.vertical ? length : depth

    HoverHandler {
      id: edgeHover
      onHoveredChanged: {
        if (hovered) window.revealed = true
        else hideTimer.restart()
      }
    }
  }

  // The dock slides out over windows, where bare icons land on their content
  // and borders. A mist of the theme's background stands behind them, easing
  // out to nothing just past the icons and toward both ends, with no outline.
  // It does only what is needed: over windows it is close to solid through
  // the icons, so nothing beneath tangles with them; over the wallpaper, where
  // that would be a slab, it is a shade at half strength. Which one comes from
  // what the dock already knows, so it costs nothing to decide. It stays put
  // and clears as the dock tucks away.
  Canvas {
    id: mist

    // How far past the dock's ends it runs and how far inward. It dissolves
    // toward each end over a longer stretch than it overruns, starting under
    // the last icons, so it ends softly without standing clear of the stack.
    readonly property real reach: window.mistReach
    readonly property real dissolve: window.slotSize * 1.75
    readonly property real depth: window.mistDepth
    // The share of the depth, from the screen edge, the icons stand in.
    readonly property real ground: (window.gap + window.slotSize * 0.8) / depth
    // Held as it was under a fullscreen window, like the dock's place.
    property bool dense: false
    function placeDense() {
      if (!window.covered()) dense = window.overWindows
    }
    Component.onCompleted: placeDense()
    property color tint: Commons.Color.background

    visible: !window.hasBackground && window.present && opacity > 0
    opacity: 1 - body.tuck / (window.slotSize + window.edgeGap)
    x: window.vertical ? (window.position === "left" ? 0 : window.width - width) : window.bodyX - reach
    y: window.vertical ? window.bodyY - reach : (window.position === "top" ? 0 : window.height - height)
    width: window.vertical ? depth : body.width + reach * 2
    height: window.vertical ? body.height + reach * 2 : depth

    // Painted before the frame that shows it: a dock arriving with a switch
    // of workspace is out at once, and a mist painted a frame behind would
    // flash the one for the workspace just left.
    renderStrategy: Canvas.Immediate
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onTintChanged: requestPaint()
    onDenseChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    Connections {
      target: window
      function onPositionChanged() { mist.requestPaint() }
      function onOverWindowsChanged() { mist.placeDense() }
      function onShownChanged() { mist.placeDense() }
    }

    // One gradient across the depth, then both ends dissolved out of it, each
    // along an eased curve in many stops: a few straight segments would show
    // as bands, and strips painted side by side as stripes.
    onPaint: {
      var ctx = getContext("2d")
      if (!ctx || width <= 0 || height <= 0) return
      ctx.reset()
      var rgb = "rgba(" + Math.round(mist.tint.r * 255) + "," + Math.round(mist.tint.g * 255) + "," + Math.round(mist.tint.b * 255) + ","
      function ease(t) {
        t = Math.max(0, Math.min(1, t))
        return t * t * t * (t * (t * 6 - 15) + 10)
      }
      var stops = 24
      var near = window.position === "left" || window.position === "top"

      var across = window.vertical
        ? ctx.createLinearGradient(near ? 0 : width, 0, near ? width : 0, 0)
        : ctx.createLinearGradient(0, near ? 0 : height, 0, near ? height : 0)
      for (var i = 0; i <= stops; i++) {
        var t = i / stops
        var cover = mist.dense ? 0.9 * (1 - ease((t - mist.ground) / (1 - mist.ground))) : 0.5 * (1 - ease(t))
        across.addColorStop(t, rgb + cover.toFixed(4) + ")")
      }
      ctx.fillStyle = across
      ctx.fillRect(0, 0, width, height)

      ctx.globalCompositeOperation = "destination-out"
      var length = window.vertical ? height : width
      for (var side = 0; side < 2; side++) {
        var from = side === 0 ? 0 : length
        var to = side === 0 ? mist.dissolve : length - mist.dissolve
        var fade = window.vertical ? ctx.createLinearGradient(0, from, 0, to) : ctx.createLinearGradient(from, 0, to, 0)
        for (var j = 0; j <= stops; j++) {
          var u = j / stops
          fade.addColorStop(u, "rgba(0,0,0," + (1 - ease(u)).toFixed(4) + ")")
        }
        ctx.fillStyle = fade
        var low = Math.min(from, to)
        if (window.vertical) ctx.fillRect(0, low, width, mist.dissolve)
        else ctx.fillRect(low, 0, mist.dissolve, height)
      }
    }
  }

  // Top-level hit-region container wrapping body so its HoverHandler receives
  // every pointer event across both body and the expanded upper band of
  // magnified icons without shadowing child MouseArea clicks. Geometry uses
  // two integer states (rest vs. worst-case magnification bounds) so
  // Quickshell's mask only updates wl_surface.set_input_region on hover
  // enter/leave rather than every animation frame.
  Item {
    id: hitBounds
    readonly property int padAlong: window.hasBackground ? window.pillPadAlong : 0
    readonly property int extraHalf: window.magTracking ? Math.ceil(window.magExpansion.alongHalf) : 0
    readonly property int inwardExtra: window.magTracking ? Math.ceil(window.magExpansion.across) : 0
    x: window.vertical ? Math.round(window.bodyX) - (window.position === "right" ? inwardExtra : 0) : Math.round(window.bodyX) - padAlong - extraHalf
    y: window.vertical ? Math.round(window.bodyY) - padAlong - extraHalf : Math.round(window.bodyY) - (window.position === "bottom" ? inwardExtra : 0)
    width: window.vertical ? Math.ceil(body.width) + inwardExtra : Math.ceil(body.width) + (padAlong + extraHalf) * 2
    height: window.vertical ? Math.ceil(body.height) + (padAlong + extraHalf) * 2 : Math.ceil(body.height) + inwardExtra

    HoverHandler {
      id: magHover
      enabled: window.magnificationActive && window.contentShown
      onHoveredChanged: if (!hovered && window.autohide) hideTimer.restart()
      onPointChanged: window.updateMagPointer(Qt.point(point.position.x - body.x, point.position.y - body.y))
    }

    Item {
      id: body

      // The strip keeps its order in every language, like the bar: drags and
      // drops reckon slots along x from the first app. Only the menu mirrors.
      LayoutMirroring.enabled: false
      LayoutMirroring.childrenInherit: true

      width: slots.implicitWidth
      height: slots.implicitHeight
      // How far the dock is tucked past its edge. Auto-hide slides it, but only
      // on the workspace it was already out on: a dock that was not shown, or
      // one arriving with a switch of workspace, is where it belongs at once.
      // Switching happens all day, and a dock sliding off as the windows come
      // in says nothing about where either went.
      readonly property real tuckTarget: window.tucked ? window.slotSize + window.edgeGap : 0
      property real tuck: 0
      // The workspace the dock has been placed on. It follows a switch only
      // once everything the switch changes has settled, so whatever comes of
      // the switch finds the two apart, in whichever order the bindings update.
      property int tuckWorkspace: -1

      // Under a fullscreen window the dock is out of sight and stays where it
      // was on the workspace before. The compositor brings a layer it hid back
      // as last drawn, some frames before the shell can draw it again, and the
      // workspace gone back to is most often the one just left: tucked here, the
      // wallpaper would stand without its dock for those frames.
      function placeTuck() {
        if (window.covered()) return
        tuckMotion.stop()
        if (window.present && tuckWorkspace === window.workspaceId) {
          tuckMotion.to = tuckTarget
          tuckMotion.start()
        } else {
          tuck = tuckTarget
        }
      }

      function catchUpTuck() {
        if (window.covered()) return
        tuckMotion.stop()
        tuck = tuckTarget
      }

      function settleWorkspace() {
        tuckWorkspace = window.workspaceId
      }

      onTuckTargetChanged: placeTuck()
      Component.onCompleted: {
        settleWorkspace()
        tuck = tuckTarget
      }

      Connections {
        target: window
        function onWorkspaceIdChanged() { Qt.callLater(body.settleWorkspace) }
        function onShownChanged() { body.catchUpTuck() }
      }

      // Tucking away is quicker than coming back, though not so quick that the
      // dock seems to vanish rather than slide off. A gentler curve than
      // Style.easeOut, which crosses the short slide in a frame or two.
      NumberAnimation {
        id: tuckMotion
        target: body
        property: "tuck"
        duration: Style.duration(tuckMotion.to > 0 ? 156 : 180)
        easing.type: Easing.OutCubic
      }

      x: window.bodyX - hitBounds.x
      y: window.bodyY - hitBounds.y

      // GPU-rendered themed pill container for glassy and opaque modes. Lives
      // inside body so it slides with the icon strip, grows symmetrically with
      // magnification, and hides once fully tucked so Hyprland blurs nothing.
      Rectangle {
        id: pill
        z: -1
        readonly property real extraHalf: window.magLayout.totalExtra / 2
        visible: window.hasBackground && window.present && body.tuck < window.slotSize + window.edgeGap
        x: window.vertical ? 0 : -window.pillPadAlong - extraHalf
        y: window.vertical ? -window.pillPadAlong - extraHalf : 0
        width: window.vertical ? parent.width : parent.width + (window.pillPadAlong + extraHalf) * 2
        height: window.vertical ? parent.height + (window.pillPadAlong + extraHalf) * 2 : parent.height
        radius: Style.cornerRadius > 0
          ? Math.min(Math.round(Math.min(width, height) / 2), Math.max(Style.cornerRadius, Style.space(12)))
          : 0
        color: window.background === "glassy" ? window.glassBackground : window.barBackground
        border.width: Style.normalBorderWidth
        border.color: Util.alpha(window.barText, window.background === "glassy" ? 0.14 : 0.16)
      }

      // Subtle hairline separating pinned apps from unpinned running apps when
      // both sections exist and slots are not shifting during a drag.
      Rectangle {
        id: runningDivider
        readonly property int length: Math.round(window.iconSize * 0.6)
        visible: window.dividerIndex > 0 && !window.dragging && window.insertIndex < 0
        opacity: slots.opacity
        x: window.vertical ? Math.round((parent.width - length) / 2) : (1 + window.dividerIndex) * window.slotSize + window.magLayout.dividerShift
        y: window.vertical ? (1 + window.dividerIndex) * window.slotSize + window.magLayout.dividerShift : Math.round((parent.height - length) / 2)
        width: window.vertical ? length : 1
        height: window.vertical ? 1 : length
        radius: 0.5
        color: Util.alpha(window.barText, 0.22)
      }

      HoverHandler {
        id: bodyHover
        onHoveredChanged: if (!hovered && window.autohide) hideTimer.restart()
        // Only a real move clears it: the release itself reports the pointer too.
        onPointChanged: {
          if (!window.hoverStale || window.dragging) return
          var at = point.position
          if (Math.hypot(at.x - window.dropPoint.x, at.y - window.dropPoint.y) > Style.space(4)) window.hoverStale = false
        }
      }

      Grid {
        id: slots
        anchors.centerIn: parent
        columns: window.vertical ? 1 : appRepeater.count + 1
        // Dim icons while dragging the dock to another edge without dropping the
        // glassy pill's alpha below Hyprland's ignore_alpha blur cutoff.
        opacity: window.movingDock ? 0.45 : 1
        Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

        AppsSlot {}

        Repeater {
          id: appRepeater
          model: window.dock ? window.dock.itemModel : null

          delegate: AppSlot {}
        }
      }
    }
  }

  component Slot: Item {
    id: slot

    property int slotIndex: 0
    readonly property real magScale: window.magLayout.scales[slotIndex] !== undefined ? window.magLayout.scales[slotIndex] : 1
    readonly property real magExtra: window.magLayout.extras[slotIndex] !== undefined ? window.magLayout.extras[slotIndex] : 0
    readonly property real magShift: window.magLayout.shifts[slotIndex] !== undefined ? window.magLayout.shifts[slotIndex] : 0
    // Only the dragged icon is lifted while a drag is on; none of the others
    // pop as it passes over them.
    property bool hovered: mouse.containsMouse && !window.hoverStale && !window.dragging
    property bool pressed: mouse.pressed
    property real pressFactor: pressed && !window.dragging && !window.movingDock ? 0.82 : 1
    Behavior on pressFactor {
      NumberAnimation {
        duration: Style.duration(slot.pressed ? 70 : 160)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
      }
    }
    property alias mouse: mouse

    width: window.slotSize
    height: window.slotSize

    MouseArea {
      id: mouse
      readonly property real alongShift: window.magnificationActive && !window.dragging ? slot.magShift : 0
      readonly property real alongExtra: window.magnificationActive && !window.dragging ? slot.magExtra : 0
      readonly property real acrossExtra: window.magnificationActive && !window.dragging ? slot.magExtra : 0
      x: window.vertical ? (window.position === "right" ? -acrossExtra : 0) : alongShift - alongExtra / 2
      y: window.vertical ? alongShift - alongExtra / 2 : (window.position === "bottom" ? -acrossExtra : 0)
      width: window.vertical ? parent.width + acrossExtra : parent.width + alongExtra
      height: window.vertical ? parent.height + alongExtra : parent.height + acrossExtra
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    }
  }

  component AppsSlot: Slot {
    id: appsSlot

    slotIndex: 0
    property real displayedShift: window.insertIndex >= 0 ? -window.slotSize / 2 : 0
    property point pressPoint
    property bool dragged: false

    onHoveredChanged: {
      if (hovered) window.setHoverSlot(appsSlot, Commons.I18n.t("dock.apps"))
      else window.clearHoverSlot(appsSlot)
    }
    Component.onDestruction: window.clearHoverSlot(appsSlot)

    mouse.cursorShape: window.movingDock ? Qt.ClosedHandCursor : Qt.PointingHandCursor

    // Where the pointer is on the screen, which the dock's edge is chosen by.
    function screenPoint(event) {
      var at = window.origin()
      var point = appsSlot.mouse.mapToItem(window.contentItem, event.x, event.y)
      return Qt.point(at.x + point.x, at.y + point.y)
    }

    // Measure pointer travel in body coordinates rather than the moving
    // MouseArea, so magnification shifts never trip the dock-move threshold.
    function bodyPoint(event) {
      return appsSlot.mouse.mapToItem(body, event.x, event.y)
    }

    // Only the left button drags; another pressed meanwhile is no part of it.
    // A drag dropped away from the button is followed by no click to clear
    // its mark, so any press outside a drag starts clean.
    mouse.onPressed: function(event) {
      if (!window.movingDock) appsSlot.dragged = false
      if (event.button === Qt.LeftButton) appsSlot.pressPoint = appsSlot.bodyPoint(event)
    }

    // Past a short way from where it was pressed, the press is a move of the
    // whole dock rather than a click. From then on the dock dims and an
    // outline shows the edge it would land on.
    mouse.onPositionChanged: function(event) {
      if (!(appsSlot.mouse.pressedButtons & Qt.LeftButton)) return
      var point = appsSlot.bodyPoint(event)
      if (!window.movingDock) {
        if (Math.hypot(point.x - appsSlot.pressPoint.x, point.y - appsSlot.pressPoint.y) < Style.space(6)) return
        window.closeMenu()
        appsSlot.dragged = true
        window.movingDock = true
      }
      window.trackMove(appsSlot.screenPoint(event))
    }

    mouse.onReleased: function(event) {
      if (!window.movingDock || event.button !== Qt.LeftButton) return
      window.trackMove(appsSlot.screenPoint(event))
      var edge = window.dock ? window.dock.moveEdge : ""
      window.endMove()
      if (edge && edge !== window.position) window.moveTo(edge)
      else if (window.autohide) hideTimer.restart()
    }

    mouse.onCanceled: {
      window.endMove()
      if (window.autohide) hideTimer.restart()
    }

    Behavior on displayedShift {
      enabled: window.animateShifts
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }

    mouse.onClicked: function(event) {
      // A drag ends in a release over the button, which is not a click on it.
      if (appsSlot.dragged) {
        appsSlot.dragged = false
        return
      }
      if (event.button === Qt.RightButton) {
        window.openSettingsMenu(appsSlot)
        return
      }
      window.closeMenu()
      if (window.dock) window.dock.openApps()
    }

    // A grid of app squares reads as "all apps" in any icon theme. Drawn
    // rather than taken from a font, so its edges stay crisp on the
    // transparent dock and it fills its slot like the app icons beside it.
    Item {
      x: window.iconInset
      y: window.iconInset
      width: window.iconSize
      height: window.iconSize
      transform: [
        Scale {
          origin.x: window.pressOriginX
          origin.y: window.pressOriginY
          xScale: appsSlot.pressFactor
          yScale: appsSlot.pressFactor
        },
        Translate {
          x: window.vertical ? 0 : appsSlot.displayedShift + appsSlot.magShift
          y: window.vertical ? appsSlot.displayedShift + appsSlot.magShift : 0
        }
      ]
      scale: window.magnificationActive ? appsSlot.magScale : (appsSlot.hovered ? window.hoverScale : 1)
      transformOrigin: window.popOrigin

      Behavior on scale {
        enabled: !window.magnificationActive
        NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
      }

      Grid {
        // Snapped to device pixels, so a scaled display can use its half steps.
        readonly property real dpr: window.screen ? window.screen.devicePixelRatio : 1
        readonly property real square: Math.round(window.iconSize * 0.185 * dpr) / dpr
        // A theme change fades it with the bar's palette.
        property color tint: Commons.Color.bar.text

        Behavior on tint { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }

        anchors.centerIn: parent
        columns: 3
        spacing: Math.round(window.iconSize * 0.09)

        Repeater {
          model: 9

          delegate: Rectangle {
            width: parent.square
            height: parent.square
            radius: Math.max(1, Math.round(parent.square * 0.2))
            color: parent.tint
          }
        }
      }
    }
  }

  component AppSlot: Slot {
    id: appSlot

    required property int index
    required property string key
    slotIndex: index + 1
    readonly property var modelData: window.dock ? window.dock.itemFor(key) : null
    readonly property bool running: !!modelData && !!modelData.windows && modelData.windows.length > 0
    readonly property bool active: {
      if (!running) return false
      var wins = modelData.windows
      for (var i = 0; i < wins.length; i++) {
        if (wins[i] && wins[i].toplevel && wins[i].toplevel.activated) return true
      }
      return false
    }
    readonly property string displayName: window.dock && modelData ? window.dock.nameFor(modelData) : ""
    property real wheelAccum: 0
    property double lastWheelAt: 0
    onHoveredChanged: {
      if (hovered) {
        window.setHoverSlot(appSlot, appSlot.displayName)
      } else {
        appSlot.wheelAccum = 0
        window.clearHoverSlot(appSlot)
      }
    }
    onDisplayNameChanged: if (appSlot.hovered) window.setHoverSlot(appSlot, appSlot.displayName)
    Component.onDestruction: window.clearHoverSlot(appSlot)
    readonly property bool launching: !!window.dock && window.dock.isLaunching(key)
    readonly property bool lifted: window.dragIndex === index
    property real liftScale: appSlot.lifted ? window.hoverScale : 1
    Behavior on liftScale {
      NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
    }
    property point pressPoint
    property bool dragged: false
    property real pulse: 1

    // Slots between where the dragged app was and where it would land step
    // aside to make room; the dragged one follows the pointer.
    readonly property real shift: window.insertIndex >= 0 ? (index >= window.insertIndex ? 1 : -1) * window.slotSize / 2
      : !window.dragging ? 0
      : lifted ? window.dragOffset
      : (window.dragIndex < index && index <= window.dropIndex) ? -window.slotSize
      : (window.dropIndex <= index && index < window.dragIndex) ? window.slotSize
      : 0
    property real displayedShift: shift

    // Only while dragging: once the drop reorders the slots, they are already
    // where they were shown.
    Behavior on displayedShift {
      enabled: window.animateShifts && ((window.dragging && !appSlot.lifted) || window.insertIndex >= 0)
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }

    z: lifted ? 1 : 0

    // The slot, and the pointer handling in it, stays where it is; only the
    // icon moves. Reading the pointer through a slot that moves with it would
    // feed each move back into the next.
    function bodyPoint(event) {
      return appSlot.mouse.mapToItem(body, event.x, event.y)
    }

    mouse.onPressed: function(event) {
      appSlot.dragged = false
      if (event.button === Qt.LeftButton) appSlot.pressPoint = appSlot.bodyPoint(event)
    }

    mouse.onPositionChanged: function(event) {
      if (!(appSlot.mouse.pressedButtons & Qt.LeftButton)) return
      var point = appSlot.bodyPoint(event)
      var delta = window.vertical ? point.y - appSlot.pressPoint.y : point.x - appSlot.pressPoint.x
      // A press that wanders is a drag in the making, not a click.
      if (Math.hypot(point.x - appSlot.pressPoint.x, point.y - appSlot.pressPoint.y) > Style.space(4)) appSlot.dragged = true
      if (!window.dragging) {
        if (Math.abs(delta) < Style.space(6)) return
        window.closeMenu()
        // The landing slot first: with the dragged slot set and no landing
        // slot yet, every slot before it would count as in between and step
        // aside for a moment.
        window.dropIndex = appSlot.index
        window.dragIndex = appSlot.index
      }
      if (!appSlot.lifted) return
      // Keep the lifted icon inside the tight layer surface while allowing a
      // slight overshoot past the first and last app slots.
      var minOffset = -appSlot.index * window.slotSize - window.slotSize * 0.25
      var maxOffset = (appRepeater.count - 1 - appSlot.index) * window.slotSize + window.slotSize * 0.25
      window.dragOffset = Math.max(minOffset, Math.min(maxOffset, delta))
      window.dropIndex = DockModel.dropIndex(appSlot.index, delta, window.slotSize, appRepeater.count)
    }

    mouse.onReleased: function(event) {
      if (!appSlot.lifted) return
      window.dropPoint = appSlot.mouse.mapToItem(body, event.x, event.y)
      var from = window.dragIndex
      var to = window.dropIndex
      appSlot.dragged = true
      window.endDrag()
      window.dock.moveItem(from, to)
    }

    mouse.onCanceled: if (appSlot.lifted) window.endDrag()

    mouse.onClicked: function(event) {
      // A drag ends in a release over the app, which is not a click on it.
      if (appSlot.dragged) {
        appSlot.dragged = false
        return
      }
      if (event.button === Qt.RightButton) {
        window.openMenu(appSlot.modelData, appSlot)
        return
      }
      window.closeMenu()
      if (event.button === Qt.MiddleButton) window.dock.launch(appSlot.modelData)
      else window.dock.activate(appSlot.modelData)
    }

    mouse.onWheel: function(wheel) {
      if (!appSlot.running || window.dragging || window.menuOpen || !window.dock) return
      var delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
      if (delta === 0) return
      if ((delta > 0 && appSlot.wheelAccum < 0) || (delta < 0 && appSlot.wheelAccum > 0)) appSlot.wheelAccum = 0
      appSlot.wheelAccum += delta
      if (Math.abs(appSlot.wheelAccum) < 120) return
      var now = Date.now()
      var step = appSlot.wheelAccum < 0 ? 1 : -1
      appSlot.wheelAccum = 0
      if (now - appSlot.lastWheelAt < 200) return
      appSlot.lastWheelAt = now
      window.dock.cycleWindow(appSlot.modelData, step)
      wheel.accepted = true
    }

    // Apps are drawn in full, running or not, and one that is starting pulses.
    AppIcon {
      x: window.iconInset
      y: window.iconInset
      width: window.iconSize
      height: window.iconSize
      source: window.dock && appSlot.modelData ? window.dock.iconFor(appSlot.modelData) : ""
      opacity: appSlot.launching ? appSlot.pulse : 1
      transform: [
        Scale {
          origin.x: window.pressOriginX
          origin.y: window.pressOriginY
          xScale: appSlot.pressFactor
          yScale: appSlot.pressFactor
        },
        Translate {
          x: window.vertical ? 0 : appSlot.displayedShift + appSlot.magShift
          y: window.vertical ? appSlot.displayedShift + appSlot.magShift : 0
        }
      ]
      scale: window.magnificationActive ? Math.max(appSlot.magScale, appSlot.liftScale) : (appSlot.lifted || appSlot.hovered ? window.hoverScale : 1)
      transformOrigin: window.popOrigin

      Behavior on scale {
        enabled: !window.magnificationActive
        NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
      }
    }

    // Running indicator along the dock's outer edge: subtle dot for background
    // apps, widening into an accent pill when the app is focused.
    Rectangle {
      id: runningIndicator
      readonly property int thickness: 3
      readonly property int span: appSlot.active ? Style.space(12) : Style.space(4)
      visible: appSlot.running && !appSlot.lifted
      width: window.vertical ? thickness : span
      height: window.vertical ? span : thickness
      radius: thickness / 2
      color: appSlot.active ? window.indicatorAccent : Util.alpha(window.barText, 0.55)
      x: window.position === "left" ? 1
        : window.position === "right" ? appSlot.width - width - 1
        : Math.round((appSlot.width - width) / 2)
      y: window.position === "top" ? 1
        : window.position === "bottom" ? appSlot.height - height - 1
        : Math.round((appSlot.height - height) / 2)
      transform: Translate {
        x: window.vertical ? 0 : appSlot.displayedShift + appSlot.magShift
        y: window.vertical ? appSlot.displayedShift + appSlot.magShift : 0
      }

      Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      Behavior on height { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }

    // With animations off it holds still rather than spinning through
    // zero-length steps.
    SequentialAnimation {
      running: appSlot.launching && !Style.reduceMotion
      loops: Animation.Infinite
      onRunningChanged: if (!running) appSlot.pulse = 1

      NumberAnimation { target: appSlot; property: "pulse"; from: 1; to: window.pulseOpacity; duration: Style.duration(500); easing.type: Easing.InOutSine }
      NumberAnimation { target: appSlot; property: "pulse"; to: 1; duration: Style.duration(500); easing.type: Easing.InOutSine }
    }
  }

  // A theme switch redraws Omarchy's app icons. The icon on screen stays until
  // its successor has loaded, rather than blanking while it loads, and the new
  // one fades in over it like the bar's palette.
  component AppIcon: Item {
    id: appIcon

    property url source

    function reveal() {
      if (current.status !== Image.Loading && previous.source.toString() !== "") fadeIn.restart()
    }

    onSourceChanged: {
      fadeIn.stop()
      // Set while the current image still holds it, so it comes from the
      // cache. One still loading leaves the icon on screen where it is.
      if (current.status === Image.Ready) previous.source = current.source
      current.opacity = previous.source.toString() !== "" ? 0 : 1
      current.source = appIcon.source
      appIcon.reveal()
    }
    Component.onCompleted: current.source = appIcon.source

    Image {
      id: previous
      anchors.fill: parent
      sourceSize: current.sourceSize
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      smooth: true
      mipmap: true
    }

    Image {
      id: current
      anchors.fill: parent
      sourceSize: Qt.size(window.iconPixelSize, window.iconPixelSize)
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      smooth: true
      mipmap: true
      onStatusChanged: appIcon.reveal()
    }

    NumberAnimation {
      id: fadeIn
      target: current
      property: "opacity"
      to: 1
      duration: Style.duration(250)
      easing.type: Easing.OutCubic
      onFinished: previous.source = ""
    }
  }

  DockTooltip {
    id: dockTooltip
    dockWindow: window
  }

  DockMenu {
    id: dockMenu
    dockWindow: window
  }
}
