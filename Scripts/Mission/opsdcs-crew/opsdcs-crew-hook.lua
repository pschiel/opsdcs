-- opsdcs-crew - Virtual Crew (hook)
--
-- Auto-injects mission script into running missions.

--- basedir, where mission scripts are located (can be customized in dev loader).
--- must have trailing slash.

--- Default: "Scripts/opsdcs-crew/" in DCS user directory
OpsdcsCrewBasedir = OpsdcsCrewBasedir or (lfs.writedir():gsub("\\", "/") .. "Scripts/opsdcs-crew/")

--- options
OpsdcsCrewHook = {
    --- mission name patterns for auto-injection
    --- see http://lua-users.org/wiki/PatternsTutorial
    autoInjectMissionPatterns = {
        ".*",
    }
}

--- mission load end callback, injects script into mission
function OpsdcsCrewHook:onMissionLoadEnd()
    local missionName = DCS.getMissionName()
    log.info("[opsdcs-crew] onMissionLoadEnd: " .. missionName)
    for _, pattern in ipairs(self.autoInjectMissionPatterns) do
        if missionName and string.match(missionName, pattern) then
            self:injectScript()
            break
        end
    end
end

--- inject script into SSE via mission env and a_do_script
function OpsdcsCrewHook:injectScript()
    log.info("[opsdcs-crew] Injecting opsdcs-crew-mission.lua into mission")
    local code = "a_do_script('"
        .. "OpsdcsCrewBasedir=[[" .. OpsdcsCrewBasedir .. "]];"
        .. "dofile(OpsdcsCrewBasedir..[[opsdcs-crew-mission.lua]])"
        .. "')"
    net.dostring_in("mission", code)
end

------------------------------------------------------------------------------

DCS.setUserCallbacks({
    onMissionLoadEnd = function() OpsdcsCrewHook:onMissionLoadEnd() end,
})

log.info("[opsdcs-crew] loaded, basedir: " .. OpsdcsCrewBasedir)
