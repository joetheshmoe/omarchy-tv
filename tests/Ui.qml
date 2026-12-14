// The same screens as the TV shell, hosted in a software Window in place
// of compositor-specific layer surfaces. TestCase delivers real Qt events.
import QtQuick
import QtTest
import Quickshell
import qs.ui
import qs.core
import "core/Library.js" as Library

ShellRoot {
  Window {
    id: win
    width: Number(Quickshell.env("TV_WIDTH") || 1920)
    height: Math.round(width * 9 / 16)
    visible: true
    Binding { target: Theme; property: "screenHeight"; value: win.height }
    Binding { target: Theme; property: "zoom"; value: Tv.settings.zoom }
    Backdrop { anchors.fill: parent; dim: Tv.screen === "home" ? 0.74 : 0.88 }
    FocusScope {
      id: body
      x: Math.round(parent.width * (Tv.settings.safe + 0.03))
      y: Math.round(parent.height * (Tv.settings.safe + 0.015))
      width: parent.width - 2*x
      height: parent.height - 2*y + Math.round(parent.height * 0.005)
      focus: true
      HomeScreen { id: home; anchors.fill: parent; focus: visible; visible: Tv.screen === "home" }
      Loader {
        id: screen
        anchors.fill: parent
        active: Tv.screen !== "home"
        focus: active
        sourceComponent: pages[Tv.screen] || null
        readonly property var pages: ({ echo: echoPage, allapps: search, media: media, addapp: add, power: power, settings: settings, omarchymenu: install })
        onLoaded: { item.focus = true; if (item.reset) item.reset() }
      }
      Component { id: echoPage; EchoScreen {} }
      Component { id: search; AllAppsScreen {} }
      Component { id: media; MediaScreen {} }
      Component { id: settings; SettingsScreen {} }
      Component { id: power; PowerScreen {} }
      Component { id: add; AddAppScreen {} }
      Component { id: install; OmarchyMenuScreen {} }
      Connections {
        target: Tv
        function onScreenChanged() { Qt.callLater(win.refocus) }
        function onGuideShownChanged() { Qt.callLater(win.refocus) }
      }
    }
    function refocus() {
      if (Tv.guideShown) guide.reset()
      else if (screen.item) screen.item.forceActiveFocus()
      else home.forceActiveFocus()
    }
    Guide { id: guide; anchors.fill: parent; visible: Tv.guideShown }
    TestCase { id: tc; when: false }
    property int count: 0
    function check(ok, message) {
      if (!ok) throw new Error(message + " (focus " + win.activeFocusItem + ")")
      count++
    }
    function press(key) { tc.keyClick(key, Qt.NoModifier, 1) }
    function snap(name) {
      var dir = Quickshell.env("TV_SHOTS")
      var done = false
      if (!dir) return
      win.contentItem.grabToImage(function(image) { done = image.saveToFile(dir + "/" + name + ".png") })
      for (var n = 0; !done && n < 120; n++) tc.wait(20)
      check(done, "screenshot " + name)
    }

    Timer {
      running: true; interval: 500
      onTriggered: {
        try {
          win.testUi()
          console.log("PASS", win.count, "checks at", win.width, "zoom", Theme.zoom, Tv.desktopApps.length, "desktop entries")
        } catch (err) { console.error("FAIL", String(err), err.stack) }
        Qt.quit()
      }
    }
    function testUi() {
      check(Tv.probed && Tv.settingsLoaded, "catalog & settings")
      check(home.focusedApp.id === "youtube", "initial focus")
      check(Object.keys(Sfx.players).length === 0, "no audio players in silence")
      check(Tv.desktopApps.length > 0, "desktop discovery")
      check(Tv.desktopApps.filter(a => a.name === "Chromium" || a.name === "Brave Origin")
            .every(a => a.type === "web" && a.kiosk === false && a.browser), "browser isolation")
      check(Tv.desktopApps.every(a => a.exec?.[0] !== "omarchy-tv"), "no recursive launcher")
      check(Tv.desktopApps.some(a => a.name === "Fixture" && a.type === "web" && a.input === "pointer"), "Omarchy web app")
      check(Library.matchesPlayer("org.mpris.MediaPlayer2.chromium.instance231", ["231"]), "Chromium player ID")
      check(!Library.matchesPlayer("org.mpris.MediaPlayer2.chromium.instance2312", ["231"]), "reject partial PID")
      check(!Library.matchesPlayer("org.mpris.MediaPlayer2.mpv", ["231"]), "reject desktop mpv")
      check(String(Theme.highlightInk) === Theme.ink(Theme.highlight), "focused contrast")
      snap("home")
      tc.wait(160)
      press(Qt.Key_Right)
      check(home.focusedApp.id === "netflix", "right")
      press(Qt.Key_Down)
      check(home.currentRow.title === "Listen", "down")
      press(Qt.Key_Up)
      check(home.focusedApp.id === "netflix", "remember horizontal focus")
      press(Qt.Key_Home)
      check(home.focusedApp.id === "youtube", "home")
      press(Qt.Key_PageDown)
      check(home.currentRow.title === "Listen", "bumper down")
      press(Qt.Key_PageUp)
      check(home.currentRow.title === "Watch", "bumper up")
      press(Qt.Key_3)
      check(home.currentRow.title === "Play", "channel 3")
      press(Qt.Key_Home)
      press(Qt.Key_Up)
      press(Qt.Key_Right)
      press(Qt.Key_Return)
      tc.wait(60)
      check(Tv.guideShown, "guide from top bar")
      snap("guide")
      press(Qt.Key_Down)
      press(Qt.Key_Down)
      press(Qt.Key_Right)
      check(Tv.sleepChoice === 15 && Tv.sleepAt > Date.now(), "timer on")
      press(Qt.Key_Left)
      check(Tv.sleepAt === 0, "timer off")
      press(Qt.Key_Escape)
      tc.wait(50)
      check(!Tv.guideShown, "guide back")
      press(Qt.Key_Left)
      press(Qt.Key_Return)
      tc.wait(120)
      check(Tv.screen === "allapps" && screen.item.searching, "OSK from search")
      snap("search")
      press(Qt.Key_Return)
      check(screen.item.query === "q", "D-pad typing")
      for (var i = 0; i < 3; i++) press(Qt.Key_Down)
      for (i = 0; i < 4; i++) press(Qt.Key_Right)
      press(Qt.Key_Down)
      press(Qt.Key_Return)
      check(!screen.item.searching && screen.item.query === "q", "D-pad show results at bottom edge")
      press(Qt.Key_Escape)
      press(Qt.Key_Up)
      check(screen.item.searching && screen.item.query === "", "D-pad reopen keyboard")
      press(Qt.Key_M); press(Qt.Key_O); press(Qt.Key_O)
      press(Qt.Key_Return)
      check(!screen.item.searching && screen.item.query === "moo", "physical input")
      check(screen.item.results[0].name === "Moonlight", "gamepad app discovery")
      press(Qt.Key_Escape)
      check(screen.item.query === "", "clear search")
      press(Qt.Key_Escape)
      tc.wait(40)
      check(Tv.screen === "home", "back home")
      press(Qt.Key_Home)
      press(Qt.Key_F); press(Qt.Key_I); press(Qt.Key_X)
      tc.wait(100)
      check(screen.item.query === "fix" && screen.item.results[0].name === "Fixture", "type to search")
      press(Qt.Key_F10)
      tc.wait(50)
      check(Tv.screen === "addapp" && screen.item.draft.type === "web", "preserve web profile on add")
      Tv.show("home"); tc.wait(50)
      press(Qt.Key_Home)
      press(Qt.Key_Right)
      press(Qt.Key_F10)
      check(!!home.menuApp, "menu")
      press(Qt.Key_Down)
      press(Qt.Key_Return)
      tc.wait(220)
      check(Tv.favorites.length === 1 && Tv.rows[0].id === "favorites", "pin")
      check(home.focusedApp.id === "netflix", "pinned focus")
      snap("pinned")
      press(Qt.Key_F10); press(Qt.Key_Down); press(Qt.Key_Return)
      tc.wait(160)
      check(Tv.favorites.length === 0 && Tv.rows[0].id === "watch", "unpin")
      check(home.focusedApp.id === "netflix", "focus restored after unpin")
      Tv.setSetting("brandColors", true); tc.wait(100)
      check(home.focusedApp.id === "netflix", "theme change keeps focus")
      snap("branded")
      Tv.setSetting("brandColors", false)
      press(Qt.Key_Home)
      press(Qt.Key_F10); press(Qt.Key_Down); press(Qt.Key_Down); press(Qt.Key_Return)
      check(home.moving === "app", "move menu")
      press(Qt.Key_Right); tc.wait(100)
      check(home.focusedApp.id === "youtube" && home.currentRow.currentIndex === 1, "move with focus")
      press(Qt.Key_Return)
      check(!home.moving && Tv.rows[0].apps[1].id === "youtube", "drop")
      Tv.resetLayout(); tc.wait(50)
      check(Tv.rows[0].apps[0].id === "youtube", "restore layout")
      Tv.open(Tv.appIndex.videos); tc.wait(180)
      check(Tv.screen === "media", "video browser")
      var paths = screen.item.playlist(0, false)
      check(paths.length === 3 && paths[1].includes("#"), "media files and special characters")
      check(screen.item.playlist(1, false).length === 2, "play from here")
      check(screen.item.playlist(1, true).sort().join() === paths.sort().join(), "shuffle permutation")
      press(Qt.Key_F10)
      check(screen.item.options, "queue menu")
      snap("queue")
      press(Qt.Key_Escape); press(Qt.Key_Escape)
      tc.wait(70)
      check(Tv.screen === "home", "dismiss queue")
      Tv.show("settings"); tc.wait(150)
      check(screen.item.category === "sound", "settings")
      press(Qt.Key_Down)
      check(screen.item.category === "bluetooth", "setting navigation")
      press(Qt.Key_Escape); tc.wait(50)
      check(Tv.screen === "home", "back from settings")
      Tv.open(Tv.appIndex.echo); tc.wait(40)
      var game = screen.item
      check(game.ready, "Echo ready")
      snap("echo")
      press(Qt.Key_Return)
      check(game.phase === "watch", "Echo demonstration")
      tc.wait(1370)
      check(game.phase === "repeat", "Echo input")
      press(game.keys[game.sequence[0]])
      check(game.score === 1 && Tv.settings.echoBest === 1, "Echo high score")
      Tv.guideKey(); tc.wait(50)
      check(game.phase === "paused", "Echo pause")
      Tv.guideKey(); tc.wait(50)
      press(Qt.Key_Return)
      check(game.phase === "watch", "Echo replay")
      press(Qt.Key_Escape); tc.wait(50)
      check(Tv.screen === "home", "Echo back")
      Tv.show("power"); tc.wait(60)
      press(Qt.Key_Escape); tc.wait(50)
      check(Tv.screen === "home", "back from power")
      Tv.setSleep(1)
      Tv.sleepAt = Date.now() - 1
      tc.wait(1150)
      check(Tv.ambient && !Tv.sleepAt, "timer expiry")
      Tv.homeKey()
      check(!Tv.ambient, "wake")
      Tv.show("allapps", { initial: "zzzzzznosuchapp" }); tc.wait(40)
      check(screen.item.results.length === 0, "empty results")
      press(Qt.Key_Escape); press(Qt.Key_Escape); tc.wait(50)
      check(Tv.screen === "home", "back from empty search")
      Theme.parseShell('[hyprland]\nactive-border = "#aabbcc"\n[popups]\nborder = "hyprland.active-border"')
      check(String(Theme.popupBorder) === "#aabbcc", "quoted shell colors")
      Theme.parseShell('[hyprland]\nactive-border = "rgba(aa11ccff) rgba(ff1122ff) 45deg"')
      check(String(Theme.activeBorder) === "#aa11cc", "border gradient")
    }
  }
}
