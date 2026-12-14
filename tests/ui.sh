#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
lab=$(mktemp -d)
trap 'rm -rf "$lab"' EXIT
export HOME="$lab/home" XDG_RUNTIME_DIR="$lab/run" XDG_CACHE_HOME="$lab/cache"
export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share" XDG_STATE_HOME="$HOME/.local/state"
export OMARCHY_TV_ROOT="$root" OMARCHY_TV_STATE="$lab/state" OMARCHY_TV_TEST=1
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QSG_RENDER_LOOP=basic NO_COLOR=1
export DBUS_SESSION_BUS_ADDRESS=unix:path="$lab/missing"
unset DISPLAY WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE OMARCHY_TV_CONFIG OMARCHY_TV_DEMO
# Discovery fixture only. Never launch a real streaming client from the test.
mkdir "$lab/bin"
ln -s /usr/bin/false "$lab/bin/moonlight"
export PATH="$lab/bin:$PATH"
mkdir -p "$XDG_RUNTIME_DIR" "$OMARCHY_TV_STATE" "$XDG_CONFIG_HOME/omarchy-tv" "$XDG_DATA_HOME/applications" "$HOME/Videos"
chmod 700 "$XDG_RUNTIME_DIR"
touch "$HOME/Videos/"{01.mp4,02#clip.MKV,'03 & test.mp4',readme.txt}
cat >"$XDG_DATA_HOME/applications/fixture.desktop" <<DESKTOP
[Desktop Entry]
Name=Fixture
Type=Application
Exec=omarchy-launch-webapp https://example.org/
Icon=video-display
DESKTOP
printf '{"sounds":"off","tutorialDone":true,"zoom":%s,"safe":%s}\n' "${TV_ZOOM:-1}" "${TV_SAFE:-0.04}" > "$XDG_CONFIG_HOME/omarchy-tv/settings.json"
export OMARCHY_TV_THEME_DIR=${OMARCHY_TV_THEME_DIR:-/usr/share/omarchy/themes/catppuccin}
export OMARCHY_TV_BACKGROUND=${OMARCHY_TV_BACKGROUND:-$root/preview.png}
export OMARCHY_TV_THEME_GEN="$lab/generation"
touch "$OMARCHY_TV_THEME_GEN"
cp -r shell/{core,ui} "$lab/"
cp tests/Ui.qml "$lab/shell.qml"
timeout -k 1 55 qs -p "$lab" >"$lab/log" 2>&1 || { tail -25 "$lab/log"; exit 1; }
if [[ -n ${TV_SHOTS:-} ]]; then cp "$lab/log" "$TV_SHOTS/run.log"; fi
grep -E 'PASS|FAIL|@shell.qml|WARN scene|ERROR scene|caused by' "$lab/log" | head -30 || true
jq -e '.sounds == "off" and .lastSoundPack == "felt"' "$XDG_CONFIG_HOME/omarchy-tv/settings.json" >/dev/null
grep -q 'PASS' "$lab/log" && ! grep -Eq 'WARN scene|ERROR scene|FAIL' "$lab/log"
