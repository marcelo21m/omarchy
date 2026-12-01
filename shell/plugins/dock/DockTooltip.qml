import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// On-demand hover label for dock icons. Hosted in its own PopupWindow so
// DockWindow stays tight and allocates no extra swapchain memory when idle,
// while the label clears magnified icons cleanly on all four screen edges.
PopupWindow {
  id: tooltip

  property var dockWindow: null
  readonly property var dock: dockWindow ? dockWindow.dock : null
  readonly property string position: dockWindow ? dockWindow.position : "bottom"
  readonly property Item hoveredSlot: dockWindow ? dockWindow.hoveredSlot : null
  readonly property string label: dockWindow ? dockWindow.hoveredLabel : ""
  readonly property bool active: !!dockWindow && !!dock && dock.labels
    && !!hoveredSlot && label.length > 0
    && dockWindow.contentShown && dockWindow.settled
    && !dockWindow.menuOpen && !dockWindow.dragging
    && !dockWindow.movingDock && !dockWindow.hoverStale && dockWindow.insertIndex < 0

  readonly property int gap: Style.spacing.xs
  readonly property real slotMagShift: hoveredSlot ? Number(hoveredSlot.magShift || 0) : 0
  readonly property real slotMagExtra: hoveredSlot ? Number(hoveredSlot.magExtra || 0) : 0

  // Each show maps a fresh surface at a whole-number scale before Qt receives
  // the output's fractional one. Keep the label transparent until it matches
  // the dock window (matching Bar.qml and DockMenu.qml).
  readonly property bool scaleReady: visible && !!dockWindow
    && Math.round(devicePixelRatio * 120) === Math.round(dockWindow.devicePixelRatio * 120)
  property bool revealed: false
  property int lastAnchorX: -1
  property int lastAnchorY: -1
  property int lastAnchorWidth: -1
  property int lastAnchorHeight: -1
  property bool repositionQueued: false

  visible: active
  color: "transparent"
  implicitWidth: Math.max(1, Math.ceil(card.width))
  implicitHeight: Math.max(1, Math.ceil(card.height))

  // Completely click-through and hover-transparent so the label never steals
  // pointer input from dock icons or windows beneath it.
  mask: Region {}

  function computeAnchor() {
    var win = tooltip.dockWindow
    var slot = tooltip.hoveredSlot
    if (!win || !slot) return null

    var maxX = Math.max(0, win.width - 1)
    var maxY = Math.max(0, win.height - 1)
    var anchorX = 0
    var anchorY = 0
    var shift = tooltip.slotMagShift
    var extra = tooltip.slotMagExtra

    // Keep anchor.rect strictly inside dockWindow (per xdg-shell) and position
    // inward from the magnified icon edge using edge-specific gravity.
    if (tooltip.position === "left") {
      var centerYLeft = win.contentItem.mapFromItem(slot, 0, slot.height / 2).y + shift
      anchorX = Math.min(maxX, Math.round(win.bodyX + win.bodyWidth + extra + tooltip.gap))
      anchorY = Math.max(0, Math.min(maxY, Math.round(centerYLeft - card.height / 2)))
    } else if (tooltip.position === "right") {
      var centerYRight = win.contentItem.mapFromItem(slot, 0, slot.height / 2).y + shift
      anchorX = Math.max(0, Math.round(win.bodyX - extra - tooltip.gap))
      anchorY = Math.max(0, Math.min(maxY, Math.round(centerYRight - card.height / 2)))
    } else if (tooltip.position === "top") {
      var centerXTop = win.contentItem.mapFromItem(slot, slot.width / 2, 0).x + shift
      anchorX = Math.max(0, Math.min(maxX, Math.round(centerXTop - card.width / 2)))
      anchorY = Math.min(maxY, Math.round(win.bodyY + win.bodyHeight + extra + tooltip.gap))
    } else {
      var centerXBottom = win.contentItem.mapFromItem(slot, slot.width / 2, 0).x + shift
      anchorX = Math.max(0, Math.min(maxX, Math.round(centerXBottom - card.width / 2)))
      anchorY = Math.max(0, Math.round(win.bodyY - extra - tooltip.gap))
    }

    return { x: anchorX, y: anchorY }
  }

  function updateAnchorRect() {
    var pos = computeAnchor()
    if (!pos) return
    tooltip.lastAnchorX = pos.x
    tooltip.lastAnchorY = pos.y
    tooltip.lastAnchorWidth = tooltip.implicitWidth
    tooltip.lastAnchorHeight = tooltip.implicitHeight
    // qmllint disable unresolved-type
    tooltip.anchor.rect.x = pos.x
    tooltip.anchor.rect.y = pos.y
    // qmllint enable unresolved-type
  }

  function queueReposition() {
    if (!tooltip.visible || tooltip.repositionQueued) return
    tooltip.repositionQueued = true
    Qt.callLater(function() {
      tooltip.repositionQueued = false
      if (!tooltip.visible || !tooltip.dockWindow || !tooltip.hoveredSlot) return
      var pos = tooltip.computeAnchor()
      if (!pos) return
      var width = tooltip.implicitWidth
      var height = tooltip.implicitHeight
      if (pos.x === tooltip.lastAnchorX && pos.y === tooltip.lastAnchorY
          && width === tooltip.lastAnchorWidth && height === tooltip.lastAnchorHeight) return
      tooltip.lastAnchorX = pos.x
      tooltip.lastAnchorY = pos.y
      tooltip.lastAnchorWidth = width
      tooltip.lastAnchorHeight = height
      // qmllint disable unresolved-type
      tooltip.anchor.rect.x = pos.x
      tooltip.anchor.rect.y = pos.y
      tooltip.anchor.updateAnchor()
      // qmllint enable unresolved-type
    })
  }

  onScaleReadyChanged: {
    if (scaleReady) Qt.callLater(function() { if (tooltip.scaleReady) tooltip.revealed = true })
    else revealed = false
  }

  onVisibleChanged: {
    if (visible) {
      lastAnchorX = -1
      lastAnchorY = -1
      lastAnchorWidth = -1
      lastAnchorHeight = -1
      queueReposition()
    } else {
      revealed = false
      repositionQueued = false
    }
  }

  onHoveredSlotChanged: queueReposition()
  onLabelChanged: queueReposition()
  onPositionChanged: queueReposition()
  onSlotMagShiftChanged: queueReposition()
  onSlotMagExtraChanged: queueReposition()

  anchor {
    window: tooltip.dockWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: tooltip.position === "bottom" ? (Edges.Top | Edges.Right)
      : tooltip.position === "right" ? (Edges.Bottom | Edges.Left)
      : (Edges.Bottom | Edges.Right)
    rect.width: 1
    rect.height: 1

    onAnchoring: tooltip.updateAnchorRect()
  }

  BorderSurface {
    id: card

    readonly property var spec: Border.surfaceSpec("tooltip", "border", Commons.Color.tooltip.border, Math.max(1, Style.normalBorderWidth))
    readonly property int padX: Border.left(spec) + Style.spacing.sm
    readonly property int padY: Border.top(spec) + Style.spacing.xs

    width: Math.min(Style.space(220), Math.ceil(labelText.implicitWidth) + padX * 2)
    height: Math.ceil(labelText.implicitHeight) + padY * 2
    color: Commons.Color.tooltip.background
    borderSpec: spec
    radius: Style.cornerRadius > 0
      ? Math.min(Math.round(height / 2), Math.max(Style.cornerRadius, Style.space(8)))
      : 0

    opacity: tooltip.revealed ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic } }

    onWidthChanged: tooltip.queueReposition()
    onHeightChanged: tooltip.queueReposition()

    Text {
      id: labelText
      anchors.centerIn: parent
      width: Math.min(implicitWidth, card.width - card.padX * 2)
      text: tooltip.label
      textFormat: Text.PlainText
      color: Commons.Color.tooltip.text
      font.family: Style.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.weight: Font.Medium
      elide: Text.ElideRight
      maximumLineCount: 1
    }
  }
}
