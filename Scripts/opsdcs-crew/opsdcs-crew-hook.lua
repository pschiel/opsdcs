-- opsdcs-crew - Virtual Crew (hook)
--
-- Auto-injects mission script into running missions. GUI hook environment: load it from
-- Saved Games/DCS/Scripts/Hooks/, never from a mission trigger.
--
-- Development: load it from a hook loader with the repository as basedir (DCS restart after changes to this file;
-- the mission script and aircraft files reload with the mission):
--   _G.OpsdcsCrewBasedir = "E:/path/to/opsdcs/Scripts/opsdcs-crew/"
--   dofile(OpsdcsCrewBasedir .. "opsdcs-crew-hook.lua")

--- basedir, where mission scripts are located (can be customized in dev loader).
--- must have trailing slash.

--- Default: "Scripts/opsdcs-crew/" in DCS user directory
OpsdcsCrewBasedir = rawget(_G, "OpsdcsCrewBasedir") or (lfs.writedir():gsub("\\", "/") .. "Scripts/opsdcs-crew/")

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
