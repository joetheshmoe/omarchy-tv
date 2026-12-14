    function take(name) { tc.wait(270); plates(name) }
    function plates(name) {
      matte.color = "black"; tc.wait(24); snap(name)
      matte.color = "white"; tc.wait(24); snap(name + "_mask")
      matte.color = "black"
    }
    function testUi() {
      check(home.focusedApp.id === "youtube", "home")
      take("home")
      if (Quickshell.env("FILM_THEME") !== "tokyo-night") return
      press(Qt.Key_Right); take("netflix")
      press(Qt.Key_Right); take("twitch")
      press(Qt.Key_Down); take("listen")
      press(Qt.Key_Right); take("spotify")
      press(Qt.Key_Down); take("play")
      press(Qt.Key_Right); take("moonlight")
      check(home.focusedApp.id === "moonlight", "moonlight")
      press(Qt.Key_F10); tc.wait(100); press(Qt.Key_Down); take("pin")
      press(Qt.Key_Return); take("favorites")
      check(Tv.pinned("moonlight"), "pinned")
      Tv.setSetting("favorites", []); tc.wait(240); press(Qt.Key_Home)
      press(Qt.Key_Slash); take("search")
      press(Qt.Key_M); take("m")
      press(Qt.Key_O); take("mo")
      press(Qt.Key_O); take("moo")
      press(Qt.Key_N); take("moon")
      press(Qt.Key_Return); take("result")
      check(screen.item.results[0].id === "moonlight", "result")
      Tv.show("home"); tc.wait(250); press(Qt.Key_Home)
      Tv.guideKey(); take("guide")
      press(Qt.Key_Down); press(Qt.Key_Down); tc.wait(100)
      press(Qt.Key_Right); take("timer15")
      press(Qt.Key_Right); take("timer30")
      Tv.guideKey(); Tv.setSleep(0)
      Tv.setSetting("brandColors", true); take("color")
      Tv.open(Tv.appIndex.echo); take("echo")
      var echo = screen.item
      echo.phase = "watch"
      echo.sequence = [0,1,3,2]
      echo.score = 3
      for (var i=0; i<4; i++) {
        echo.position = i+1
        echo.pulse = echo.sequence[i]
        tc.wait(85); plates("echo"+i)
      }
      echo.phase = "repeat"; echo.position = 0; echo.pulse = -1
      take("repeat")
      Tv.open(Tv.appIndex.orbit); take("orbit")
      var g = screen.item
      g.hit(); g.playhead.stop()
      for (var j=0; j<60; j++) {
        g.degrees = j*6
        if (j === 20 || j === 40) {
          g.hit()
          g.target = j === 20 ? 240 : 0
          tc.wait(230)
        }
        tc.wait(10); plates("turn"+j)
      }
      check(g.score === 2, "two catches")
      Tv.show("wallpaper"); tc.wait(60); press(Qt.Key_Return); take("clock")
    }
  }
}
