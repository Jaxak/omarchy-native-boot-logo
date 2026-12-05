-- Leave Omarchy's startup list and the process-wide PATH intact. Adapt only
-- the stock shell launch from this user's autostart module.
local stock = (os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/autostart.lua"
local startup = setmetatable({
  exec_cmd = function(command, ...)
    if command == "omarchy-launch-shell" then
      command = "exec /usr/share/omarchy-native-boot-logo/session/launch-shell"
    end
    return hl.exec_cmd(command, ...)
  end,
}, { __index = hl })
assert(loadfile(stock, "t", setmetatable({ hl = startup }, { __index = _G })))()
