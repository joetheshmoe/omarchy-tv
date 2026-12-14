import QtQuick
import qs.core
import "../core/Library.js" as Library
import "Nav.js" as Nav

// Every app in the launcher, as a grid. Each runs in its own scope like the
// TV apps, scaled up for the couch. Up from the top row (or just typing)
// searches.
FocusScope {
  id: all
  property string query: ""
  property bool searching: false

  readonly property var results: Library.search(Tv.apps.filter(function(a) {
    return a.screen !== "allapps"
  }), Tv.desktopApps, query)
  readonly property var selected: results[grid.currentIndex]
  function reset() {
    query = Tv.screenArgs.initial || ""
    searching = false
    grid.currentIndex = 0
    grid.forceActiveFocus()
    if (Tv.screenArgs.search && !query) startSearch()
  }
  function startSearch() { searching = true; keyboard.reset(query) }
  function options(a) {
    if (Tv.appIndex[a.id] || Tv.pinned(a.id)) Tv.pin(a)
    else Tv.show("addapp", { preset: a })
  }
  onQueryChanged: grid.currentIndex = 0

  ScreenHeader {
    id: header
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    title: all.query ? "“" + all.query + "”" : "All apps"
    glyph: "󰀻"
    hint: all.searching ? all.results.length + " matches" : "↑ Search   ·   Menu " +
          (all.selected && Tv.pinned(all.selected.id) ? "unpin" : all.selected && Tv.appIndex[all.selected.id] ? "pin" : "add") + "   ·   Back"
    MouseTarget { onPicked: all.startSearch() }
  }

  GridView {
    id: grid
    anchors.top: header.bottom
    anchors.topMargin: Theme.px(40)
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: all.searching ? sheet.top : parent.bottom
    anchors.leftMargin: Theme.px(12)
    cellWidth: Theme.px(220 + 42)
    cellHeight: Theme.px(140 + 46)
    focus: true
    clip: true
    topMargin: Theme.px(18)
    leftMargin: Theme.px(16)
    interactive: false
    keyNavigationEnabled: true
    model: all.results
    highlightMoveDuration: 150
    highlightRangeMode: Input.mouseDriving ? GridView.NoHighlightRange : GridView.ApplyRange
    preferredHighlightBegin: Theme.px(20)
    preferredHighlightEnd: Math.max(Theme.px(185), height - Theme.px(22))
    reuseItems: true
    cacheBuffer: Theme.px(400)

    delegate: Tile {
      required property var modelData
      required property int index
      compact: true
      app: modelData
      focused: GridView.isCurrentItem && grid.activeFocus
      onHovered: if (!all.searching) { grid.currentIndex = index; grid.forceActiveFocus() }
      onActivated: { grid.currentIndex = index; Tv.open(modelData) }
      onHeld: all.options(modelData)
    }

    onCurrentIndexChanged: if (activeFocus) Sfx.play("move")

    Keys.onPressed: function(e) {
      Input.mouseDriving = false
      if (e.key === Qt.Key_Up && grid.currentIndex < Math.floor(grid.width / grid.cellWidth)) { all.startSearch(); e.accepted = true }
      else if (Nav.isSelect(e) && all.results[grid.currentIndex]) { Tv.open(all.results[grid.currentIndex]); e.accepted = true }
      else if (Nav.isMenu(e) && all.results[grid.currentIndex]) {
        all.options(all.results[grid.currentIndex]); e.accepted = true
      }
      else if (e.key === Qt.Key_Backspace && all.query) { all.query = all.query.slice(0, -1); e.accepted = true }
      else if (e.key === Qt.Key_Slash || e.key === Qt.Key_Search) { all.startSearch(); e.accepted = true }
      else if (Nav.isBack(e)) {
        if (all.query) { all.query = ""; grid.currentIndex = 0 } else Tv.back()
        e.accepted = true
      }
      else if (e.text && /^[a-z0-9]$/i.test(e.text) && !(e.modifiers & Qt.ControlModifier)) {
        all.query += e.text; e.accepted = true
      }
    }
  }

  Label {
    anchors.centerIn: grid
    width: grid.width
    horizontalAlignment: Text.AlignHCenter
    visible: all.results.length === 0
    text: "Nothing matches “" + all.query + "”"
    size: 34
    color: Theme.dim
  }

  Rectangle {
    id: sheet
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: Math.min(keyboard.implicitHeight + Theme.px(40), all.height - Theme.px(345))
    visible: all.searching
    color: Theme.alpha(Theme.backgroundDark, 0.9)
    MouseTarget {}
    Keyboard {
      id: keyboard
      anchors.centerIn: parent
      width: Math.min(parent.width, Theme.px(1200))
      scale: Math.min(1, Math.max(1, sheet.height - Theme.px(20)) / implicitHeight)
      doneLabel: "Show"
      live: true
      placeholder: "Search apps"
      onEdited: function(text) { all.query = text; grid.currentIndex = 0 }
      onAccepted: function(text) { all.query = text; all.searching = false; grid.forceActiveFocus() }
      onCancelled: { all.searching = false; grid.forceActiveFocus() }
    }
  }
}
