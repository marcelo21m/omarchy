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
    && dockWindow.contentShown && !dockWindow.menuOpen && !dockWindow.dragging
    && !dockWindow.movingDock && !dockWindow.hoverStale && dockWindow.insertIndex < 0

  readonly property int gap: Style.spacing.xs
  readonly property real slotMagShift: hoveredSlot ? Number(hoveredSlot.magShift || 0) : 0
  readonly property real slotMagExtra: hoveredSlot ? Number(hoveredSlot.magExtra || 0) : 0

  // Fractional-scale guard (matching Bar.qml / DockMenu.qml) so a newly mapped
  // popup stays transparent until its Wayland surface receives the monitor scale.
  readonly property real targetScale: dockWindow && dockWindow.screen ? dockWindow.screen.devicePixelRatio : 1
  property bool scaleReady: false
  property bool revealed: false

  visible: active
  color: "transparent"
  implicitWidth: Math.max(1, Math.ceil(card.width))
  implicitHeight: Math.max(1, Math.ceil(card.height))

  // Completely click-through and hover-transparent so the label never steals
  // pointer input from dock icons or windows beneath it.
  mask: Region {}

  function updateAnchorRect() {
    var win = tooltip.dockWindow
    var slot = tooltip.hoveredSlot
    if (!win || !slot) return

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

    // qmllint disable unresolved-type
    tooltip.anchor.rect.x = anchorX
    tooltip.anchor.rect.y = anchorY
    // qmllint enable unresolved-type
  }

  function reposition() {
    if (!tooltip.visible || !tooltip.dockWindow || !tooltip.hoveredSlot) return
    tooltip.updateAnchorRect()
    // qmllint disable unresolved-type
    tooltip.anchor.updateAnchor()
    // qmllint enable unresolved-type
  }

  function revealIfReady() {
    if (!visible || !scaleReady) return
    Qt.callLater(function() { if (tooltip.visible && tooltip.scaleReady) tooltip.revealed = true })
  }

  Timer {
    id: scaleFallback
    interval: 34
    onTriggered: {
      tooltip.scaleReady = true
      tooltip.revealIfReady()
    }
  }

  onVisibleChanged: {
    if (visible) {
      revealed = false
      scaleReady = Math.abs(Screen.devicePixelRatio - targetScale) < 0.01
      if (scaleReady) revealIfReady()
      else scaleFallback.restart()
      Qt.callLater(tooltip.reposition)
    } else {
      scaleFallback.stop()
      scaleReady = false
      revealed = false
    }
  }

  Connections {
    target: tooltip.Screen
    function onDevicePixelRatioChanged() {
      if (tooltip.visible && !tooltip.scaleReady && Math.abs(tooltip.Screen.devicePixelRatio - tooltip.targetScale) < 0.01) {
        scaleFallback.stop()
        tooltip.scaleReady = true
        tooltip.revealIfReady()
      }
    }
  }

  onHoveredSlotChanged: Qt.callLater(tooltip.reposition)
  onLabelChanged: Qt.callLater(tooltip.reposition)
  onPositionChanged: Qt.callLater(tooltip.reposition)
  onSlotMagShiftChanged: if (tooltip.visible) tooltip.reposition()
  onSlotMagExtraChanged: if (tooltip.visible) tooltip.reposition()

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

    onWidthChanged: Qt.callLater(tooltip.reposition)
    onHeightChanged: Qt.callLater(tooltip.reposition)

    Text {
      id: labelText
      anchors.centerIn: parent
      width: Math.min(implicitWidth, card.width - card.padX * 2)
      text: tooltip.label
      textFormat: Text.PlainText
      color: Commons.Color.tooltip.text
      font.family: Style.fontFamily
      font.pixelSize: Style.font.sm
      font.weight: Font.Medium
      elide: Text.ElideRight
      maximumLineCount: 1
    }
  }
}
