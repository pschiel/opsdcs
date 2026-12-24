-- Load in SSE to set the configured user flag whenever the named unit is hit.

local targetUnitName = "Aerial-1-1"
local flagName = "aerial_1_1_hit"
local flagValue = 1

-- Remove the prior handler when reloading this script to prevent duplicate callbacks.
UserFlagOnHit = UserFlagOnHit or {}
if UserFlagOnHit.handler then
    world.removeEventHandler(UserFlagOnHit.handler)
end

local handler = {}

function handler:onEvent(event)
    if not event or event.id ~= world.event.S_EVENT_HIT then return end
    if not event.target or not event.target:isExist() then return end
    if event.target:getName() == targetUnitName then
        trigger.action.setUserFlag(flagName, flagValue)
    end
end

UserFlagOnHit.handler = handler
world.addEventHandler(handler)
