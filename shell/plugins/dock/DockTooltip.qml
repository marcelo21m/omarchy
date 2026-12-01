import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// On-demand hover label for dock slots. Hosted in its own click-through
// PopupWindow matching the bar's tooltip bubble and hover timing.
PopupWindow {
  id: tooltip

  required property var dockWindow
  readonly property string position: dockWindow ? dockWindow.position : "bottom"
  readonly property bool labelsEnabled: !!dockWindow && !!dockWindow.dock && dockWindow.dock.labels
  readonly property var hoverTarget: dockWindow ? dockWindow.hoverTarget : null
  readonly property bool wantShown: labelsEnabled && !!dockWindow && dockWindow.contentShown
    && !dockWindow.menuOpen && !dockWindow.dragging && !dockWindow.movingDock
    && !!hoverTarget && !!hoverTarget.slot && String(hoverTarget.label || "").length > 0
  readonly property var wantTarget: wantShown ? hoverTarget : null
  readonly property int gap: dockWindow ? dockWindow.gap : Style.spacing.xs

  // Each show maps a fresh surface at a whole-number scale before Qt receives
  // the output's fractional one. Keep the bubble hidden until it matches the
  // dock, and reset only on hide (matching Bar.qml).
  readonly property bool scaleReady: visible && !!dockWindow
    && Math.round(devicePixelRatio * 120) === Math.round(dockWindow.devicePixelRatio * 120)
  property bool revealed: false

  onVisibleChanged: if (!visible) revealed = false
  onScaleReadyChanged: if (scaleReady) Qt.callLater(function() {
    if (tooltip.scaleReady) tooltip.revealed = true
  })

  property var shownTarget: null
  readonly property Item shownSlot: shownTarget ? shownTarget.slot : null
  readonly property string shownLabel: shownTarget ? String(shownTarget.label || "") : ""
  property int requestId: 0
  // Track integer icon displacement while revealed so moving inside an enlarged
  // slot keeps the label centered over its icon without repositioning on close.
  readonly property int roundedShift: shownSlot ? Math.round(Number(shownSlot.magShift || 0)) : 0
  onRoundedShiftChanged: {
    if (!tooltip.visible || !tooltip.shownSlot || !tooltip.revealed) return
    // qmllint disable unresolved-type
    tooltip.anchor.updateAnchor()
    // qmllint enable unresolved-type
  }

  // Keep anchor.rect strictly inside dockWindow (per xdg-shell) and project
  // inward from the dock body (plus peak magnification headroom) using
  // cardinal edges and gravity. Computed only on anchoring so unmapping never
  // snaps a closing popup to (0, 0) during compositor fade-out.
  function updateAnchorRect() {
    var win = tooltip.dockWindow
    var slot = tooltip.shownSlot
    if (!win || !slot) return

    var center = slot.mapToItem(win.contentItem, slot.width / 2, slot.height / 2)
    var extra = win.magExpansion ? Number(win.magExpansion.across || 0) : 0
    var shift = Number(slot.magShift || 0)
    var maxX = Math.max(0, win.width - 1)
    var maxY = Math.max(0, win.height - 1)

    // qmllint disable unresolved-type
    tooltip.anchor.rect.x = tooltip.position === "left"
      ? Math.min(maxX, Math.round(win.bodyX + win.bodyWidth + extra + tooltip.gap))
      : tooltip.position === "right"
      ? Math.max(0, Math.round(win.bodyX - extra - tooltip.gap))
      : Math.max(0, Math.min(maxX, Math.round(center.x + shift)))
    tooltip.anchor.rect.y = tooltip.position === "top"
      ? Math.min(maxY, Math.round(win.bodyY + win.bodyHeight + extra + tooltip.gap))
      : tooltip.position === "bottom"
      ? Math.max(0, Math.round(win.bodyY - extra - tooltip.gap))
      : Math.max(0, Math.min(maxY, Math.round(center.y + shift)))
    // qmllint enable unresolved-type
  }

  visible: !!shownSlot && shownLabel.length > 0 && !!dockWindow && dockWindow.visible
  color: "transparent"
  implicitWidth: Math.max(1, Math.ceil(card.implicitWidth))
  implicitHeight: Math.max(1, Math.ceil(card.implicitHeight))

  // Display-only surface: never capture pointer input from windows behind it.
  mask: Region {}

  Timer {
    id: delayTimer
    interval: 400
    onTriggered: {
      if (tooltip.wantTarget) tooltip.shownTarget = tooltip.wantTarget
    }
  }

  // Matches Bar.qml: once a label is up or just closed, moving across adjacent
  // slots skips the initial hover delay.
  Timer {
    id: warmTimer
    interval: 400
  }

  function publishWarm() {
    var req = ++requestId
    delayTimer.stop()
    if (shownTarget) warmTimer.restart()
    shownTarget = null
    revealed = false
    Qt.callLater(function() {
      if (tooltip.requestId !== req || !tooltip.wantTarget) return
      tooltip.shownTarget = tooltip.wantTarget
    })
  }

  function syncShown() {
    var target = tooltip.wantTarget
    if (!target) {
      requestId++
      delayTimer.stop()
      if (shownTarget) warmTimer.restart()
      shownTarget = null
      revealed = false
      return
    }
    if (shownTarget && shownTarget.slot === target.slot && shownTarget.label === target.label) return
    if (!shownTarget && !warmTimer.running) {
      requestId++
      delayTimer.restart()
      return
    }
    // Every warm transition (direct A -> B or A exit then B enter within the
    // warm window) unmaps first and maps the latest target on the next tick.
    publishWarm()
  }

  onWantTargetChanged: syncShown()
  onPositionChanged: {
    if (!shownTarget) return
    shownTarget = null
    revealed = false
    syncShown()
  }

  anchor {
    window: tooltip.dockWindow
    rect.width: 1
    rect.height: 1
    edges: tooltip.position === "top" ? Edges.Bottom
      : tooltip.position === "left" ? Edges.Right
      : tooltip.position === "right" ? Edges.Left
      : Edges.Top
    gravity: tooltip.position === "top" ? Edges.Bottom
      : tooltip.position === "left" ? Edges.Right
      : tooltip.position === "right" ? Edges.Left
      : Edges.Top
    adjustment: PopupAdjustment.SlideX | PopupAdjustment.SlideY

    onAnchoring: tooltip.updateAnchorRect()
  }

  BorderSurface {
    id: card

    opacity: tooltip.revealed ? 1 : 0
    implicitWidth: Math.min(Style.space(220), Math.ceil(labelText.implicitWidth) + 20)
    implicitHeight: Math.ceil(labelText.implicitHeight) + 14
    color: Commons.Color.tooltip.background
    borderSpec: Border.surfaceSpec("tooltip", "border", Commons.Color.tooltip.border, 1)
    radius: Style.cornerRadius

    Text {
      id: labelText
      textFormat: Text.PlainText
      anchors.centerIn: parent
      width: Math.min(implicitWidth, card.width - 20)
      text: tooltip.shownLabel
      color: Commons.Color.tooltip.text
      font.family: Style.fontFamily
      font.pixelSize: Style.font.body
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      elide: Text.ElideRight
      maximumLineCount: 1
    }
  }
}
