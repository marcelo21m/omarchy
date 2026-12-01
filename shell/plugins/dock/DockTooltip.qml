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
  readonly property bool wantShown: !!dockWindow && !!dock && dock.labels
    && !!hoveredSlot && label.length > 0
    && dockWindow.contentShown && dockWindow.settled
    && !dockWindow.menuOpen && !dockWindow.dragging
    && !dockWindow.movingDock && !dockWindow.hoverStale && dockWindow.insertIndex < 0

  readonly property int gap: Style.spacing.xs

  // Snapshot the target while the popup is mapped. Switching to another slot
  // unmaps and remaps cleanly on the next tick (matching Bar.qml) rather than
  // calling anchor.updateAnchor() mid-hover, which avoids Wayland/Hyprland
  // xdg_popup reposition races (origin flashes and clipped width resizes).
  property Item shownSlot: null
  property string shownLabel: ""
  property bool remapQueued: false

  // Each show maps a fresh surface at a whole-number scale before Qt receives
  // the output's fractional one. Keep the label transparent until it matches
  // the dock window (matching Bar.qml and DockMenu.qml).
  readonly property bool scaleReady: visible && !!dockWindow
    && Math.round(devicePixelRatio * 120) === Math.round(dockWindow.devicePixelRatio * 120)
  property bool revealed: false

  visible: !!shownSlot && shownLabel.length > 0
  color: "transparent"
  implicitWidth: Math.max(1, Math.ceil(card.width))
  implicitHeight: Math.max(1, Math.ceil(card.height))

  // Completely click-through and hover-transparent so the label never steals
  // pointer input from dock icons or windows beneath it.
  mask: Region {}

  function syncShown() {
    if (!wantShown) {
      shownSlot = null
      shownLabel = ""
      revealed = false
      remapQueued = false
      return
    }
    if (shownSlot === hoveredSlot && shownLabel === label) return
    if (!shownSlot) {
      shownSlot = hoveredSlot
      shownLabel = label
      return
    }
    // Unmap the previous slot's popup before mapping the new one so onAnchoring
    // runs once with the exact card dimensions and coordinates for the new slot.
    shownSlot = null
    shownLabel = ""
    revealed = false
    if (remapQueued) return
    remapQueued = true
    Qt.callLater(function() {
      tooltip.remapQueued = false
      if (!tooltip.wantShown) return
      tooltip.shownSlot = tooltip.hoveredSlot
      tooltip.shownLabel = tooltip.label
    })
  }

  function updateAnchorRect() {
    var win = tooltip.dockWindow
    var slot = tooltip.shownSlot
    if (!win || !slot) return

    var maxX = Math.max(0, win.width - 1)
    var maxY = Math.max(0, win.height - 1)
    var anchorX = 0
    var anchorY = 0
    var shift = Number(slot.magShift || 0)
    // Anchor at a steady clearance above the peak magnified icon edge so the
    // label never jitters or spams xdg_popup reposition requests while hovering.
    var extra = win.magExpansion ? Number(win.magExpansion.across || 0) : 0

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

    // qmllint disable unresolved-type
    tooltip.anchor.rect.x = anchorX
    tooltip.anchor.rect.y = anchorY
    // qmllint enable unresolved-type
  }

  onWantShownChanged: syncShown()
  onHoveredSlotChanged: syncShown()
  onLabelChanged: syncShown()
  onPositionChanged: {
    if (shownSlot) {
      shownSlot = null
      shownLabel = ""
      revealed = false
      syncShown()
    }
  }

  onScaleReadyChanged: {
    if (scaleReady) Qt.callLater(function() { if (tooltip.scaleReady) tooltip.revealed = true })
    else revealed = false
  }

  onVisibleChanged: {
    if (!visible) revealed = false
  }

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

    Text {
      id: labelText
      anchors.centerIn: parent
      width: Math.min(implicitWidth, card.width - card.padX * 2)
      text: tooltip.shownLabel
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
