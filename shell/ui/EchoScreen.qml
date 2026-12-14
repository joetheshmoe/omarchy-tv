import QtQuick
import qs.core
import "Nav.js" as Nav

// A pass-the-remote memory game. Only the demonstration and feedback pulses
// run timers. There is no reaction deadline and audio isn't required.
FocusScope {
  id: game
  property var sequence: []
  property string phase: "ready"
  property int position: 0
  property int pulse: -1
  property int score: 0
  readonly property var arrows: ["↑", "→", "↓", "←"]
  readonly property var keys: [Qt.Key_Up, Qt.Key_Right, Qt.Key_Down, Qt.Key_Left]
  readonly property bool ready: phase === "ready" || phase === "miss"
  readonly property bool blocked: Tv.guideShown || Tv.ambient || Tv.assistantShown || Input.keyboardShown || !Tv.homeShown
  onBlockedChanged: if (blocked && !ready) { beat.stop(); feedback.stop(); pulse = -1; phase = "paused" }

  function reset() { phase = "ready"; forceActiveFocus() }
  function start() {
    if (!ready && phase !== "paused") return
    if (ready) {
      sequence = []
      score = 0
      addStep()
    } else demonstrate()
  }
  function addStep() {
    sequence = sequence.concat([Math.floor(Math.random() * 4)])
    demonstrate()
  }
  function demonstrate() {
    phase = "watch"
    position = 0
    pulse = -1
    beat.interval = 450
    beat.restart()
  }
  Timer {
    id: beat
    onTriggered: {
      if (game.pulse !== -1) {
        game.pulse = -1
        interval = 170
      } else if (game.position < game.sequence.length) {
        game.pulse = game.sequence[game.position++]
        Sfx.play("move")
        interval = Math.max(290, 540 - game.score * 16)
      } else {
        game.position = 0
        game.phase = "repeat"
        return
      }
      restart()
    }
  }
  Timer {
    id: feedback
    onTriggered: {
      game.pulse = -1
      if (game.phase === "clear") game.addStep()
    }
  }
  function answer(i) {
    if (phase !== "repeat") return
    pulse = i
    if (i !== sequence[position]) {
      phase = "miss"
      Sfx.play("error")
    } else if (++position === sequence.length) {
      score++
      phase = "clear"
      Sfx.play("select")
      if (score > (Tv.settings.echoBest || 0)) Tv.setSetting("echoBest", score)
    } else Sfx.play("type")
    feedback.interval = phase === "clear" ? 600 : 150
    feedback.restart()
  }
  Keys.onPressed: function(e) {
    if (Nav.isBack(e)) Tv.back()
    else if (Nav.isSelect(e)) { if (!e.isAutoRepeat) start() }
    else if (keys.includes(e.key)) { if (!e.isAutoRepeat) answer(keys.indexOf(e.key)) }
    else return
    e.accepted = true
  }

  ScreenHeader {
    id: head
    width: parent.width
    title: "Echo"
    glyph: "󰊗"
    hint: "Score " + game.score + "    Best " + (Tv.settings.echoBest || 0) + "    Back to leave"
  }

  Item {
    anchors.top: head.bottom
    anchors.bottom: parent.bottom
    width: parent.width
    Column {
      anchors.centerIn: parent
      spacing: Theme.px(18)
      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: ({ ready: "Remember the arrows", watch: "Watch", repeat: "Your turn",
                 clear: "Got it!", miss: "Missed " + game.arrows[game.sequence[game.position]], paused: "Paused" })[game.phase]
        size: 48; strong: true
      }
      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: game.ready ? "Watch the pattern, then repeat it with the D-pad." :
              game.phase === "paused" ? "Replay the current round" : "Round " + game.sequence.length + "   ·   " + game.position + " / " + game.sequence.length
        size: 24; color: Theme.secondary
      }
      Item {
        id: board
        anchors.horizontalCenter: parent.horizontalCenter
        height: Math.min(Theme.px(502), game.height - Theme.px(362))
        width: height
        Repeater {
          model: 4
          delegate: Rectangle {
            required property int index
            readonly property bool lit: game.pulse === index
            width: board.width * 0.31; height: width
            x: [0.345, 0.69, 0.345, 0][index] * board.width
            y: [0, 0.345, 0.69, 0.345][index] * board.height
            radius: Theme.r(22)
            color: lit ? Theme.highlight : Theme.surface
            scale: lit ? 1.08 : 1
            Behavior on scale { NumberAnimation { duration: 75 } }
            Label {
              anchors.centerIn: parent
              text: game.arrows[index]; strong: true
              font.pixelSize: parent.height * 0.62
              color: lit ? Theme.highlightInk : Theme.foreground
            }
            MouseTarget { onPicked: game.answer(index) }
          }
        }
        Rectangle {
          anchors.centerIn: parent
          width: board.width * 0.31; height: width; radius: width / 2
          color: game.ready || game.phase === "paused" ? Theme.highlight : "transparent"
          Label {
            anchors.centerIn: parent
            text: game.ready || game.phase === "paused" ? "OK" : game.score
            font.pixelSize: parent.width * 0.36; strong: true
            color: game.ready || game.phase === "paused" ? Theme.highlightInk : Theme.foreground
          }
          MouseTarget { onPicked: game.start() }
        }
      }
      Label {
        anchors.horizontalCenter: parent.horizontalCenter
        text: game.ready ? (game.phase === "miss" ? "OK to try again" : "Press OK to play") :
              game.phase === "paused" ? "OK to continue" : game.phase === "repeat" ? "Repeat the pattern" : " "
        size: 26; strong: true; color: Theme.highlight
      }
    }
  }
}
