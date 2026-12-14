import QtQuick
import qs.core
import "Nav.js" as Nav

// The guide: Home pressed inside an app slides this over it. Everything to
// leave, switch or close the app is one or two presses away.
FocusScope {
  id: guide

  readonly property string appId: Tv.frontApp
  readonly property var app: appId ? Tv.appFor(appId) : ({ name: "Quick guide", glyph: "󰒓" })
  readonly property string playerId: appId || Tv.lastApp
  readonly property bool local: Tv.localPlayer(playerId)
  readonly property var player: playerId ? Tv.playersFor(playerId)[0] : null

  readonly property var items: {
    var list = appId ? [
      { key: "resume", label: "Back to " + app.name, glyph: "󰐊" },
      { key: "home", label: "Home", glyph: "󰋜", detail: "Press Home again to get here" }
    ] : [
      { key: "search", label: "Search apps", glyph: "" },
      { key: "settings", label: "Settings", glyph: "󰒓" }
    ]
    if (app.type === "web") {
      if (app.kiosk === false) list.push({ key: "address", label: "Search or enter URL", glyph: "", detail: "Choose Send + Enter to navigate" })
      if (app.input === "pointer") list.push({ key: "back", label: "Previous page", glyph: "←" })
      list.push({ key: "reload", label: "Reload page", glyph: "󰑐" })
    }
    if (local || (player && player.canTogglePlaying))
      list.push({ key: "play-pause", label: "Play / pause", glyph: "󰐎", detail: player && player.trackTitle || Tv.appFor(playerId).name })
    if (local || (player && player.canSeek))
      list.push({ key: "seek", kind: "choice", label: "Seek", value: "10 sec", glyph: "󰒭" })
    if (local) {
      list.push({ key: "sub", label: "Cycle subtitles", glyph: "󰨖" })
      list.push({ key: "audio", label: "Switch audio track", glyph: "󰕾" })
      list.push({ key: "next", label: "Next in queue", glyph: "󰒭" })
    }
    list.push({ key: "sleep", kind: "choice", label: "Sleep timer", glyph: "󰒲",
                value: Tv.sleepChoice ? Tv.sleepChoice + " min" : "Off",
                detail: Tv.sleepAt ? "Dim at " + Tv.timerLabel + " · PC stays on" : "Pause and dim · PC stays on" })
    list.push({ key: "volume", kind: "slider", label: "Volume", glyph: Tv.muted ? "󰖁" : "󰕾", level: Tv.volume, detail: Tv.muted ? "Muted" : Math.round(Tv.volume * 100) + "%" })
    list.push({ key: "mute", kind: "toggle", label: "Mute", glyph: "󰖁", on: Tv.muted })
    list.push({ key: "sounds", kind: "toggle", label: "Interface sounds", glyph: "󰎇", on: Sfx.enabled,
                detail: Sfx.enabled ? Sfx.packLabel(Sfx.pack) + " · " + Math.round(Sfx.volume * 100) + "%" : "Off" })
    if (Tv.sinks.length > 1) list.push({ key: "sink", kind: "choice", label: "Audio output", value: " ", detail: Tv.sink ? Tv.sink.description || Tv.sink.name : "Default" })
    var others = Tv.running.filter(function(id) { return id !== guide.appId })
    if (others.length) list.push({ kind: "header", label: "Switch to" })
    for (var i = 0; i < others.length; i++) {
      var o = Tv.appFor(others[i])
      list.push({ key: "switch", id: others[i], label: o.name, glyph: o.glyph || "󰀻" })
    }
    if (appId) {
      list.push({ kind: "header", label: app.name })
      list.push({ key: "close", label: "Close " + app.name, glyph: "󰅖" })
      list.push({ key: "kill", label: "Force quit", glyph: "󰅜", danger: true, detail: "For an app that stopped responding" })
      list.push({ kind: "header", label: "Tools" })
      list.push({ key: "keyboard", label: "Keyboard", glyph: "\udb80\udf0c", detail: "L3 on a controller, Super+K" })
      list.push({ key: "pointer", label: "Move pointer with arrows", glyph: "\udb80\udf7d", detail: "OK clicks · Back leaves pointer mode" })
      if (Input.voiceAvailable) list.push({ key: "dictate", label: "Dictate", glyph: "\udb80\udf6c", detail: "Speak into the app · hold R3 anywhere" })
    }
    if (Assistant.agent) list.push({ key: "ask", label: "Ask " + Assistant.agentName, glyph: "\udb81\udea9", detail: "Hold Guide anywhere" })
    list.push({ kind: "header", label: "System" })
    list.push({ key: "power", label: "Power", glyph: "󰐥" })
    return list
  }

  function adjust(item, step) {
    if (item.key === "volume") Tv.changeVolume(step * 0.05)
    if (item.key === "sleep") Tv.cycleSleep(step)
    if (item.key === "seek") Tv.mediaKey(step > 0 ? "forward" : "rewind")
    if (item.key === "sink" && Tv.sinks.length) {
      var sinks = Tv.sinks
      Tv.setSink(sinks[(sinks.indexOf(Tv.sink) + step + sinks.length) % sinks.length])
    }
  }

  function reset() { menu.currentIndex = 0; menu.forceActiveFocus() }

  MouseTarget { onPicked: Tv.guideShown = false }

  Rectangle {
    id: panel
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    anchors.left: parent.left
    width: Theme.px(720)
    color: Theme.alpha(Theme.background, 0.97)

    MouseTarget {} // clicks on the panel stay on it

    Rectangle {
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: Theme.px(2)
      color: Theme.popupBorder
    }

    Row {
      id: head
      x: Theme.px(48)
      y: Theme.px(56)
      spacing: Theme.px(20)
      Rectangle {
        width: Theme.px(84); height: width; radius: Theme.r(18)
        color: Theme.highlight
        Glyph { anchors.centerIn: parent; text: guide.app.glyph || "󰀻"; size: 44; color: Theme.highlightInk }
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        Label { text: guide.app.name; size: 38; strong: true; width: Theme.px(420) }
        Label { text: guide.appId ? "In app" : "Omarchy TV"; size: 22; color: Theme.dim }
      }
    }

    MenuList {
      id: menu
      anchors.top: head.bottom
      anchors.topMargin: Theme.px(34)
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.leftMargin: Theme.px(36)
      anchors.rightMargin: Theme.px(36)
      anchors.bottomMargin: Theme.px(40)
      rowHeight: 78
      focus: true
      items: guide.items
      onActivated: function(item) {
        if (item.key === "resume") Tv.guideShown = false
        else if (item.kind === "choice") guide.adjust(item, 1)
        else if (["address", "reload", "back"].includes(item.key)) Input.browserKey(item.key)
        else if (item.key === "search") Tv.show("allapps", { search: true })
        else if (item.key === "settings") Tv.show("settings")
        else if (["play-pause", "sub", "audio", "next"].includes(item.key)) {
          Tv.mediaKey(item.key)
          if (item.key !== "play-pause") Tv.guideShown = false
        }
        else if (item.key === "home") Tv.goHome()
        else if (item.key === "switch") Tv.resume(item.id)
        else if (item.key === "close") Tv.closeApp(guide.appId, false)
        else if (item.key === "kill") Tv.closeApp(guide.appId, true)
        else if (item.key === "mute") Tv.toggleMute()
        else if (item.key === "sounds") Sfx.toggle()
        else if (item.key === "power") Tv.show("power")
        else if (item.key === "keyboard") { Tv.guideShown = false; Input.showKeyboard("app", Input.imeActive && Input.imePurpose === 8) }
        else if (item.key === "pointer") {
          Tv.guideShown = false
          // Once the guide is gone the toggle sees the app; from a remote,
          // arrows drive the pointer.
          Qt.callLater(function() { Input.togglePointer(true) })
        }
        else if (item.key === "dictate") { Tv.guideShown = false; Qt.callLater(function() { Input.startTalking("app") }) }
        else if (item.key === "ask") Assistant.show()
      }
      onAdjust: function(item, step) { guide.adjust(item, step) }
      Keys.onPressed: function(e) {
        if (Nav.isBack(e) || Nav.isMenu(e)) { Tv.guideShown = false; e.accepted = true }
      }
    }
  }
}
