-- File-based relay into the GUI Lua state (the state behind opsdcs-api env "gui").
-- Install once per DCS start, before connecting to a server (reinstalling replaces the running relay):
--   python dcs_control.py lua --env gui --file gui-state-relay.lua [--port <api port>]
-- Every 3 GUI frames it runs Saved Games/<profile>/Temp/opsdcs-gui-cmd.lua in the gui state, deletes it,
-- and writes {ok, value, error} as JSON to opsdcs-gui-res.json. It keeps running on a connected
-- multiplayer client, where net.dostring_in is blocked. Sender: ../scripts/gui_relay_cmd.py.
local UpdateManager = require("UpdateManager")
if OPSDCS_GUI_RELAY then UpdateManager.delete(OPSDCS_GUI_RELAY) end
local dir = lfs.writedir() .. "Temp/"
lfs.mkdir(dir)
local cmd, res = dir .. "opsdcs-gui-cmd.lua", dir .. "opsdcs-gui-res.json"
local n = 0
OPSDCS_GUI_RELAY = function()
    n = n + 1
    if n % 3 ~= 0 then return false end
    local f = io.open(cmd, "r")
    if not f then return false end
    local code = f:read("*a")
    f:close()
    os.remove(cmd)
    local out
    local fn, err = loadstring(code)
    if not fn then
        out = { ok = false, error = tostring(err) }
    else
        local ok, value = pcall(fn)
        out = { ok = ok, value = ok and value or nil, error = (not ok) and tostring(value) or nil }
    end
    local okj, json = pcall(net.lua2json, out)
    local w = io.open(res, "w")
    if w then -- result file not writable: drop this result instead of erroring every frame
        w:write(okj and json or ('{"ok":false,"error":"result not JSON-encodable"}'))
        w:close()
    end
    return false
end
UpdateManager.add(OPSDCS_GUI_RELAY)
return "installed: " .. cmd
