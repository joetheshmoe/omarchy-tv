import QtQuick
import qs.core
import "Nav.js" as Nav

// One-button timing game. Only the hand moves, and only during a round.
FocusScope {
  id: game
  property string phase: "ready"
  property int score: 0
  property int target: 120
  readonly property int margin: Math.max(12, 30 - Math.floor(score / 3) * 6)
  readonly property bool blocked: Tv.guideShown || Tv.ambient || Tv.assistantShown || Input.keyboardShown || !Tv.homeShown
  readonly property real angle: hand.rotation % 360
  readonly property bool inZone: Math.abs((angle - target + 540) % 360 - 180) <= margin
  onBlockedChanged: if (blocked && phase === "playing") { spin.pause(); phase = "paused" }

  function reset() { phase = "ready"; forceActiveFocus() }
  function hit() {
    if (blocked) return
    if (phase === "paused") { phase = "playing"; spin.resume(); return }
    if (phase !== "playing") {
      score = 0
      target = 120
      phase = "playing"
      spin.restart()
      Sfx.play("toggle")
      return
    }
    if (!inZone) {
      spin.stop()
      phase = "miss"
      if (score > (Tv.settings.orbitBest || 0)) Tv.setSetting("orbitBest", score)
      Sfx.play("error")
      return
    }
    score++
    target = (target + (19 + Math.floor(Math.random() * 22)) * 6) % 360
    bump.restart()
    Sfx.play("select")
  }
  Keys.onPressed: function(e) {
    if (Nav.isBack(e)) Tv.back()
    else if (Nav.isSelect(e)) { if (!e.isAutoRepeat) hit() }
    else return
    e.accepted = true
  }
  ScreenHeader {
    id: header
    width: parent.width
    title: "Orbit"
    glyph: "󰓅"
    hint: "Best " + Math.max(game.score, Tv.settings.orbitBest || 0) + "    Back to leave"
  }
  Item {
    anchors.top: header.bottom
    anchors.bottom: parent.bottom
    width: parent.width
    Column {
      anchors.centerIn: parent
      spacing: Theme.px(24)
      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        size: 36; strong: true
        text: game.phase === "paused" ? "Paused" : game.phase === "miss" ? "Off target" : "Stop the dot inside the arc"
      }
      Item {
        id: dial
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(Theme.px(560), game.height - Theme.px(330))
        height: width
        Rectangle {
          anchors.fill: parent
          radius: width / 2
          color: Theme.alpha(Theme.surface, 0.84)
          border.color: Theme.alpha(Theme.foreground, 0.2)
          border.width: Theme.px(2)
        }
        Repeater {
          model: 60
          delegate: Item {
            required property int index
            readonly property bool lit: Math.abs((index * 6 - game.target + 540) % 360 - 180) <= game.margin
            anchors.fill: parent
            rotation: index * 6
            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              y: dial.height * 0.045
              width: dial.width * (parent.lit ? 0.033 : 0.006)
              height: dial.width * (parent.lit ? 0.104 : 0.052)
              radius: width / 2
              color: parent.lit ? Theme.highlight : Theme.alpha(Theme.foreground, 0.35)
            }
          }
        }
        Item {
          id: hand
          anchors.fill: parent
          NumberAnimation on rotation {
            id: spin
            running: false; loops: Animation.Infinite
            from: 0; to: 360; duration: 2150
          }
          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: dial.width * 0.09; height: width
            y: dial.height * 0.055
            radius: width / 2
            border.width: Math.max(2, Theme.px(4)); border.color: Theme.background
            color: game.phase === "miss" ? Theme.urgent : Theme.foreground
          }
        }
        Label {
          id: points
          anchors.centerIn: parent
          text: game.score
          strong: true
          font.pixelSize: dial.height * 0.29
          NumberAnimation { id: bump; target: points; property: "scale"; from: 1.28; to: 1; duration: 210; easing.type: Easing.OutCubic }
        }
        MouseTarget { onPicked: game.hit() }
      }
      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        size: 28; color: Theme.highlight; strong: true
        text: ({ready:"OK to start", playing:"OK to catch", paused:"OK to resume", miss:"OK to try again"})[game.phase]
      }
    }
  }
}
