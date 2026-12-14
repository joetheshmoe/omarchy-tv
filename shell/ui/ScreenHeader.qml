import QtQuick
import qs.core

// Title of a full screen, with the hint for getting back.
Item {
  property string title: ""
  property string glyph: ""
  property string hint: "Back to return"
  height: Theme.px(110)

  Row {
    id: heading
    width: Math.max(1, hintLabel.x - Theme.px(24))
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    spacing: Theme.px(22)
    Glyph { id: icon; visible: !!glyph; text: glyph; size: 52; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
    Label { width: Math.max(1, heading.width - (icon.visible ? icon.width + heading.spacing : 0)); text: title; size: 56; strong: true; anchors.verticalCenter: parent.verticalCenter }
  }
  Label {
    id: hintLabel
    width: Math.min(implicitWidth, parent.width * 0.56)
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    text: hint
    size: 22
    color: Theme.secondary
  }
}
