-- Gear/Suspension per-frame CSV export for DCS Export.lua
--
-- Usage (Saved Games Export.lua):
--   dofile(lfs.writedir() .. "Scripts/Export/gear-suspension-csv/gear-suspension-csv.lua")
--
-- Output:
--   Saved Games/DCS/Logs/gear_suspension_export.csv

local GearCsvExport = {
    file = nil,
    filePath = nil,
}

local function num(v)
    if type(v) == "number" then
        return string.format("%.6f", v)
    end
    return ""
end

local function val(v)
    if v == nil then
        return ""
    end
    if type(v) == "boolean" then
        return v and "1" or "0"
    end
    if type(v) == "number" then
        return num(v)
    end
    return tostring(v)
end

function GearCsvExport:LuaExportStart()
    local dir = lfs.writedir() .. "Logs/"
    lfs.mkdir(dir)

    self.filePath = dir .. "gear_suspension_export.csv"
    self.file = io.open(self.filePath, "w")
    if not self.file then
        return
    end

    self.file:write("model_time,mission_time,gear_status,gear_value,gear_rod_left,gear_rod_right,gear_rod_nose,wheelbrake_status,wheelbrake_value,agl,vertical_velocity,vertical_acceleration\n")
    self.file:flush()
end

function GearCsvExport:LuaExportAfterNextFrame()
    if not self.file then
        return
    end

    local mech = LoGetMechInfo and LoGetMechInfo() or nil
    local gear = mech and mech.gear or nil
    local main = gear and gear.main or nil
    local wheelbrakes = mech and mech.wheelbrakes or nil
    local acceleration = LoGetAccelerationUnits and LoGetAccelerationUnits() or nil

    local row = table.concat({
        val(LoGetModelTime and LoGetModelTime() or nil),
        val(LoGetMissionStartTime and (LoGetModelTime() + LoGetMissionStartTime()) or nil),
        val(gear and gear.status or nil),
        val(gear and gear.value or nil),
        val(main and main.left and main.left.rod or nil),
        val(main and main.right and main.right.rod or nil),
        val(gear and gear.nose and gear.nose.rod or nil),
        val(wheelbrakes and wheelbrakes.status or nil),
        val(wheelbrakes and wheelbrakes.value or nil),
        val(LoGetAltitudeAboveGroundLevel and LoGetAltitudeAboveGroundLevel() or nil),
        val(LoGetVerticalVelocity and LoGetVerticalVelocity() or nil),
        val(acceleration and acceleration.y or nil),
    }, ",")

    self.file:write(row .. "\n")
end

function GearCsvExport:LuaExportStop()
    if self.file then
        self.file:flush()
        self.file:close()
        self.file = nil
    end
end

local callbacks = {
    "LuaExportStart",
    "LuaExportAfterNextFrame",
    "LuaExportStop",
}

for _, callback in ipairs(callbacks) do
    local originalCallback = _G[callback]
    _G[callback] = function(...)
        if originalCallback then
            originalCallback(...)
        end
        if GearCsvExport[callback] then
            GearCsvExport[callback](GearCsvExport, ...)
        end
    end
end
