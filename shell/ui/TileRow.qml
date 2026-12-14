import QtQuick
import qs.core
import "Nav.js" as Nav

// A titled, horizontally scrolling row of tiles. Left/Right move along it;
// Up/Down fall through to the list of rows.
FocusScope {
  id: row

  property int number: 0
  property var model: []
  property string title: ""
  property bool current: false
  property string liftedId: "" // the tile being moved
  property bool frozen: false  // something is being moved; pointing is off
  property bool lifted: false  // the whole row is being moved
  property alias currentIndex: list.currentIndex
  readonly property var currentApp: model[list.currentIndex] || null

  signal activated(var app)
  signal menuRequested(var app)
  signal pointed() // the mouse is on one of these tiles

  function point(i) { list.currentIndex = i; pointed() }

  height: Theme.px(254)

  Label {
    id: heading
    x: Theme.px(40)
    text: row.lifted ? "⇅  " + row.title : row.title
    size: 28
    strong: true
    color: row.lifted ? Theme.accent : row.current ? Theme.foreground : Theme.dim
    opacity: row.current ? 1 : 0.75
  }

  Label {
    anchors.left: heading.right
    anchors.leftMargin: Theme.px(16)
    anchors.verticalCenter: heading.verticalCenter
    text: (row.current ? (list.currentIndex + 1) + " / " : "") + row.model.length
    color: Theme.secondary
    opacity: 0.85
    size: 20
  }
  Label {
    anchors.right: parent.right
    anchors.rightMargin: Theme.px(40)
    anchors.verticalCenter: heading.verticalCenter
    text: "CH " + String(row.number).padStart(2, "0")
    size: 20
    font.letterSpacing: Theme.px(2)
    color: Theme.secondary
  }

  ListView {
    id: list
    anchors.top: heading.bottom
    anchors.topMargin: Theme.px(18)
    anchors.left: parent.left
    anchors.right: parent.right
    height: Theme.px(190)
    orientation: ListView.Horizontal
    spacing: Theme.px(28)
    focus: true
    clip: false
    model: row.model
    keyNavigationWraps: false
    boundsBehavior: Flickable.StopAtBounds
    interactive: false
    keyNavigationEnabled: true
    reuseItems: true
    cacheBuffer: Theme.px(400)
    highlightMoveDuration: 115
    highlightRangeMode: Input.mouseDriving ? ListView.NoHighlightRange : ListView.ApplyRange
    preferredHighlightBegin: Theme.px(40)
    preferredHighlightEnd: width - Theme.px(60)
    rightMargin: Theme.px(40)
    leftMargin: Theme.px(40)

    delegate: Tile {
      required property var modelData
      required property int index
      y: Theme.px(7)
      app: modelData
      focused: row.current && ListView.isCurrentItem
      lifted: row.liftedId === modelData.id
      onHovered: if (!row.frozen) row.point(index)
      onActivated: { if (!row.frozen) row.point(index); row.activated(modelData) }
      onHeld: if (!row.frozen) { row.point(index); row.menuRequested(modelData) }
    }

    onCurrentIndexChanged: if (activeFocus) Sfx.play("move")

    Keys.onPressed: function(e) {
      Input.mouseDriving = false
      if (Nav.isSelect(e)) { row.activated(row.currentApp); e.accepted = true }
      else if (Nav.isMenu(e)) { row.menuRequested(row.currentApp); e.accepted = true }
    }
  }
}
