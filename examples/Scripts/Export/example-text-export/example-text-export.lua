local OldLuaExportAfterNextFrame = LuaExportAfterNextFrame
function LuaExportAfterNextFrame()
    local file, err = io.open(lfs.writedir() .. "output.txt", "w+")
    if err then return err end
    file:write(string.format("IAS: %.2f\n", LoGetIndicatedAirSpeed()))
    file:write(string.format("TAS: %.2f\n", LoGetTrueAirSpeed()))
    file:write(string.format("Mach: %.2f\n", LoGetMachNumber()))
    file:write(string.format("AGL: %.2f\n", LoGetAltitudeAboveGroundLevel()))
    file:close()
    if OldLuaExportAfterNextFrame then OldLuaExportAfterNextFrame() end
end
