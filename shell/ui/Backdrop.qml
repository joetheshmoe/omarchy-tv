import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// The current Omarchy wallpaper, decoded once at screen size and darkened so
// text stays readable from across the room. No blur: it costs a pass per frame.
Item {
  id: backdrop
  property real dim: 0.72

  Rectangle { anchors.fill: parent; color: Theme.backgroundDark }

  property string imagePath: ""
  property int revision: 0
  Process {
    id: resolve
    command: [Tv.tvRoot + "/bin/omarchy-tv-wallpaper", Theme.backgroundPath]
    stdout: StdioCollector {
      onStreamFinished: {
        backdrop.imagePath = text.trim().split("\n").pop()
        backdrop.revision++
      }
    }
  }
  // Watch the parent because Omarchy atomically replaces the symlink.
  Process {
    running: !Quickshell.env("OMARCHY_TV_BACKGROUND")
    command: ["inotifywait", "-qm", "-e", "moved_to,create", "--format", "%f",
              Theme.backgroundPath.slice(0, Theme.backgroundPath.lastIndexOf("/"))]
    stdout: SplitParser { onRead: function(line) { if (line === "background") refresh.restart() } }
  }
  Connections { target: Theme; function onGenerationChanged() { refresh.restart() } }
  Timer {
    id: refresh
    running: true
    interval: 60
    onTriggered: if (resolve.running) restart(); else resolve.running = true
  }

  Image {
    id: wall
    anchors.fill: parent
    source: backdrop.imagePath ? "file://" + backdrop.imagePath.split("/").map(encodeURIComponent).join("/") + "?v=" + backdrop.revision : ""
    retainWhileLoading: true
    sourceSize.width: backdrop.width
    sourceSize.height: backdrop.height
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: false
    smooth: true
    opacity: status === Image.Ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 400 } }
  }

  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      GradientStop { position: 0.0; color: Theme.alpha(Theme.backgroundDark, backdrop.dim - 0.08) }
      GradientStop { position: 0.26; color: Theme.alpha(Theme.backgroundDark, Tv.screen === "home" ? 0.12 : backdrop.dim) }
      GradientStop { position: 0.82; color: Theme.alpha(Theme.backgroundDark, Math.min(1, backdrop.dim + 0.2)) }
    }
  }
  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: Theme.alpha(Theme.background, 0.95) }
      GradientStop { position: 0.38; color: Theme.alpha(Theme.background, 0.80) }
      GradientStop { position: 0.84; color: Theme.alpha(Theme.background, 0.02) }
    }
  }
}
