local OldLuaExportAfterNextFrame = LuaExportAfterNextFrame
function LuaExportAfterNextFrame()
    local file, err = io.open(lfs.writedir() .. "output.txt", "w+")
    if err then return err end
    file:write(string.format("TAS: %.2f", LoGetTrueAirSpeed()))
    file:close()
    if OldLuaExportAfterNextFrame then OldLuaExportAfterNextFrame() end
end
