-- Mouse as a remote. The shell says what is in front and which gestures are
-- wanted (Settings › Mouse) by calling omarchy_tv_mouse{...}:
--
--   context "shell"  a TV screen: wheel moves, right click is Back
--           "app"    an app: untouched, unless gestures are on
--           "off"    hands off (mouse control off, games)
--
-- Every bind here is disabled until its context wants it, so a button nobody
-- asked for reaches the app exactly as before.

local root_shell = ... -- function(name) -> global shortcut dispatcher

local REAR_HOLD, MIDDLE_HOLD = 550, 1500 -- ms
local cfg = { context = "off" }
local binds = {}
local held = {} -- button -> { used = bool, timer, ctx }

local function run(name) hl.dispatch(root_shell(name)) end

local function tap(key, mods)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods or "", key = key, state = "down" }))
  hl.dispatch(hl.dsp.send_key_state({ mods = mods or "", key = key, state = "up" }))
end

local function enable(name, on)
  for _, b in ipairs(binds[name]) do b:set_enabled(on and true or false) end
end

-- The wheel is ours on TV screens, and in apps only while a button is held.
local function sync_wheel()
  local shell = cfg.context == "shell"
  local volume = held.right and cfg.volume
  local seek = held.front and cfg.seek and cfg.context == "app"
  enable("wheel", shell or volume or seek)
  enable("tilt", shell)
end

local function press(name, hold_ms, on_hold)
  local h = { ctx = cfg.context }
  held[name] = h
  if on_hold then
    h.timer = hl.timer(function()
      if held[name] == h and not h.used then h.used = true; on_hold() end
    end, { timeout = hold_ms, type = "oneshot" })
  end
  sync_wheel()
end

-- True when this was a plain short press, in the context it began in.
local function release(name)
  local h = held[name]
  held[name] = nil
  if h and h.timer then h.timer:set_enabled(false) end
  sync_wheel()
  return h ~= nil and not h.used and h.ctx == cfg.context
end

local function wheel(dir) -- 1 up, -1 down
  if held.right and cfg.volume then
    held.right.used = true
    run(dir > 0 and "volume-up" or "volume-down")
  elseif held.front and cfg.seek and cfg.context == "app" then
    held.front.used = true
    tap(dir > 0 and "Right" or "Left")
  elseif cfg.context == "shell" then
    tap(dir > 0 and "Up" or "Down")
  end
end

-- What a short press does. Not from inside the release itself: there Hyprland
-- is still handling the button, and drops clicks and shortcuts sent from it.
local function button(name, code, down, short)
  local function up()
    if release(name) then hl.timer(short, { timeout = 10, type = "oneshot" }) end
  end
  binds[name] = {
    hl.bind("mouse:" .. code, down),
    hl.bind("mouse:" .. code, up, { release = true }),
  }
end

button("right", 273, function() press("right") end, function()
  if cfg.context == "shell" then
    tap(cfg.right == "menu" and "Menu" or "Escape")
  else
    -- Held back to see whether the wheel would follow; it didn't.
    hl.dispatch(hl.dsp.send_shortcut({ mods = "", key = "mouse:273", window = "activewindow" }))
  end
end)

button("middle", 274, function()
  local hold = cfg.middle_hold
  press("middle", MIDDLE_HOLD, (hold == "sleep" or hold == "guide") and function()
    run(hold == "sleep" and "sleep" or "home")
  end or nil)
end, function()
  if cfg.middle == "playpause" then run("mouse-play") end
end)

button("rear", 275, function()
  press("rear", REAR_HOLD, cfg.context == "app" and function() run("close") end or nil)
end, function()
  if cfg.context == "app" and cfg.back == "browser" then tap("Left", "ALT") else tap("Escape") end
end)

button("front", 276, function() press("front") end, function()
  if cfg.front == "mute" then run("mute") elseif cfg.front == "guide" then run("home") end
end)

binds.wheel = {
  hl.bind("mouse_down", function() wheel(-1) end),
  hl.bind("mouse_up", function() wheel(1) end),
}
binds.tilt = {
  hl.bind("mouse_left", function() tap("Left") end),
  hl.bind("mouse_right", function() tap("Right") end),
}

-- A wheel notch per row; the default (300 ms) swallows most of them.
hl.config({ binds = { scroll_event_delay = 40 } })

local function apply()
  local shell, app = cfg.context == "shell", cfg.context == "app"
  local g = cfg.gestures and (shell or app)
  enable("right", shell or (g and cfg.volume))
  enable("rear", shell or (g and cfg.rear))
  enable("middle", g and (cfg.middle ~= "off" or cfg.middle_hold ~= "off"))
  enable("front", g and (cfg.front ~= "off" or cfg.seek))
  sync_wheel()
end

function omarchy_tv_mouse(next_cfg)
  if next_cfg.context ~= cfg.context then
    for _, h in pairs(held) do h.used = true end
  end
  cfg = next_cfg
  -- The wheel's volume and seek are gestures too.
  cfg.volume = cfg.volume and cfg.gestures
  cfg.seek = cfg.seek and cfg.gestures
  apply()
  return hl.dsp.no_op()
end

apply()
