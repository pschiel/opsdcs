-- Ground-unit animation telemetry in the Mission Scripting Environment (SSE).
-- Load once per mission, after the unit exists (or up to 30 s before it spawns):
--   GroundAnimationCsvConfig = { unitName = "Ground-1-1", sampleInterval = 0.01, maxSeconds = 180 }
--   dofile("<absolute path>/skills/dcs-sse/examples/log-ground-unit-animation-csv.lua")
-- Output: lfs.writedir() .. "Logs/ground-animation-Ground-1-1.csv"
-- The unit name is sanitized for the filename. A new run replaces that CSV.
-- Stop early from SSE: GroundAnimationCsvLogger:stop("manual stop")
-- Requires io.open and lfs.writedir in SSE; stock MissionScripting.lua sanitizes them.
-- The timer samples on simulation updates, not on every rendered video frame.

local prefix = "ground-animation-csv: "
local config = rawget(_G, "GroundAnimationCsvConfig") or {}
local unitName = config.unitName or "Ground-1-1"
local interval = tonumber(config.sampleInterval) or 0.01
local maxSeconds = tonumber(config.maxSeconds) or 180
local firstArg = tonumber(config.firstArg) or 0
local lastArg = tonumber(config.lastArg) or 23

if type(unitName) ~= "string" or unitName == "" or interval < 0.01 or maxSeconds <= 0
    or firstArg % 1 ~= 0 or lastArg % 1 ~= 0 or firstArg < 0 or lastArg > 255 or lastArg < firstArg then
    env.error(prefix .. "invalid config: unitName, sampleInterval, maxSeconds, firstArg or lastArg")
    return
end
if type(lfs) ~= "table" or type(lfs.writedir) ~= "function"
    or type(io) ~= "table" or type(io.open) ~= "function" then
    env.error(prefix .. "separate CSV requires io.open and lfs.writedir in the mission environment")
    return
end

if _G.GroundAnimationCsvLogger then
    _G.GroundAnimationCsvLogger:stop("reloaded")
end

local dir = lfs.writedir() .. "Logs/"
if type(lfs.attributes) == "function" and lfs.attributes(dir, "mode") ~= "directory" then
    if type(lfs.mkdir) ~= "function" or not lfs.mkdir(dir) then
        env.error(prefix .. "could not create " .. dir)
        return
    end
end
local safeName = unitName:gsub("[^%w_-]", "_")
local path = dir .. "ground-animation-" .. safeName .. ".csv"
local file, openError = io.open(path, "w")
if not file then
    env.error(prefix .. "could not open " .. path .. ": " .. tostring(openError))
    return
end

local columns = {
    "sample", "model_time_s", "delta_time_s", "unit_name", "unit_type", "motion",
    "x_m", "y_m", "z_m", "terrain_y_m", "agl_m",
    "vx_m_s", "vy_m_s", "vz_m_s", "ground_speed_m_s", "ground_speed_km_h",
}
for arg = firstArg, lastArg do
    columns[#columns + 1] = "arg_" .. arg
end
local ok, writeError = pcall(file.write, file, table.concat(columns, ",") .. "\n")
if not ok then
    file:close()
    env.error(prefix .. "could not write header: " .. tostring(writeError))
    return
end

local logger = {
    file = file,
    path = path,
    running = true,
    count = 0,
    timerId = nil,
    startedAt = timer.getTime(),
    previousTime = nil,
    seenUnit = false,
}
_G.GroundAnimationCsvLogger = logger

function logger:stop(reason)
    if not self.running then return end
    self.running = false
    if self.timerId then
        timer.removeFunction(self.timerId)
        self.timerId = nil
    end
    local closed, closeError = pcall(function()
        self.file:flush()
        self.file:close()
    end)
    if not closed then
        env.error(prefix .. "close failed: " .. tostring(closeError))
    end
    env.info(prefix .. "stopped (" .. tostring(reason or "done") .. "), " .. self.count .. " samples: " .. self.path)
end

local function number(value)
    if type(value) == "number" then return string.format("%.6f", value) end
    return ""
end

local function csvText(value)
    return '"' .. tostring(value):gsub('"', '""') .. '"'
end

local function makeRow(unit, modelTime)
    local point = unit:getPoint()
    local velocity = unit:getVelocity()
    local terrain = land.getHeight({ x = point.x, y = point.z })
    local speed = math.sqrt(velocity.x * velocity.x + velocity.z * velocity.z)
    local args = {}
    for arg = firstArg, lastArg do
        args[arg] = unit:getDrawArgumentValue(arg)
    end

    -- Labels use the infantry walk/run channels; raw argument columns remain authoritative.
    local motion = "idle"
    if (args[6] or 0) > 0.001 or (args[7] or 0) > 0.001 then
        motion = "run"
    elseif (args[5] or 0) >= 0.213 then
        motion = "walk_to_run"
    elseif (args[5] or 0) > 0.001 then
        motion = "walk"
    end

    local row = {
        tostring(logger.count + 1), number(modelTime),
        logger.previousTime and number(modelTime - logger.previousTime) or "",
        csvText(unitName), csvText(unit:getTypeName()), motion,
        number(point.x), number(point.y), number(point.z), number(terrain), number(point.y - terrain),
        number(velocity.x), number(velocity.y), number(velocity.z), number(speed), number(speed * 3.6),
    }
    for arg = firstArg, lastArg do
        row[#row + 1] = number(args[arg])
    end
    return table.concat(row, ",") .. "\n"
end

local function sample(_, scheduledTime)
    if not logger.running then return end
    local now = timer.getTime()
    if now - logger.startedAt >= maxSeconds then
        logger:stop("duration reached")
        return
    end

    local unit = Unit.getByName(unitName)
    if not unit or not unit:isExist() then
        if logger.seenUnit or now - logger.startedAt >= 30 then
            logger:stop("unit unavailable")
            return
        end
        return scheduledTime + interval
    end
    if unit:getCategoryEx() ~= Unit.Category.GROUND_UNIT then
        logger:stop("unit is not a ground unit")
        return
    end
    logger.seenUnit = true

    local sampled, row = pcall(makeRow, unit, now)
    if not sampled then
        env.error(prefix .. "sample failed: " .. tostring(row))
        logger:stop("sample error")
        return
    end
    local written, errorText = pcall(file.write, file, row)
    if not written then
        env.error(prefix .. "write failed: " .. tostring(errorText))
        logger:stop("write error")
        return
    end
    logger.count = logger.count + 1
    logger.previousTime = now
    if logger.count % 50 == 0 then
        local flushed, flushError = pcall(file.flush, file)
        if not flushed then
            env.error(prefix .. "flush failed: " .. tostring(flushError))
            logger:stop("flush error")
            return
        end
    end
    return scheduledTime + interval
end

logger.timerId = timer.scheduleFunction(sample, nil, logger.startedAt + interval)
env.info(prefix .. "sampling " .. unitName .. " every " .. interval .. " model seconds to " .. path)
