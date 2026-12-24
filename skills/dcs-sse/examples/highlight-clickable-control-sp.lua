-- SP only: highlight the F-16 MASTER ARM switch for five seconds.
-- Element names come from the aircraft's clickabledata.lua.

local elementName = "PTR-CLCP-TMB-MASTER-105"
local highlightId = 90

net.dostring_in("mission", string.format("a_cockpit_highlight(%d,%q,0,'')", highlightId, elementName))
trigger.action.outText("Highlighting F-16 MASTER ARM for five seconds", 5)

timer.scheduleFunction(function()
    net.dostring_in("mission", string.format("a_cockpit_remove_highlight(%d)", highlightId))
end, nil, timer.getTime() + 5)
