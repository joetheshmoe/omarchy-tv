import QtQuick
import qs.core
import "Nav.js" as Nav

// Home: the hero for the focused app, then rows of tiles.
FocusScope {
  id: home

  property bool live: true
  property var menuApp: null
  readonly property var rowModel: Tv.rows
  readonly property var currentRow: rows.currentItem
  readonly property var focusedApp: currentRow ? currentRow.currentApp : null

  function resetTop() {
    if (menuApp) closeMenu()
    if (moving) endMove()
    rows.currentIndex = rowModel.length ? 0 : -1
    if (currentRow) currentRow.currentIndex = 0
    if (rowModel.length) rows.forceActiveFocus()
    else top.forceActiveFocus()
  }
  function openMenu(app) {
    if (!app) return
    menuRow = Tv.rows[rows.currentIndex] ? Tv.rows[rows.currentIndex].id : ""
    menuApp = app
    menu.currentIndex = 0
    menu.forceActiveFocus()
  }
  function closeMenu() { menuApp = null; rows.forceActiveFocus() }

  property string menuRow: ""
  function menuItems(app) {
    if (!app) return []
    var running = Tv.isRunning(app.id)
    var list = [{ key: "open", label: running ? "Resume" : "Open", glyph: "\udb81\udc0a" }]
    if (running) {
      list.push({ key: "close", label: "Close", glyph: "\udb80\udd56", detail: "Ask it to quit, then make sure it did" })
      list.push({ key: "kill", label: "Force quit", glyph: "\udb80\udd5c", danger: true, detail: "End it now, with everything it started" })
    }
    if (Tv.appIndex[app.id] || Tv.desktopIndex[app.id])
      list.push({ key: "pin", label: Tv.pinned(app.id) ? "Unpin from Favorites" : "Pin to Favorites", glyph: "󰓎" })
    if (running && app.type === "media") list.push({ key: "browse", label: "Choose another file", glyph: "󰉋" })
    if (menuRow !== "running" && menuRow !== "favorites") {
      list.push({ key: "move", label: "Move", glyph: "\udb80\uddbe", detail: "Arrows carry it, across rows too; OK drops it" })
      list.push({ key: "moverow", label: "Move this row", glyph: "\udb81\udce2", detail: "Up and Down move the whole row" })
      list.push({ key: "remove", label: Tv.isCustom(app.id) ? "Remove from Home" : "Hide from Home", glyph: "\udb80\uddb4", danger: Tv.isCustom(app.id),
                  detail: Tv.isCustom(app.id) ? "Deletes your entry; the app stays installed" : "Settings › Home brings it back" })
    }
    list.push({ key: "add", label: "Add to Home…", glyph: "\udb81\udc15" })
    return list
  }

  // ---------------------------------------------------------------- moving
  // "app": the tile under focus is lifted and follows the arrows.
  // "row": the whole row moves up and down.
  property string moving: ""
  property string movingId: ""
  property var follow: null // { row, app } to refocus after the model changes

  function startMove(kind, rowId, appId) {
    moving = kind
    movingId = kind === "row" ? rowId : appId
    mover.forceActiveFocus()
  }
  function endMove() {
    moving = ""
    movingId = ""
    rows.forceActiveFocus()
  }

  function refocus() {
    if (!follow) return
    var model = Tv.rows
    for (var r = 0; r < model.length; r++) {
      if (model[r].id !== follow.row) continue
      rows.currentIndex = r
      var a = follow.app ? model[r].apps.findIndex(function(x) { return x.id === follow.app }) : -1
      if (rows.currentItem && a >= 0) rows.currentItem.currentIndex = a
    }
    follow = null
  }
  Connections {
    target: Tv
    function onTopRequested() { home.resetTop() }
    function onRowsChanged() { Qt.callLater(home.refocus) }
  }

  FocusScope {
    id: mover
    Keys.onPressed: function(e) {
      var rowId = home.currentRow ? Tv.rows[rows.currentIndex].id : ""
      if (Nav.isSelect(e) || Nav.isBack(e) || Nav.isMenu(e)) { home.endMove(); e.accepted = true; return }
      var dx = e.key === Qt.Key_Left ? -1 : e.key === Qt.Key_Right ? 1 : 0
      var dy = e.key === Qt.Key_Up ? -1 : e.key === Qt.Key_Down ? 1 : 0
      if (!dx && !dy) return
      e.accepted = true
      if (home.moving === "app") {
        var to = Tv.moveApp(home.movingId, dx, dx ? 0 : dy)
        home.follow = { row: to, app: home.movingId }
      } else if (home.moving === "row" && dy) {
        Tv.moveRow(home.movingId, dy)
        home.follow = { row: home.movingId, app: home.focusedApp ? home.focusedApp.id : "" }
      }
    }
  }

  function search(initial) { Tv.show("allapps", { search: true, initial: initial || "" }) }
  function jump(index) {
    Input.mouseDriving = false
    if (index < 0 || index >= rowModel.length) return
    rows.currentIndex = index
    rows.forceActiveFocus()
  }
  Keys.onPressed: function(e) {
    if (menuApp || moving || (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) return
    if (e.key === Qt.Key_Home) resetTop()
    else if (e.key === Qt.Key_PageUp) jump(Math.max(0, rows.currentIndex - 1))
    else if (e.key === Qt.Key_PageDown) jump(Math.min(rowModel.length - 1, rows.currentIndex + 1))
    else if (e.key === Qt.Key_0) Tv.show("wallpaper")
    else if (e.key === Qt.Key_Search || e.key === Qt.Key_Slash) search("")
    else if (e.text && /^[a-z]$/i.test(e.text)) search(e.text)
    else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) jump(e.key - Qt.Key_1)
    else return
    e.accepted = true
  }

  TopBar {
    id: top
    live: home.live
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    onLeave: if (home.rowModel.length) rows.forceActiveFocus()
    onSearch: home.search("")
  }

  Item {
    id: hero
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: top.bottom
    height: Math.max(Theme.px(186), Math.min(Theme.px(310), home.height - top.height - Theme.px(546)))
    readonly property var app: home.focusedApp
    readonly property bool small: height < Theme.px(260)

    onAppChanged: if (home.live && app) settle.restart()
    NumberAnimation {
      id: settle
      target: titleShift; property: "x"
      from: Theme.px(15); to: 0; duration: 145; easing.type: Easing.OutCubic
    }
    Column {
      transform: Translate { id: titleShift }
      width: parent.width
      anchors.verticalCenter: parent.verticalCenter
      spacing: Theme.px(hero.small ? 4 : 9)
      Row {
        spacing: Theme.px(14)
        visible: !hero.small && !!hero.app
        Rectangle { width: Theme.px(34); height: Theme.px(4); color: Theme.highlight; anchors.verticalCenter: parent.verticalCenter }
        Label {
          text: {
            var a = hero.app
            if (!a) return ""
            if (Tv.isRunning(a.id)) return "OPEN NOW"
            if (a.input === "gamepad") return "GAMEPAD"
            if (a.input === "pointer") return "MOUSE MODE"
            if (a.type === "media") return "LOCAL MEDIA"
            if (a.type === "terminal") return "TERMINAL"
            if (a.type === "builtin") return "OMARCHY TV"
            return "REMOTE"
          }
          size: 20; strong: true; font.letterSpacing: Theme.px(3); color: Theme.highlight
        }
      }
      Label {
        width: parent.width * 0.82
        text: hero.app ? hero.app.name : Tv.probed ? "Find an app" : "Omarchy TV"
        size: hero.small ? 54 : 80
        strong: true
      }
      Label {
        width: parent.width * 0.76
        text: hero.app ? (hero.app.blurb || "") : "Go up to Search or Settings"
        size: 26
        color: Theme.secondary
      }
      Row {
        spacing: Theme.px(26)
        topPadding: Theme.px(hero.small ? 5 : 14)
        Repeater {
          model: {
            if (home.moving) return [["Arrows", "Move " + (home.moving === "row" ? "row" : "app")], ["OK", "Drop here"]]
            if (top.activeFocus) return [["OK", "Select"], ["↓", "Back to apps"]]
            if (!hero.app) return [["↑", "Quick controls"]]
            var hints = [["OK", Tv.isRunning(hero.app.id) ? "Resume" : "Open"], ["Menu", "Options"], ["/", "Search"]]
            if (Tv.lastApp && Tv.isRunning(Tv.lastApp)) hints.push(["Back", "Resume app"])
            return hints
          }
          delegate: Row {
            required property var modelData
            spacing: Theme.px(10)
            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: Math.max(Theme.px(36), keyLabel.implicitWidth + Theme.px(18))
              height: Theme.px(34)
              radius: Theme.r(7)
              color: Theme.alpha(Theme.foreground, 0.10)
              border.color: Theme.alpha(Theme.foreground, 0.32)
              Label { id: keyLabel; anchors.centerIn: parent; text: modelData[0]; size: 19; strong: true }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; size: 22; color: Theme.secondary }
          }
        }
      }
    }
  }

  ListView {
    id: rows
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: hero.bottom
    anchors.topMargin: 0
    anchors.bottom: parent.bottom
    // Room on the left for the focused tile's growth and ring, inside the clip.
    anchors.leftMargin: -Theme.px(40)
    anchors.rightMargin: -Theme.px(40)
    focus: true
    clip: true
    interactive: false
    keyNavigationEnabled: true
    model: home.rowModel
    spacing: Theme.px(6)
    highlightMoveDuration: 145
    highlightRangeMode: Input.mouseDriving ? ListView.NoHighlightRange : ListView.StrictlyEnforceRange
    preferredHighlightBegin: 0
    preferredHighlightEnd: Theme.px(254)
    cacheBuffer: Theme.px(270)

    delegate: TileRow {
      required property var modelData
      required property int index
      width: rows.width
      title: modelData.title
      model: modelData.apps
      number: index + 1
      current: ListView.isCurrentItem && !top.activeFocus
      focus: ListView.isCurrentItem
      liftedId: home.moving === "app" ? home.movingId : ""
      lifted: home.moving === "row" && modelData.id === home.movingId
      frozen: !!home.moving
      onPointed: { rows.currentIndex = index; if (!rows.activeFocus) rows.forceActiveFocus() }
      onActivated: function(app) { if (home.moving) home.endMove(); else Tv.open(app) }
      onMenuRequested: function(app) { home.openMenu(app) }
    }

    onCurrentIndexChanged: if (activeFocus) Sfx.play("move")

    Keys.onPressed: function(e) {
      Input.mouseDriving = false
      if (e.key === Qt.Key_Up && rows.currentIndex <= 0) { top.forceActiveFocus(); e.accepted = true }
      else if (Nav.isBack(e)) { Tv.back(); e.accepted = true }
    }
  }

  // Options for one app.
  Rectangle {
    anchors.fill: parent
    visible: !!home.menuApp
    color: Theme.alpha(Theme.backgroundDark, 0.7)
    MouseTarget { anchors.margins: -Theme.px(400); onPicked: home.closeMenu() } // to the screen's edges

    Rectangle {
      anchors.centerIn: parent
      width: Theme.px(720)
      height: menuTitle.height + menu.height + Theme.px(90)
      radius: Theme.r(24)
      color: Theme.background
      border.width: Theme.px(2)
      border.color: Theme.popupBorder
      MouseTarget {}

      Label {
        id: menuTitle
        anchors.top: parent.top
        anchors.topMargin: Theme.px(34)
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - Theme.px(64)
        horizontalAlignment: Text.AlignHCenter
        text: home.menuApp ? home.menuApp.name : ""
        size: 40
        strong: true
      }
      MenuList {
        id: menu
        anchors.top: menuTitle.bottom
        anchors.topMargin: Theme.px(24)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.px(28)
        height: Math.min(items.length * Theme.px(92), home.height - Theme.px(156))
        rowHeight: 84
        items: home.menuItems(home.menuApp)
        onActivated: function(item) {
          var app = home.menuApp
          home.closeMenu()
          if (item.key === "open") Tv.open(app)
          else if (item.key === "pin") {
            home.follow = { row: Tv.pinned(app.id) ? Tv.rowOf(app) : "favorites", app: app.id }
            Tv.pin(app)
          }
          else if (item.key === "browse") Tv.show("media", { app: app, folder: app.folder })
          else if (item.key === "close") Tv.closeApp(app.id, false)
          else if (item.key === "kill") Tv.closeApp(app.id, true)
          else if (item.key === "remove") Tv.removeApp(app)
          else if (item.key === "move") home.startMove("app", home.menuRow, app.id)
          else if (item.key === "moverow") home.startMove("row", home.menuRow, app.id)
          else if (item.key === "add") Tv.show("addapp", { targetRow: (home.menuRow === "running" || home.menuRow === "favorites") ? "" : home.menuRow })
        }
        Keys.onPressed: function(e) {
          if (Nav.isBack(e) || Nav.isMenu(e)) { home.closeMenu(); e.accepted = true }
        }
      }
    }
  }
}
