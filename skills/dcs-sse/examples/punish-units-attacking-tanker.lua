-- Explode any unit that hits the tanker group.
local tankerGroupName = "tankergroup"

local handler = {}
function handler:onEvent(e)
    if e.id ~= world.event.S_EVENT_HIT or not e.initiator or not e.target then return end
    if Object.getCategory(e.initiator) ~= Object.Category.UNIT then return end
    if Object.getCategory(e.target) ~= Object.Category.UNIT then return end

    local targetGroup = e.target:getGroup()
    if targetGroup and targetGroup:getName() == tankerGroupName then
        trigger.action.explosion(e.initiator:getPoint(), 1)
    end
end
world.addEventHandler(handler)
