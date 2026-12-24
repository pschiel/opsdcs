-- Draw-argument diff scanner: lists the arguments a stimulus changes.
-- Export state: own aircraft exterior (LoGetAircraftDrawArgumentValue) and cockpit
-- (GetDevice(0):get_argument_value). SSE: set DrawArgDiffUnit = "<unit name>" first;
-- scans that unit's exterior through Unit.getDrawArgumentValue.
-- Load once per state, e.g. dcs_control.py lua --env export --file draw-arg-diff.lua
--   return DrawArgDiff.base()          -- store the baseline
--   return DrawArgDiff.diff()          -- {ext = {[arg] = {from, to}}, cpt = {...}}
--   return DrawArgDiff.diff(0.01, true) -- custom threshold, also rebase
-- Ranges: DrawArgDiff.ext_max (default 999), DrawArgDiff.cpt_max (default 2999).

DrawArgDiff = DrawArgDiff or { ext_max = 999, cpt_max = 2999 }
local D = DrawArgDiff

local function readers()
    local unitName = rawget(_G, "DrawArgDiffUnit")
    if unitName and Unit then
        local u = Unit.getByName(unitName)
        if not u then return nil, nil, "unit not found: " .. tostring(unitName) end
        return function(n) return u:getDrawArgumentValue(n) end, nil
    end
    local ext = LoGetAircraftDrawArgumentValue
    local cpt
    local panel = GetDevice and GetDevice(0)
    if panel then cpt = function(n) return panel:get_argument_value(n) end end
    return ext, cpt
end

local function snapshot()
    local ext, cpt, err = readers()
    if err then return nil, err end
    local s = { ext = {}, cpt = {} }
    if ext then for n = 0, D.ext_max do s.ext[n] = ext(n) or 0 end end
    if cpt then for n = 0, D.cpt_max do s.cpt[n] = cpt(n) or 0 end end
    return s
end

function D.base()
    local s, err = snapshot()
    if not s then return err end
    D.baseline = s
    return "baseline stored"
end

-- Keys are strings so the result serializes as a JSON object.
function D.diff(eps, rebase)
    eps = eps or 0.001
    if not D.baseline then return "no baseline; call DrawArgDiff.base()" end
    local s, err = snapshot()
    if not s then return err end
    local out = { ext = {}, cpt = {} }
    for _, kind in ipairs({ "ext", "cpt" }) do
        for n, v in pairs(s[kind]) do
            local b = D.baseline[kind][n] or 0
            if math.abs(v - b) > eps then out[kind][tostring(n)] = { b, v } end
        end
    end
    if rebase then D.baseline = s end
    return out
end

-- Non-zero values of the current snapshot.
function D.nonzero(eps)
    eps = eps or 0.001
    local s, err = snapshot()
    if not s then return err end
    local out = { ext = {}, cpt = {} }
    for _, kind in ipairs({ "ext", "cpt" }) do
        for n, v in pairs(s[kind]) do
            if math.abs(v) > eps then out[kind][tostring(n)] = v end
        end
    end
    return out
end

return "DrawArgDiff loaded"
