-- Camera recorder for camcontrol (GUI hook state). Records every frame: model time, real time,
-- camera world pose, FOV and the pose of a reference object (heading/pitch/bank) as CSV for
-- tools/smooth_path.py. Reference: a unit name, or "self" / nil for the own aircraft.
CamRecord = CamRecord or {}
local R = CamRecord

local function refObject()
    if R.unit == nil or R.unit == "self" then return Export.LoGetSelfData() end
    return Export.LoGetObjectById(R.id)
end

function R.start(unit)
    R.unit, R.rows, R.id = unit, {}, nil
    if unit and unit ~= "self" then
        for id, o in pairs(Export.LoGetWorldObjects() or {}) do
            if o.UnitName == unit or o.Name == unit then R.id = id end
        end
        if not R.id then return "object " .. unit .. " not found" end
    end
    R.on = true
    return "recording " .. tostring(unit or "self")
end

function R.frame()
    if not R.on then return end
    local c, o = Export.LoGetCameraPosition(), refObject()
    if not c or not o then return end
    R.rows[#R.rows + 1] = string.format("%.4f,%.4f,%.3f,%.3f,%.3f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.3f,%.3f,%.3f,%.6f,%.6f,%.6f,%.2f",
        DCS.getModelTime(), DCS.getRealTime(), c.p.x, c.p.y, c.p.z, c.x.x, c.x.y, c.x.z, c.y.x, c.y.y, c.y.z,
        c.z.x, c.z.y, c.z.z, o.Position.x, o.Position.y, o.Position.z, o.Heading, o.Pitch, o.Bank, DCS.getCurrentFOV())
end

function R.save(path)
    R.on = false
    local f = assert(io.open(path, "w"))
    f:write("t,rt,cpx,cpy,cpz,cxx,cxy,cxz,cyx,cyy,cyz,czx,czy,czz,apx,apy,apz,hdg,pitch,bank,fov\n")
    f:write(table.concat(R.rows or {}, "\n"), "\n")
    f:close()
    return #(R.rows or {})
end

return CamRecord
