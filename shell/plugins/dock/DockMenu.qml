import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// On-demand context menu and cascading settings submenu for a dock window.
// Mapped only while a menu is open so an idle dock holds no swapchain room
// for menus.
PopupWindow {
  id: popup

  required property var dockWindow

  readonly property var dock: dockWindow ? dockWindow.dock : null
  readonly property string position: dockWindow ? dockWindow.position : "bottom"
  readonly property var menuItem: dockWindow ? dockWindow.menuItem : null
  readonly property Item menuSlot: dockWindow ? dockWindow.menuSlot : null
  readonly property bool settingsMenu: !!dockWindow && dockWindow.settingsMenu
  readonly property int gap: dockWindow ? dockWindow.gap : Style.spacing.xs
  readonly property string barEdge: dockWindow ? dockWindow.barEdge : ""
  readonly property int workspaceId: dockWindow ? dockWindow.workspaceId : -1

  // Each show maps a fresh surface at a whole-number scale before Qt receives
  // the output's fractional one. Keep the menu transparent until it matches
  // the dock window.
  readonly property bool scaleReady: visible && !!dockWindow
    && Math.round(devicePixelRatio * 120) === Math.round(dockWindow.devicePixelRatio * 120)
  property bool revealed: false

  property string openSubmenu: ""
  property string pendingSubmenu: ""

  readonly property real submenuMaxWidth: Math.max(Style.space(140), Math.ceil(submenu.widestOf(false))) + submenu.padding * 2
  readonly property int submenuMaxRows: barEdge === "" ? 4 : 3
  readonly property real submenuMaxHeight: Style.spacing.popupRowHeight * submenuMaxRows + submenu.padding * 2

  // Whether the submenu opens on the left side of the menu, decided upfront
  // so the popup keeps a steady size and row chevrons point the right way.
  readonly property bool submenuBefore: {
    if (!popup.settingsMenu) return false
    if (popup.position === "left") return false
    if (popup.position === "right") return true
    if (!popup.dockWindow || !popup.menuSlot || !popup.dockWindow.screen) return Commons.I18n.rightToLeft
    var at = popup.dockWindow.origin()
    var center = popup.dockWindow.contentItem.mapFromItem(popup.menuSlot, popup.menuSlot.width / 2, 0).x
    var menuScreenX = at.x + center - menu.width / 2
    var overlap = Style.normalBorderWidth
    var screenWidth = popup.dockWindow.screen.width
    if (Commons.I18n.rightToLeft)
      return menuScreenX - popup.submenuMaxWidth + overlap >= popup.gap
    return menuScreenX + menu.width - overlap + popup.submenuMaxWidth > screenWidth - popup.gap
  }

  // The first submenu opens as the pointer arrives. With one open, the way to
  // its choices can cross another row, so a row has to hold the pointer a
  // moment before it takes over; one only passed over changes nothing.
  function hoverSubmenu(name) {
    if (name === popup.openSubmenu) {
      submenuTimer.stop()
    } else if (popup.openSubmenu === "") {
      popup.openSubmenu = name
    } else {
      popup.pendingSubmenu = name
      submenuTimer.restart()
    }
  }

  function updateAnchorRect() {
    var win = popup.dockWindow
    var slot = popup.menuSlot
    if (!win || !slot) return

    var maxX = Math.max(0, win.width - 1)
    var maxY = Math.max(0, win.height - 1)
    var anchorX = 0
    var anchorY = 0

    // Keep anchor.rect strictly inside dockWindow (per xdg-shell) and use
    // edge-specific gravity so the popup opens inward from the dock body.
    if (popup.position === "left") {
      var centerYLeft = win.contentItem.mapFromItem(slot, 0, slot.height / 2).y
      anchorX = Math.min(maxX, win.bodyX + win.bodyWidth + popup.gap)
      anchorY = Math.max(0, Math.min(maxY, centerYLeft - menu.height / 2 - menu.y))
    } else if (popup.position === "right") {
      var centerYRight = win.contentItem.mapFromItem(slot, 0, slot.height / 2).y
      anchorX = Math.max(0, win.bodyX - popup.gap)
      anchorY = Math.max(0, Math.min(maxY, centerYRight - menu.height / 2 - menu.y))
    } else if (popup.position === "top") {
      var centerXTop = win.contentItem.mapFromItem(slot, slot.width / 2, 0).x
      anchorX = Math.max(0, Math.min(maxX, centerXTop - menu.width / 2 - menu.x))
      anchorY = Math.min(maxY, win.bodyY + win.bodyHeight + popup.gap)
    } else {
      var centerXBottom = win.contentItem.mapFromItem(slot, slot.width / 2, 0).x
      anchorX = Math.max(0, Math.min(maxX, centerXBottom - menu.width / 2 - menu.x))
      anchorY = Math.max(0, win.bodyY - popup.gap)
    }

    // qmllint disable unresolved-type
    popup.anchor.rect.x = Math.round(anchorX)
    popup.anchor.rect.y = Math.round(anchorY)
    // qmllint enable unresolved-type
  }

  function reposition() {
    if (!popup.visible) return
    popup.updateAnchorRect()
    // qmllint disable unresolved-type
    if (typeof popup.anchor.updateAnchor === "function") popup.anchor.updateAnchor()
    // qmllint enable unresolved-type
  }

  visible: !!dockWindow && dockWindow.contentShown && dockWindow.menuOpen && !!menuSlot
  color: "transparent"
  implicitWidth: Math.max(1, Math.ceil(popup.settingsMenu ? menu.width + popup.submenuMaxWidth - Style.normalBorderWidth : menu.width))
  implicitHeight: Math.max(1, Math.ceil(!popup.settingsMenu ? menu.height
    : popup.position === "bottom" ? Math.max(menu.height, popup.submenuMaxHeight)
    : Math.max(menu.height, Style.spacing.popupRowHeight * 3 + popup.submenuMaxHeight)))

  mask: Region {
    item: popup.visible ? menu : null

    Region { item: popup.visible && submenu.visible ? submenu : null }
  }

  onVisibleChanged: {
    if (!visible) {
      revealed = false
      submenuTimer.stop()
      openSubmenu = ""
      pendingSubmenu = ""
    }
  }
  onScaleReadyChanged: if (scaleReady) Qt.callLater(function() {
    if (popup.scaleReady) popup.revealed = true
  })
  onMenuSlotChanged: {
    submenuTimer.stop()
    openSubmenu = ""
    pendingSubmenu = ""
    Qt.callLater(popup.reposition)
  }
  onSettingsMenuChanged: {
    submenuTimer.stop()
    openSubmenu = ""
    pendingSubmenu = ""
    Qt.callLater(popup.reposition)
  }
  onMenuItemChanged: Qt.callLater(popup.reposition)

  // Activate the focus grab only once the popup has mapped (revealed flips on
  // Qt.callLater after scaleReady), otherwise HyprlandFocusGrab registers
  // before PopupWindow has a Wayland surface and blocks pointer input to it.
  HyprlandFocusGrab {
    active: popup.revealed
    windows: popup.dockWindow ? [popup, popup.dockWindow] : [popup]
    onCleared: if (popup.dockWindow) popup.dockWindow.closeMenu()
  }

  anchor {
    window: popup.dockWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: popup.position === "bottom" ? (Edges.Top | Edges.Right)
      : popup.position === "right" ? (Edges.Bottom | Edges.Left)
      : (Edges.Bottom | Edges.Right)
    rect.width: 1
    rect.height: 1

    onAnchoring: popup.updateAnchorRect()
  }

  Timer {
    id: submenuTimer
    interval: 200
    onTriggered: {
      if (popup.pendingSubmenu === "") {
        if (magnificationRow.hovered || labelsRow.hovered) popup.openSubmenu = ""
        return
      }
      var row = popup.pendingSubmenu === "position" ? positionRow
        : popup.pendingSubmenu === "background" ? backgroundRow
        : popup.pendingSubmenu === "layout" ? layoutRow
        : visibilityRow
      if (row.hovered) popup.openSubmenu = popup.pendingSubmenu
    }
  }

  BorderSurface {
    id: menu

    readonly property var item: popup.menuItem
    readonly property bool hasEntry: !!item && !!popup.dock && !!popup.dock.entryFor(item)
    readonly property bool running: !!item && item.windows.length > 0

    opacity: popup.revealed ? 1 : 0
    width: Math.max(Style.space(140), menuColumn.implicitWidth) + padding * 2
    height: menuColumn.implicitHeight + padding * 2
    x: popup.settingsMenu && popup.submenuBefore ? popup.submenuMaxWidth - Style.normalBorderWidth : 0
    y: popup.settingsMenu && popup.position === "bottom" ? popup.implicitHeight - height : 0
    radius: Style.cornerRadius
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
    padding: Style.spacing.sm

    Column {
      id: menuColumn
      LayoutMirroring.enabled: Commons.I18n.rightToLeft
      LayoutMirroring.childrenInherit: true
      x: menu.contentLeftInset
      y: menu.contentTopInset
      width: menu.width - menu.contentLeftInset - menu.contentRightInset

      PopupMenuRow {
        id: positionRow
        visible: popup.settingsMenu
        text: Commons.I18n.t("dock.position")
        submenu: true
        submenuBefore: popup.submenuBefore
        highlighted: popup.openSubmenu === "position"
        onHoveredChanged: if (hovered) popup.hoverSubmenu("position")
        onTriggered: popup.openSubmenu = "position"
      }

      PopupMenuRow {
        id: backgroundRow
        visible: popup.settingsMenu
        text: Commons.I18n.t("dock.background")
        submenu: true
        submenuBefore: popup.submenuBefore
        highlighted: popup.openSubmenu === "background"
        onHoveredChanged: if (hovered) popup.hoverSubmenu("background")
        onTriggered: popup.openSubmenu = "background"
      }

      PopupMenuRow {
        id: layoutRow
        visible: popup.settingsMenu
        text: Commons.I18n.t("dock.layout")
        submenu: true
        submenuBefore: popup.submenuBefore
        highlighted: popup.openSubmenu === "layout"
        onHoveredChanged: if (hovered) popup.hoverSubmenu("layout")
        onTriggered: popup.openSubmenu = "layout"
      }

      PopupMenuRow {
        id: visibilityRow
        visible: popup.settingsMenu
        text: Commons.I18n.t("dock.visibility")
        submenu: true
        submenuBefore: popup.submenuBefore
        highlighted: popup.openSubmenu === "visibility"
        onHoveredChanged: if (hovered) popup.hoverSubmenu("visibility")
        onTriggered: popup.openSubmenu = "visibility"
      }

      PopupMenuRow {
        id: magnificationRow
        visible: popup.settingsMenu
        text: Commons.I18n.t("dock.magnification")
        checked: !!popup.dock && popup.dock.magnification
        onHoveredChanged: if (hovered) popup.hoverSubmenu("")
        onTriggered: {
          Util.execDetached("omarchy-dock magnification toggle")
          popup.dockWindow.closeMenu()
        }
      }

      PopupMenuRow {
        id: labelsRow
        visible: popup.settingsMenu
        text: Commons.I18n.t("dock.labels")
        checked: !!popup.dock && popup.dock.labels
        onHoveredChanged: if (hovered) popup.hoverSubmenu("")
        onTriggered: {
          Util.execDetached("omarchy-dock labels toggle")
          popup.dockWindow.closeMenu()
        }
      }

      PopupMenuRow {
        visible: menu.hasEntry && menu.running
        text: Commons.I18n.t("dock.newWindow")
        onTriggered: {
          popup.dock.launch(menu.item)
          popup.dockWindow.closeMenu()
        }
      }

      PopupMenuRow {
        visible: menu.hasEntry
        text: menu.item && menu.item.pinned ? Commons.I18n.t("dock.removeFromDock") : Commons.I18n.t("dock.keepInDock")
        onTriggered: {
          popup.dock.setPinned(menu.item.key, !menu.item.pinned)
          popup.dockWindow.closeMenu()
        }
      }

      PopupMenuRow {
        visible: menu.running
        text: Commons.I18n.t("dock.quit")
        onTriggered: {
          popup.dock.quit(menu.item)
          popup.dockWindow.closeMenu()
        }
      }
    }
  }

  BorderSurface {
    id: submenu

    // Wide enough for its longest choice with its tick, which a translation
    // can make longer than any in English: of the choices showing, or of every
    // submenu's.
    function widestOf(showing) {
      var width = 0
      for (var i = 0; i < submenuColumn.children.length; i++) {
        var choice = submenuColumn.children[i]
        if ((choice.visible || !showing) && choice.contentWidth > width) width = choice.contentWidth
      }
      return width
    }
    readonly property Item row: popup.openSubmenu === "position" ? positionRow
      : popup.openSubmenu === "background" ? backgroundRow
      : popup.openSubmenu === "layout" ? layoutRow
      : popup.openSubmenu === "visibility" ? visibilityRow
      : null

    visible: popup.visible && popup.settingsMenu && !!row
    opacity: popup.revealed ? 1 : 0
    width: Math.max(Style.space(140), Math.ceil(widestOf(true))) + padding * 2
    height: submenuColumn.implicitHeight + padding * 2
    // Overlaps the menu by a border, as macOS's do, so the two share one edge
    // rather than standing a sliver apart.
    x: popup.submenuBefore ? menu.x - width + Style.normalBorderWidth : menu.x + menu.width - Style.normalBorderWidth
    y: {
      if (!row) return 0
      var top = menu.y + menuColumn.y + row.y - submenu.contentTopInset
      return Math.max(0, Math.min(popup.implicitHeight - height, top))
    }
    radius: Style.cornerRadius
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
    padding: Style.spacing.sm

    Column {
      id: submenuColumn
      LayoutMirroring.enabled: Commons.I18n.rightToLeft
      LayoutMirroring.childrenInherit: true
      x: submenu.contentLeftInset
      y: submenu.contentTopInset
      width: submenu.width - submenu.contentLeftInset - submenu.contentRightInset

      Repeater {
        model: [["top", Commons.I18n.t("dock.positionTop")], ["bottom", Commons.I18n.t("dock.positionBottom")], ["left", Commons.I18n.t("dock.positionLeft")], ["right", Commons.I18n.t("dock.positionRight")]]

        // Each row acts, then closes the menu: the actions read its item.
        delegate: PopupMenuRow {
          required property var modelData

          // The bar's edge is no place for the dock, so it isn't offered.
          visible: popup.openSubmenu === "position" && modelData[0] !== popup.barEdge
          text: modelData[1]
          checked: popup.position === modelData[0]
          onTriggered: {
            if (modelData[0] !== popup.position) popup.dockWindow.moveTo(modelData[0])
            popup.dockWindow.closeMenu()
          }
        }
      }

      Repeater {
        model: [["opaque", Commons.I18n.t("dock.backgroundOpaque")], ["glassy", Commons.I18n.t("dock.backgroundGlassy")], ["none", Commons.I18n.t("dock.backgroundClear")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: popup.openSubmenu === "background"
          text: modelData[1]
          checked: !!popup.dock && popup.dock.background === modelData[0]
          onTriggered: {
            Util.execDetached("omarchy-dock background " + modelData[0])
            popup.dockWindow.closeMenu()
          }
        }
      }

      Repeater {
        model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: popup.openSubmenu === "layout"
          text: modelData[1]
          // The layout of the workspace being looked at, which picking one
          // switches along with the default.
          checked: !!popup.dock && (popup.dock.modes[popup.workspaceId] || "dwindle") === modelData[0]
          onTriggered: {
            popup.dockWindow.setLayout(modelData[0])
            popup.dockWindow.closeMenu()
          }
        }
      }

      Repeater {
        model: [["always", Commons.I18n.t("dock.visibilityAlways")], ["first-app", Commons.I18n.t("dock.visibilityFirstApp")], ["hidden", Commons.I18n.t("dock.visibilityHidden")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: popup.openSubmenu === "visibility"
          text: modelData[1]
          checked: !!popup.dock && popup.dock.visibility === modelData[0]
          onTriggered: {
            Util.execDetached("omarchy-dock visibility " + modelData[0])
            popup.dockWindow.closeMenu()
          }
        }
      }
    }
  }
}
