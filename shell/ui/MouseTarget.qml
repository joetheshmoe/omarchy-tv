import QtQuick
import qs.core

// Makes what it fills answer the mouse. `hovered` only fires when the pointer
// itself moved: a list scrolling under a still pointer must not steal focus.
// Right click and the wheel are handled for every screen in hypr/mouse.lua.
MouseArea {
  signal hovered()
  signal picked(var mouse)

  anchors.fill: parent
  enabled: Input.mouseOn
  hoverEnabled: Input.mouseOn
  acceptedButtons: Qt.LeftButton
  // Delegates are recycled and scroll; never hand a press to a Flickable.
  preventStealing: true

  function look() {
    if (Input.pointerMoved(mapToItem(null, mouseX, mouseY)) && Input.mouseHover) hovered()
  }
  onEntered: look()
  onPositionChanged: look()
  onClicked: function(mouse) { Input.mouseDriving = true; picked(mouse) }
}
