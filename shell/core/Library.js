.pragma library

// Keep catalog IDs stable so pinning an app never copies its executable.
function pins(ids, catalog, desktop) {
  var seen = Object.create(null), out = []
  for (var id of ids) {
    var app = catalog[id] || desktop[id]
    if (app && app.id === id && !seen[id]) { out.push(app); seen[id] = true }
  }
  return out
}

function entry(e, id) {
  var args = Array.from(e.command || [])
  var cmd = (args[0] || "").split("/").pop()
  if (!cmd || cmd === "omarchy-tv") return null
  var app = { id: id, name: e.name, type: "desktop", exec: args, icon: e.icon,
              blurb: e.comment || e.genericName || "", scale: 1.5, input: "pointer" }
  // Omarchy's web launchers can hand off to an already running desktop
  // browser. Route these entries through the TV's own persistent profiles.
  if (cmd === "omarchy-launch-webapp" && /^https?:\/\//i.test(args[1])) {
    app.type = "web"
    app.url = args[1]
    delete app.exec
  } else if (/^(omarchy-launch-browser|chromium|brave(-origin|-browser)?|google-chrome(-stable)?)$/.test(cmd) && args.length === 1) {
    app.type = "web"
    app.url = "chrome://newtab/"
    app.kiosk = false
    if (cmd !== "omarchy-launch-browser") app.browser = cmd
    delete app.exec
  } else if (cmd === "omarchy-launch-terminal" || cmd === "foot") {
    app.exec = ["foot", "-o", "font=monospace:size=20"]
    app.input = "remote"
    delete app.scale
  } else if (["moonlight", "retroarch", "steam"].indexOf(cmd) >= 0) {
    app.input = "gamepad"
    if (cmd === "steam") app.type = "steam"
  }
  return app
}

function search(apps, desktop, query) {
  var q = query.toLowerCase().trim().split(/\s+/)
  var seen = Object.create(null)
  var matches = [[], [], [], []]
  for (var a of apps.concat(desktop)) {
    var name = a.name.toLowerCase()
    if (seen[name]) continue
    var full = name + " " + (a.blurb || "").toLowerCase()
    if (!q.every(function(w) { return full.indexOf(w) >= 0 })) continue
    seen[name] = true
    var rank = name === q.join(" ") ? 0 : name.startsWith(q[0]) ? 1 : name.includes(q[0]) ? 2 : 3
    matches[rank].push(a)
  }
  return [].concat.apply([], matches)
}

function matchesPlayer(bus, pids) {
  // e.g. org.mpris.MediaPlayer2.chromium.instance1234. Never take a
  // substring match (123 vs 1234), or all mpv players on the desktop.
  var parts = String(bus).split(".")
  return parts.some(function(s) { return pids.indexOf(s.replace(/^(?:instance|pid)[_-]?/i, "")) !== -1 })
}
