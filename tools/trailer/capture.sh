#!/bin/bash
# Render the TV screens into RGBA layers. Use an isolated app list and home.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$(realpath -m "${1:?output directory}")
theme=${2:-tokyo-night}
cd "$root"
lab=$(mktemp -d)
trap 'rm -rf "$lab"' EXIT
export HOME="$lab/home" XDG_RUNTIME_DIR="$lab/run" XDG_CACHE_HOME="$lab/cache"
export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share" XDG_STATE_HOME="$HOME/.local/state"
export OMARCHY_TV_ROOT="$root" OMARCHY_TV_STATE="$lab/state" OMARCHY_TV_TEST=1
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QSG_RENDER_LOOP=basic NO_COLOR=1
export DBUS_SESSION_BUS_ADDRESS=unix:path="$lab/missing"
unset DISPLAY WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE OMARCHY_TV_CONFIG OMARCHY_TV_DEMO
mkdir -p "$XDG_RUNTIME_DIR" "$OMARCHY_TV_STATE" "$XDG_CONFIG_HOME/omarchy-tv" "$XDG_DATA_HOME/applications" "$HOME/Videos" "$lab/bin" "$out/$theme"
chmod 700 "$XDG_RUNTIME_DIR"
for exe in steam chromium moonlight mpv retroarch spotify cliamp; do ln -s /usr/bin/false "$lab/bin/$exe"; done
export PATH="$lab/bin:$PATH"
printf '{"sounds":"felt","tutorialDone":true,"zoom":1,"safe":0.04,"hidden":["kodi","jellyfin","jellyfin_mp"]}\n' > "$XDG_CONFIG_HOME/omarchy-tv/settings.json"
export TV_SHOTS="$out/$theme" FILM_THEME="$theme"
export OMARCHY_TV_THEME_DIR="/usr/share/omarchy/themes/$theme"
export OMARCHY_TV_THEME_GEN="$lab/generation"
touch "$OMARCHY_TV_THEME_GEN"
test -f "$OMARCHY_TV_THEME_DIR/colors.toml"
cp -r shell/{core,ui} "$lab/"
# Freeze the clock for continuity. Expose Orbit's animation playhead so the
# same turn can be sampled without render speed affecting game time.
sed -i 's/property date now: new Date()/property date now: new Date(2026, 11, 12, 20, 30)/;s/running: bar.live/running: false/' "$lab/ui/TopBar.qml"
sed -i '/id: game$/a\  property alias playhead: spin; property alias degrees: hand.rotation' "$lab/ui/OrbitScreen.qml"
sed -i 's/sleepAt = minutes ? Date.now()/sleepAt = minutes ? new Date(2026, 11, 12, 20, 30).getTime()/;s/if (Date.now() < root.sleepAt) return/if (root.sleepAt) return/' "$lab/core/Tv.qml"
sed -i 's/property date now: new Date()/property date now: new Date(2026, 11, 12, 20, 30)/;s/running: viewer.clock .*$/running: false/' "$lab/ui/WallpaperScreen.qml"
sed -i 's/duration: 75/duration: 0/' "$lab/ui/EchoScreen.qml"
# Reuse the actual offscreen test window and render its UI without the
# wallpaper. The film composites the original animated scenery at 60 fps.
sed -e '/    function testUi()/,$d' -e 's/    Backdrop { id: backdrop;.*/    Rectangle { id: matte; anchors.fill: parent; color: "black" }/' -e '/    property int videoFrames:/,/^    }/d' tests/Ui.qml >"$lab/shell.qml"
cat tools/trailer/tour.qml.inc >>"$lab/shell.qml"
timeout -k 2 240 qs -p "$lab" >"$out/$theme.log" 2>&1 || { tail -15 "$out/$theme.log"; exit 1; }
grep 'PASS' "$out/$theme.log"
! grep -E 'FAIL|WARN scene|ERROR scene' "$out/$theme.log"
