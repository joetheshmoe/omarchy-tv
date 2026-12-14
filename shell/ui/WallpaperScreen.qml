import QtQuick
import qs.core
import "Nav.js" as Nav

// Keep the backdrop's existing player and remove only the Home interface.
FocusScope {
  id: viewer
  property bool clock: false
  property date now: new Date()
  function reset() { clock = false; hint.restart(); forceActiveFocus() }
  function toggle() { clock = !clock; hint.stop(); Sfx.play("toggle") }
  Keys.onPressed: function(e) {
    if (Nav.isBack(e) || e.key === Qt.Key_0) Tv.back()
    else if (Nav.isSelect(e)) { if (!e.isAutoRepeat) toggle() }
    else return
    e.accepted = true
  }
  MouseTarget { onPicked: viewer.toggle() }
  Timer { id: hint; interval: 2800 }
  Timer {
    running: viewer.clock && !Tv.ambient && Tv.homeShown
    interval: 60000; triggeredOnStart: true; repeat: true
    onTriggered: { viewer.now = new Date(); interval = (60 - viewer.now.getSeconds()) * 1000 + 50 }
  }
  Rectangle {
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    width: line.implicitWidth + Theme.px(64)
    height: line.implicitHeight + Theme.px(28)
    radius: Theme.r(18)
    color: Theme.alpha(Theme.background, 0.85)
    opacity: viewer.clock || hint.running ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180 } }
    Label {
      id: line
      anchors.centerIn: parent
      size: viewer.clock ? 52 : 24
      text: viewer.clock ? Qt.formatTime(viewer.now, Qt.locale().timeFormat(Locale.ShortFormat)) :
            "OK  Toggle clock     Back  Home"
    }
  }
}
