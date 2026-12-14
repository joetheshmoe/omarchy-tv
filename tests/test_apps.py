"""Use real launcher logic, replacing the systemd boundary with an argv recorder."""
import array
import json
import wave
import os
from pathlib import Path
import runpy
import shutil
import statistics
import subprocess
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
APPS = {a["id"]: a for a in json.loads((ROOT / "apps/catalog.json").read_text())["apps"]}
LAUNCH = ROOT / "bin/omarchy-tv-app"
PAD = runpy.run_path(ROOT / "bin/omarchy-tv-gamepad")
MPV = runpy.run_path(ROOT / "bin/omarchy-tv-mpv")


class Apps(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.lab = Path(tmp.name)
        self.env = dict(os.environ, OMARCHY_TV_ROOT=str(ROOT), OMARCHY_TV_STATE=str(self.lab),
                        OMARCHY_TV_TEST="1", HOME=str(self.lab), XDG_DATA_HOME=str(self.lab),
                        PATH=f"{self.lab}:/usr/bin", CAP=str(self.lab / "record"))
        for name in ["systemctl", "pgrep", "steam", "chromium", "google-chrome-stable",
                     "brave-origin", "foot", "moonlight", "retroarch", "spotify", "cliamp",
                     "jellyfin-desktop", "jellyfinmediaplayer", "kodi", "omarchy-control", "mpv"]:
            (self.lab / name).symlink_to("/usr/bin/false")
        self.stub("omarchy-games-vibes-launch", "echo file:///fixture/index.html")
        self.stub("systemd-run", """printf '%s\\0' "$QT_SCALE_FACTOR" "$CUSTOM" "$@" > "$CAP.tmp"
mv "$CAP.tmp" "$CAP" """)
        self.record = self.lab / "record"

    def stub(self, name, src):
        path = self.lab / name
        path.unlink(missing_ok=True)
        path.write_text("#!/bin/bash\n" + src + "\n")
        path.chmod(0o700)

    def launch(self, app, tool=LAUNCH, fails=False):
        self.record.unlink(missing_ok=True)
        proc = subprocess.run([tool, "run", json.dumps(app)], env=self.env, capture_output=True, timeout=5)
        if fails:
            self.assertEqual(proc.returncode, 3)
            self.assertFalse(self.record.exists())
            return
        self.assertEqual(proc.returncode, 0, proc.stderr)
        for _ in range(200):
            if self.record.exists():
                break
            time.sleep(.001)
        raw = self.record.read_text().split("\0")[:-1]
        self.assertIn("--slice=omarchy-tv-test.slice", raw)
        self.vars = raw[:2]
        return raw[raw.index("--") + 1:]

    def test_catalog(self):
        for name, app in APPS.items():
            with self.subTest(name=name):
                if app["type"] == "builtin":
                    if app["screen"] == "assistant":
                        self.assertIn('app.screen === "assistant"', (ROOT / "shell/core/Tv.qml").read_text())
                    else:
                        self.assertIn('case "' + app["screen"] + '"', (ROOT / "shell/shell.qml").read_text())
                    continue
                argv = self.launch(dict(app, file="/tmp/test clip.mp4"))
                if app["type"] in ("web", "vibes"):
                    self.assertEqual(argv[0], "google-chrome-stable" if app.get("drm") else "chromium")
                    self.assertIn("--ozone-platform=wayland", argv)
                    self.assertIn("--user-data-dir=" + str(self.lab / "test-data/profiles" / name), argv)
                    self.assertIn("--kiosk" if app.get("kiosk", True) else "--new-window", argv)
                    self.assertEqual(argv[-1], app.get("url", "file:///fixture/index.html"))
                elif app["type"] == "steam":
                    self.assertEqual(argv, ["steam", "-gamepadui"])
                elif app["type"] == "media":
                    self.assertEqual(argv[0], "mpv")
                elif app["type"] == "terminal":
                    self.assertEqual(argv[-len(app["exec"]):], app["exec"])
                else:
                    self.assertEqual(argv, app["exec"])

    def test_felt(self):
        effects = list((ROOT / "sounds/felt").glob("*.wav"))
        self.assertEqual({f.name for f in effects}, {f.name for f in (ROOT / "sounds/soft").glob("*.wav")})
        for path in effects:
            with self.subTest(effect=path.name), wave.open(str(path)) as wav:
                self.assertEqual((wav.getnchannels(), wav.getframerate(), wav.getsampwidth()), (1, 44100, 2))
                self.assertLess(wav.getnframes(), 0.21 * 44100)
                samples = array.array("h", wav.readframes(wav.getnframes()))
                self.assertTrue(0.02 < max(map(abs, samples)) / 32768 < 0.22)
                self.assertEqual((samples[0], samples[-1]), (0, 0))

    def test_cue_launch(self):
        # Stop at the compositor boundary. All session files stay in the fixture.
        self.env.pop("OMARCHY_TV_TEST")
        self.env.update(XDG_RUNTIME_DIR=str(self.lab / "run"), HYPRLAND_INSTANCE_SIGNATURE="fixture")
        self.stub("hyprctl", "exit 37")
        cfg = self.lab / ".config/omarchy-tv/settings.json"
        cfg.parent.mkdir(parents=True)
        cfg.write_text('{"sounds":"off","favorites":["orbit"],"soundVolume":0.3}')
        args = [ROOT / "bin/omarchy-tv", "--cues"]
        p = subprocess.run(args, env=self.env, capture_output=True, timeout=4)
        self.assertEqual(p.returncode, 37, p.stderr)
        self.assertEqual(json.loads(cfg.read_text()), dict(sounds="felt", favorites=["orbit"], soundVolume=0.3))
        cfg.write_text("{broken")
        self.assertNotEqual(subprocess.run(args, env=self.env, capture_output=True, timeout=4).returncode, 0)
        self.assertEqual(cfg.read_text(), "{broken")

    def test_browser(self):
        self.assertNotIn("--kiosk", self.launch(APPS["browser"]))
        self.assertIn("--user-agent=" + APPS["youtube"]["userAgent"], self.launch(APPS["youtube"]))
        (self.lab / "google-chrome-stable").unlink()
        self.assertEqual(self.launch(APPS["netflix"])[0], "brave-origin")

    def test_reject_invalid(self):
        for spec in [dict(APPS["browser"], profile="../bad"), dict(APPS["youtube"], url="--flag"),
                     dict(APPS["music"], file=""), {"id": "../bad"}, {"id": "noexec"},
                     {"id": "bad", "exec": ["unknown-tv-program"]}, {"id": "weird", "type": "unknown"}]:
            with self.subTest(id=spec["id"]):
                self.launch(spec, fails=True)

    def test_single_instance(self):
        self.stub("pgrep", "exit 0")
        self.launch(APPS["steam"], fails=True)
        self.launch(dict(id="spotify", type="desktop", exec=["spotify"]), fails=True)

    def test_desktop(self):
        argv = ["foot", "--title=Spaces & symbols", "hello\nworld", ""]
        self.assertEqual(self.launch(dict(id="desk", type="desktop", exec=argv, scale=1.75,
                                          env={"CUSTOM": "quoted & ok"})), argv)
        self.assertEqual(self.vars, ["1.75", "quoted & ok"])

    def test_media(self):
        files = ["/tmp/1 #.mkv", "/tmp/2 & test.mkv", "/tmp/\nnext file.mp4"]
        args = self.launch(dict(APPS["videos"], file=files[0], queue=files[1:]))
        self.assertEqual(args[args.index("--") + 1:], files)
        self.assertIn("--playlist-start=0", args)
        self.assertIn("--input-ipc-server=" + str(self.lab / "apps/videos.sock"), args)
        self.assertEqual(self.launch(dict(APPS["music"], file="test.FLAC", player="cliamp"))[-2:], ["cliamp", "test.FLAC"])

    def test_real_mpv(self):
        if not shutil.which("mpv"):
            self.skipTest("mpv not installed")
        # Exercise the queue and real input file without a GPU, display or sound server.
        args = self.launch(dict(APPS["music"], file=str(ROOT / "sounds/soft/move.wav"),
                                queue=[str(ROOT / "sounds/glass/open.wav")]))
        args = [arg for arg in args if not arg.startswith(("--vo=", "--input-ipc-server=", "--force-window="))]
        opts = ["--no-config", "--vo=null", "--ao=null", "--no-load-select", "--no-load-console",
                "--no-load-scripts", "--no-load-stats-overlay", "--no-osc", "--no-load-auto-profiles"]
        p = subprocess.run([shutil.which("mpv")] + opts + args[1:], env=self.env, timeout=5,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertNotIn("Unknown key", p.stdout)
        self.assertIn("move.wav", p.stdout)
        self.assertIn("open.wav", p.stdout)

    def test_mpv_control(self):
        # Use mpv itself to validate all nine commands against a real playlist.
        player = shutil.which("mpv")
        if not player:
            self.skipTest("mpv not installed")
        opts = ["--no-config", "--vo=null", "--ao=null", "--no-load-select", "--no-load-console",
                "--no-load-scripts", "--no-load-stats-overlay", "--no-osc", "--no-load-auto-profiles"]
        self.assertEqual(MPV["main"]("../bad", "audio"), 2)
        self.assertEqual(MPV["main"]("video", "invalid"), 2)
        opts += ["--pause", "--script=" + str(ROOT / "tests/playback.lua"),
                 "av://lavfi:testsrc=duration=30", "av://lavfi:testsrc=duration=20"]
        self.env["TV_MPV_COMMANDS"] = json.dumps(MPV["COMMANDS"])
        p = subprocess.run([player] + opts, env=self.env, timeout=5,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.assertEqual(p.returncode, 0, p.stdout)
        for name in MPV["COMMANDS"]:
            self.assertIn("OK " + name, p.stdout)

    @unittest.skipUnless(os.getenv("TV_BASELINE"), "set TV_BASELINE to compare launchers")
    def test_benchmark(self):
        old = Path(os.environ["TV_BASELINE"]).resolve()
        times = {old: [], LAUNCH: []}
        for n in range(22):
            for tool in ([old, LAUNCH] if n % 2 else [LAUNCH, old]):
                start = time.perf_counter()
                self.launch(APPS["youtube"], tool)
                if n >= 2:
                    times[tool].append((time.perf_counter()-start)*1000)
        print("YouTube launcher to mock systemd boundary, median of 20")
        for tool, values in times.items():
            print(tool.name, round(statistics.median(values), 2), "ms")


class Pad(unittest.TestCase):
    def setUp(self):
        from unittest.mock import Mock, patch
        with patch.dict(PAD["Bridge"].__init__.__globals__, UInput=lambda *a, **kw: Mock()), patch.object(PAD["Bridge"], "open_ctl"):
            self.bridge = PAD["Bridge"]()
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.mode = Path(tmp.name) / "mode"
        patcher = patch.dict(PAD["Bridge"].__init__.__globals__, MODE_FILE=self.mode)
        patcher.start()
        self.addCleanup(patcher.stop)

    def switch(self, mode):
        self.mode.write_text(mode)
        self.bridge.mode_checked = 0
        self.assertEqual(self.bridge.current_mode(), mode)

    def test_gamepad(self):
        b = self.bridge
        b.button(PAD["KEY_LEFT"], True)
        self.assertIn(PAD["KEY_LEFT"], b.held)
        self.switch("gamepad")
        self.assertEqual(b.held, {})
        b.remote.send.reset_mock()
        b.button(PAD["KEY_ENTER"], True)
        b.remote.send.assert_not_called()
        b.button(PAD["KEY_HOMEPAGE"], True)
        b.button(PAD["KEY_HOMEPAGE"], False)
        self.assertEqual(b.remote.send.call_count, 2)

    def test_pointer(self):
        self.switch("pointer")
        b = self.bridge
        b.button(PAD["KEY_ENTER"], True, PAD["BTN_SOUTH"])
        self.assertTrue(b.pointer_down)
        self.switch("remote")
        self.assertFalse(b.pointer_down)
        b.pointer.send.assert_called_with((PAD["EV_KEY"], PAD["BTN_LEFT"], 0))

    def test_repeat(self):
        b = self.bridge
        b.press(PAD["KEY_RIGHT"])
        b.press(PAD["KEY_RIGHT"])
        self.assertEqual(b.remote.send.call_count, 1)
        b.held[PAD["KEY_RIGHT"]] = 0
        b.tick()
        b.remote.send.assert_called_with((PAD["EV_KEY"], PAD["KEY_RIGHT"], 2))
        self.assertEqual(PAD["BUTTONS"][PAD["BTN_WEST"]], 164)


if __name__ == "__main__":
    unittest.main(verbosity=2)
