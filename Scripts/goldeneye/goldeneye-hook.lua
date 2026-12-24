-- Goldeneye Hook

GoldeneyeBasedir = rawget(_G, "GoldeneyeBasedir") or (lfs.writedir():gsub("\\", "/") .. "Scripts/goldeneye/")

GoldeneyeHook = {
    logging = true,
    autoInjectMissionPatterns = {
        -- see http://lua-users.org/wiki/PatternsTutorial
        ".*",
    }
}

-- log helper
function GoldeneyeHook:log(message)
    if self.logging then log.info("[Goldeneye] " .. message) end
end

-- mission loaded
function GoldeneyeHook:onMissionLoadEnd()
    local missionName = DCS.getMissionName()
    self:log("onMissionLoadEnd: " .. missionName)
    for _, pattern in ipairs(self.autoInjectMissionPatterns) do
        if string.match(missionName, pattern) then
            self:log("Injecting script into mission: " .. missionName)
            self:injectScript()
            break
        end
    end
end

-- inject mission script
function GoldeneyeHook:injectScript()
    local code = 'a_do_script("'
        .. 'GoldeneyeBasedir=[[' .. GoldeneyeBasedir .. ']];'
        .. 'dofile(GoldeneyeBasedir..[[goldeneye-mission.lua]])'
        .. '")'
    net.dostring_in('mission', code)
end

------------------------------------------------------------------------------

DCS.setUserCallbacks({
    onMissionLoadEnd = function() GoldeneyeHook:onMissionLoadEnd() end,
})

GoldeneyeHook:log("loaded, basedir: " .. GoldeneyeBasedir)
