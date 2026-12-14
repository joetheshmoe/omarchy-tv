-- Exercise binding registration and mode transitions without starting a
-- compositor. No dispatches ever reach a real session.
local bindings, events = {}, {}
local mode = "default"
local function noop() end
local function dispatch(arg) return arg end
local function handle() return {set_enabled = noop} end
hl = {
  monitor = noop, config = function(config)
    if config.misc then
      assert(config.misc.layers_hog_keyboard_focus == nil, "deprecated misc key")
      assert(config.layers.layers_hog_keyboard_focus == true)
    end
  end, curve = noop, animation = noop,
  window_rule = noop, layer_rule = noop, dispatch = noop,
  dsp = setmetatable({ window = {fullscreen = dispatch, move = dispatch} },
                     {__index = function() return dispatch end}),
  bind = function(key, action)
    bindings[mode .. ":" .. key] = action
    return handle()
  end,
  on = function(event, callback) events[event] = callback end,
  define_submap = function(name, f) mode = name; f(); mode = "default" end,
  timer = handle,
}
assert(loadfile("hypr/hyprland.lua"))()
assert(events["window.open"] and events["hyprland.start"])
assert(bindings["default:SUPER + G"] == "omarchy-tv:guide")
for _, key in ipairs({"XF86Back", "BACKSPACE", "ESCAPE", "F20"}) do
  assert(bindings["tv-pointer:" .. key] == "omarchy-tv:pointer-keys", key)
end
assert(bindings["tv-pointer:SUPER + K"] == "omarchy-tv:keyboard")
assert(bindings["tv-pointer:XF86HomePage"] == "omarchy-tv:home")
for _, context in ipairs({"shell", "app", "off"}) do
  omarchy_tv_mouse({context=context, gestures=true, volume=true, seek=true})
end
print("PASS compositor registration and pointer escape bindings (mock Hyprland API)")
