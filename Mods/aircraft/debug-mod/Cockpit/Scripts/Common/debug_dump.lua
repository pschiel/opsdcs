-- dump(prefix, var, depth) prints var to dcs.log (Debug Mod diagnostic only). A shallow dump is the default; deeper
-- dumps include table values and metatables. Each call has its own cycle guard and a bounded maximum depth.
--   local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
local function dump(prefix, var, depth)
    local max_depth = math.min(math.max(depth or 1, 0), 5)
    local label = "[debug-mod][" .. prefix .. "] "
    local seen = {}

    local function visit(path, value, level)
        local kind = type(value)
        local rendered = "<" .. kind .. ">"
        if kind == "string" or kind == "number" or kind == "boolean" or kind == "nil" then
            rendered = tostring(value)
        end
        print(label .. path .. " = " .. rendered)

        if level >= max_depth or (kind ~= "table" and kind ~= "userdata") then
            return
        end
        if seen[value] then
            return
        end
        seen[value] = true

        if kind == "table" then
            for key, item in pairs(value) do
                visit(path .. "." .. tostring(key), item, level + 1)
            end
        end
        if type(getmetatable) == "function" then
            local mt = getmetatable(value)
            if mt ~= nil then
                visit(path .. ".metatable", mt, level + 1)
            end
        end
    end

    print(label .. "BEGIN")
    visit("root", var, 0)
    print(label .. "END")
end

return dump
