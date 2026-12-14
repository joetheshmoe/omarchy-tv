import QtQuick
import Qt.labs.folderlistmodel
import qs.core
import "Nav.js" as Nav

// Browse a folder of videos or music and play with mpv (hardware decoding,
// remote keys, resumes where you stopped).
FocusScope {
  id: media

  property var app: Tv.screenArgs.app || ({})
  property string rootFolder: String(Tv.screenArgs.folder || "~/Videos").replace(/^~/, Tv.home)
  property string folder: rootFolder

  readonly property var exts: ["mkv", "mp4", "webm", "avi", "mov", "m4v", "ts", "mpg", "mpeg", "wmv", "flv",
                               "mp3", "flac", "ogg", "opus", "m4a", "wav", "aac", "alac", "wma"]

  function reset() { folder = rootFolder; list.currentIndex = 0; list.forceActiveFocus() }
  onRootFolderChanged: folder = rootFolder

  property bool options: false
  function showOptions() {
    if (list.currentIndex < 0 || files.get(list.currentIndex, "fileIsDir")) return
    options = true
    actions.currentIndex = 0
    actions.forceActiveFocus()
  }
  function dismiss() { options = false; list.forceActiveFocus() }

  // Keep a launch well below Linux's per-argument limit, even with UTF-8
  // paths. Queue only regular media entries in this directory.
  function playlist(start, shuffle) {
    var paths = [], chars = 0
    for (var i = shuffle ? 0 : start; i < files.count; i++) {
      if (files.get(i, "fileIsDir")) continue
      var path = files.get(i, "filePath")
      if (paths.length >= 250 || chars + path.length > 20000) break
      chars += path.length
      paths.push(path)
    }
    if (shuffle) {
      for (var j = paths.length - 1; j > 0; j--) {
        var k = Math.floor(Math.random() * (j + 1))
        var tmp = paths[k]; paths[k] = paths[j]; paths[j] = tmp
      }
    }
    return paths
  }

  function play(mode) {
    var index = list.currentIndex
    if (index < 0 || files.get(index, "fileIsDir")) return
    var paths = mode === "single" ? [files.get(index, "filePath")] : playlist(index, mode === "shuffle")
    if (!paths.length) return
    var file = paths.shift()
    var cli = mode === "single" && Tv.settings.musicPlayer === "cliamp" && Tv.present.cliamp &&
              /\.(mp3|flac|ogg|opus|m4a|wav|aac|alac|wma)$/i.test(file)
    Tv.openWith(media.app, { file: file, queue: paths, player: cli ? "cliamp" : "mpv" })
  }
  function choose() {
    if (list.currentIndex < 0) return
    var path = files.get(list.currentIndex, "filePath")
    if (files.get(list.currentIndex, "fileIsDir")) { media.folder = path; list.currentIndex = 0 }
    else play("single")
  }

  FolderListModel {
    id: files
    folder: "file://" + media.folder.split("/").map(encodeURIComponent).join("/")
    showDirsFirst: true
    showHidden: false
    showDotAndDotDot: false
    sortField: FolderListModel.Name
    nameFilters: media.exts.map(function(e) { return "*." + e }).concat(media.exts.map(function(e) { return "*." + e.toUpperCase() }))
  }

  ScreenHeader {
    id: header
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    hint: "Menu for queue or shuffle   ·   Back"
    title: media.app.name || "Media"
    glyph: media.app.glyph || "󰎁"
  }

  Label {
    id: crumb
    anchors.top: header.bottom
    anchors.left: parent.left
    text: media.folder.replace(Tv.home, "~")
    size: 24
    color: Theme.secondary
  }

  ListView {
    id: list
    anchors.top: crumb.bottom
    anchors.topMargin: Theme.px(26)
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    focus: true
    clip: true
    interactive: false
    keyNavigationEnabled: true
    model: files
    spacing: Theme.px(8)
    highlightMoveDuration: 120
    highlightRangeMode: Input.mouseDriving ? ListView.NoHighlightRange : ListView.ApplyRange
    preferredHighlightBegin: height * 0.3
    preferredHighlightEnd: height * 0.7
    reuseItems: true

    delegate: Rectangle {
      required property string fileName
      required property string filePath
      required property bool fileIsDir
      required property int index
      readonly property bool current: ListView.isCurrentItem && list.activeFocus
      width: list.width
      MouseTarget {
        onHovered: list.currentIndex = parent.index
        onPressAndHold: { list.currentIndex = parent.index; media.showOptions() }
        onPicked: { list.currentIndex = parent.index; media.choose() }
      }
      height: Theme.px(78)
      radius: Theme.r(14)
      color: current ? Theme.alpha(Theme.activeBorder, Math.max(0.28, Theme.selectedFill + 0.1)) : Theme.alpha(Theme.surface, 0.5)
      border.width: current ? Theme.px(3) : Theme.px(1)
      border.color: current ? Theme.activeBorder : Theme.alpha(Theme.foreground, 0.1)
      Glyph {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        text: parent.fileIsDir ? "󰉋" : /\.(mp3|flac|ogg|opus|m4a|wav|aac|alac|wma)$/i.test(parent.fileName) ? "󰝚" : "󰎁"
        size: 32
        color: Theme.accent
      }
      Label {
        anchors.left: icon.right
        anchors.leftMargin: Theme.px(20)
        anchors.right: parent.right
        anchors.rightMargin: Theme.px(24)
        anchors.verticalCenter: parent.verticalCenter
        text: parent.fileName.replace(/\.[^.]+$/, "").replace(/[._]+/g, " ")
        size: 28
        color: Theme.foreground
      }
    }

    onCurrentIndexChanged: if (activeFocus) Sfx.play("move")

    Keys.onPressed: function(e) {
      Input.mouseDriving = false
      if (Nav.isSelect(e) && list.currentIndex >= 0) {
        media.choose()
        e.accepted = true
      } else if (Nav.isMenu(e)) {
        media.showOptions()
        e.accepted = true
      } else if (Nav.isBack(e)) {
        if (media.folder !== media.rootFolder) {
          media.folder = media.folder.replace(/\/[^\/]+\/?$/, "") || media.rootFolder
          list.currentIndex = 0
        } else Tv.back()
        e.accepted = true
      }
    }
  }

  Label {
    anchors.centerIn: list
    visible: files.status === FolderListModel.Ready && files.count === 0
    text: "Nothing to play in " + media.folder.replace(Tv.home, "~")
    size: 32
    color: Theme.dim
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: -Theme.px(200)
    visible: media.options
    color: Theme.alpha(Theme.backgroundDark, 0.92)
    MouseTarget { onPicked: media.dismiss() }
    MenuList {
      id: actions
      anchors.centerIn: parent
      width: Math.min(media.width, Theme.px(820))
      height: Theme.px(290)
      items: [
        { key: "single", label: "Play this file", glyph: "󰐊" },
        { key: "queue", label: "Play from here", glyph: "󰐌", detail: "Continue through this folder in mpv" },
        { key: "shuffle", label: "Shuffle folder", glyph: "󰒝", detail: "Mix up to 250 files in mpv" }
      ]
      onActivated: function(item) { media.dismiss(); media.play(item.key) }
      Keys.onPressed: function(e) {
        if (Nav.isBack(e) || Nav.isMenu(e)) { media.dismiss(); e.accepted = true }
      }
    }
  }
}
