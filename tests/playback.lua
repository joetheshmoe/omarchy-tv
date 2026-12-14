-- Real mpv command parser and playback, without a Wayland display or socket.
local commands = require("mp.utils").parse_json(os.getenv("TV_MPV_COMMANDS"))
local stages = {
  { "pause", "play-pause", "forward", "rewind", "audio", "sub", "next" },
  { "previous" },
  { "stop" },
}
local stage = 0
mp.register_event("file-loaded", function()
  stage = stage + 1
  for _, name in ipairs(stages[stage]) do
    local _, err = mp.command_native(commands[name])
    if err then
      print("FAIL", name, err)
      mp.commandv("quit", "1")
      return
    end
    print("OK " .. name)
  end
end)
