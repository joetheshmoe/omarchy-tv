import QtQuick
import Quickshell.Bluetooth
import Quickshell.Networking
import qs.core
import "Nav.js" as Nav

// Clock and the few states worth seeing from the couch: what is playing,
// sound, Bluetooth and network.
FocusScope {
  id: bar
  height: Theme.px(84)

  signal leave()
  signal search()
  property int selected: 0
  readonly property var actions: [
    ["", "Search"], ["󰒓", "Guide"], ["󰸉", "Wallpaper"], ["󰐥", "Power"]
  ]
  function choose(i) {
    if (i === 0) search()
    else if (i === 1) Tv.guideKey()
    else if (i === 2) Tv.show("wallpaper")
    else Tv.show("power")
  }
  Keys.onPressed: function(e) {
    Input.mouseDriving = false
    if (Nav.isBack(e) || e.key === Qt.Key_Down) leave()
    else if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
      selected = (selected + (e.key === Qt.Key_Left ? -1 : 1) + actions.length) % actions.length
      Sfx.play("move")
    }
    else if (Nav.isSelect(e)) choose(selected)
    else return
    e.accepted = true
  }
  property bool live: true
  property date now: new Date()
  Timer {
    running: bar.live
    repeat: true
    triggeredOnStart: true
    // Wake on the minute, not every second.
    interval: (60 - new Date().getSeconds()) * 1000
    onTriggered: { bar.now = new Date(); interval = (60 - bar.now.getSeconds()) * 1000 + 50 }
  }

  readonly property bool btConnected: {
    var ds = Bluetooth.devices.values
    for (var i = 0; i < ds.length; i++) if (ds[i].connected) return true
    return false
  }
  readonly property var wifi: {
    var ds = Networking.devices.values
    for (var i = 0; i < ds.length; i++) if (ds[i].type === DeviceType.Wifi) return ds[i]
    return null
  }
  readonly property string netGlyph: {
    var ds = Networking.devices.values
    for (var i = 0; i < ds.length; i++) if (ds[i].connected && ds[i].type !== DeviceType.Wifi) return "󰈀"
    return wifi && wifi.connected ? "󰖩" : "󰖪"
  }

  readonly property bool compact: width < Theme.px(1310)
  Row {
    id: brand
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    spacing: Theme.px(18)
    Glyph {
      anchors.verticalCenter: parent.verticalCenter
      text: "\udb81\udd02"
      size: 38
      color: Theme.accent
    }
    Label {
      anchors.verticalCenter: parent.verticalCenter
      text: bar.compact ? "TV" : "Omarchy TV"
      size: 30
      strong: true
    }
  }

  Row {
    id: shortcuts
    anchors.left: brand.right
    anchors.leftMargin: Theme.px(bar.compact ? 22 : 44)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Theme.px(10)
    Repeater {
      model: bar.actions
      delegate: Rectangle {
        required property int index
        required property var modelData
        readonly property bool current: bar.activeFocus && bar.selected === index
        height: Theme.px(58)
        width: button.implicitWidth + Theme.px(bar.compact ? 22 : 34)
        radius: Theme.r(14)
        color: current ? Theme.highlight : Theme.alpha(Theme.surface, 0.82)
        border.color: current ? Theme.highlight : Theme.alpha(Theme.foreground, 0.16)
        Row {
          id: button
          anchors.centerIn: parent
          spacing: Theme.px(10)
          Glyph { text: modelData[0]; size: 24; color: current ? Theme.highlightInk : Theme.foreground; anchors.verticalCenter: parent.verticalCenter }
          Label { text: modelData[1]; size: 22; color: current ? Theme.highlightInk : Theme.foreground; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseTarget {
          onHovered: { bar.selected = index; bar.forceActiveFocus() }
          onPicked: bar.choose(index)
        }
      }
    }
  }

  Row {
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    spacing: Theme.px(20)

    Row {
      visible: (!!Tv.nowPlaying || Tv.sleepAt > 0) && bar.width - shortcuts.x - shortcuts.width > Theme.px(650)
      spacing: Theme.px(10)
      anchors.verticalCenter: parent.verticalCenter
      Glyph { text: Tv.sleepAt ? "󰒲" : "󰝚"; size: 26; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
      Label {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(implicitWidth, Theme.px(420), bar.width - shortcuts.x - shortcuts.width - Theme.px(480)))
        text: Tv.sleepAt ? Tv.timerLabel : Tv.nowPlaying ? [Tv.nowPlaying.trackTitle, Tv.nowPlaying.trackArtist].filter(function(s) { return !!s }).join(" · ") : ""
        size: 24
        color: Theme.dim
      }
    }
    Glyph {
      anchors.verticalCenter: parent.verticalCenter
      visible: bar.width > Theme.px(1120)
      text: Tv.muted ? "󰖁" : "󰕾"
      size: 30
      color: Tv.muted ? Theme.urgent : Theme.dim
    }
    Glyph {
      visible: bar.btConnected && bar.width > Theme.px(1280)
      anchors.verticalCenter: parent.verticalCenter
      text: "󰂱"
      size: 30
      color: Theme.dim
    }
    Glyph {
      anchors.verticalCenter: parent.verticalCenter
      visible: bar.width > Theme.px(1170)
      text: bar.netGlyph
      size: 30
      color: Theme.dim
    }
    Column {
      anchors.verticalCenter: parent.verticalCenter
      Label {
        anchors.right: parent.right
        text: Qt.formatTime(bar.now, Qt.locale().timeFormat(Locale.ShortFormat))
        size: 35
        strong: true
      }
      Label {
        anchors.right: parent.right
        visible: bar.width > Theme.px(1160)
        text: Qt.formatDate(bar.now, "dddd d MMMM")
        size: 20
        color: Theme.dim
      }
    }
  }
}
