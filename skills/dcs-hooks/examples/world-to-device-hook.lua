-- Once per second while a mission runs, write the player aircraft's Export.LoGetSelfData() and its
-- me_db.unit_by_type entry as JSON strings into the cockpit parameters LO_SELF_DATA and AIRCRAFT_DATA
-- (net.dostring_in("export", ...) with get_param_handle(...):set). A cockpit device reads them with
-- get_param_handle("LO_SELF_DATA"):get(). Copy into Saved Games/DCS/Scripts/Hooks/ and restart DCS.

local dt = 1.0 -- every sec
local lastTime = 0
local running = false

local function setParameters()
    local selfData = Export.LoGetSelfData()
    if not selfData then return end -- not in an aircraft (menus, spectator)
    local selfDataJson = net.lua2json(selfData) or "{}"
    net.dostring_in("export", ("get_param_handle(\"LO_SELF_DATA\"):set(%s)"):format(string.format("%q", selfDataJson)))

    local aircraftData = me_db.unit_by_type[selfData.Name]
    local aircraftDataJson = net.lua2json(aircraftData) or "{}"
    net.dostring_in("export", ("get_param_handle(\"AIRCRAFT_DATA\"):set(%s)"):format(string.format("%q", aircraftDataJson)))
end

local function onSimulationFrame()
    if not running then return end
	local realTime = DCS.getRealTime()
	if realTime >= lastTime + dt then
        setParameters()
        lastTime = realTime;
	end
end

DCS.setUserCallbacks({
    onMissionLoadEnd = function() running = true end,
    onSimulationStop = function() running = false end,
    onSimulationFrame = onSimulationFrame,
})
