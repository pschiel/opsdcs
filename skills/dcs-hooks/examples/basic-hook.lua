-- Minimal hook that remembers the mission name and greets connecting players.
local myData = {
    currentMissionName = ""
}

local exampleHook = {}

function exampleHook.onPlayerConnect(playerId)
    local playerName = net.get_player_info(playerId, "name")
    local message = "hello " .. playerName .. " current mission: " .. myData.currentMissionName
    net.send_chat_to(message, playerId)
end

function exampleHook.onMissionLoadBegin()
    myData.currentMissionName = DCS.getMissionName()
end

DCS.setUserCallbacks(exampleHook)
