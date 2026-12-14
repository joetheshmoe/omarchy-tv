import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import qs.core

// Use the current Omarchy background. Keep a poster behind the first video
// frame and release the video decoder whenever an app takes the screen.
Item {
  id: backdrop
  property real dim: 0.72

  Rectangle { anchors.fill: parent; color: Theme.backgroundDark }

  property string imagePath: ""
  property string clipPath: ""
  property string failedClip: ""
  property int revision: 0
  readonly property bool showcase: Tv.screen === "wallpaper"
  readonly property bool onStage: Tv.screen === "home" || showcase
  // Brief menu visits can resume from the same frame. Never keep the
  // decoder alive behind an application or the screensaver.
  property bool warm: false
  onOnStageChanged: {
    if (onStage) { retire.stop(); warm = false }
    else if (loaded) { warm = true; retire.restart() }
  }
  Timer { id: retire; interval: 3500; onTriggered: backdrop.warm = false }
  readonly property bool canPlay: !!clipPath && clipPath !== failedClip && Tv.settingsLoaded &&
                                  Tv.settings.liveWallpaper !== false && Tv.homeShown &&
                                  !Tv.ambient && !Tv.launching
  readonly property bool animate: canPlay && onStage && !Tv.guideShown && !Tv.assistantShown &&
                                 !Input.keyboardShown && !Tv.tutorialShown
  readonly property bool loaded: !!movie.item
  readonly property bool playing: loaded && movie.item.playing
  readonly property var videoSink: loaded ? movie.item.videoSink : null

  function fileUrl(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }
  function updateClip(path) {
    if (clipPath !== path) {
      imagePath = ""
      clipPath = path
    }
  }
  Process {
    id: resolve
    command: [Tv.tvRoot + "/bin/omarchy-tv-wallpaper", Theme.backgroundPath]
    property bool video: false
    property bool found: false
    onStarted: { video = false; found = false }
    stdout: SplitParser {
      onRead: function(line) {
        if (line.startsWith("video\t")) {
          resolve.video = true
          backdrop.failedClip = ""
          backdrop.updateClip(line.slice(6))
        } else if (line.startsWith("/")) {
          if (!resolve.video) backdrop.updateClip("")
          backdrop.imagePath = line
          backdrop.revision++
        } else return
        resolve.found = true
      }
    }
    onExited: if (!found) { backdrop.updateClip(""); backdrop.imagePath = "" }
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
    source: backdrop.imagePath ? backdrop.fileUrl(backdrop.imagePath) + "?v=" + backdrop.revision : ""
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

  // No AudioOutput. Qt selects an available video decoder and paces the
  // loop at source frame rate. A still image never constructs a MediaPlayer.
  Loader {
    id: movie
    anchors.fill: parent
    active: backdrop.canPlay && (backdrop.onStage || backdrop.warm)
    asynchronous: true
    sourceComponent: Component {
      VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        readonly property bool playing: player.playing
        opacity: sourceRect.width > 0 && sourceRect.height > 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
        MediaPlayer {
          id: player
          source: backdrop.clipPath ? backdrop.fileUrl(backdrop.clipPath) : ""
          videoOutput: output
          loops: MediaPlayer.Infinite
          onErrorOccurred: function(error, message) {
            if (error !== MediaPlayer.NoError && backdrop.clipPath && String(source) === backdrop.fileUrl(backdrop.clipPath))
              backdrop.failedClip = backdrop.clipPath
          }
        }
        function sync() {
          if (backdrop.animate) player.play()
          else if (player.playing) player.pause()
        }
        Component.onCompleted: sync()
        Connections {
          target: backdrop
          function onAnimateChanged() { output.sync() }
          function onClipPathChanged() { if (backdrop.canPlay) Qt.callLater(output.sync) }
        }
      }
    }
  }

  Rectangle {
    visible: !backdrop.showcase
    anchors.fill: parent
    gradient: Gradient {
      GradientStop { position: 0.0; color: Theme.alpha(Theme.backgroundDark, backdrop.dim - 0.08) }
      GradientStop { position: 0.26; color: Theme.alpha(Theme.backgroundDark, Tv.screen === "home" ? 0.12 : backdrop.dim) }
      GradientStop { position: 0.82; color: Theme.alpha(Theme.backgroundDark, Math.min(1, backdrop.dim + 0.2)) }
    }
  }
  Rectangle {
    visible: !backdrop.showcase
    anchors.fill: parent
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: Theme.alpha(Theme.background, 0.95) }
      GradientStop { position: 0.38; color: Theme.alpha(Theme.background, 0.80) }
      GradientStop { position: 0.84; color: Theme.alpha(Theme.background, 0.02) }
    }
  }
}
