-- Generic debug output for DCS world events.
-- Use in trusted mission scripting/SSE while discovering which events fire and what
-- initiator/group data is present. Remove or gate it after debugging.
local messageDuration = 10

allEventsHandler = allEventsHandler or {
    eventNamesById = nil,
}

function allEventsHandler:onEvent(event)
    if not event or not event.id then return end

    -- Build the reverse event-name lookup once, on the first observed event.
    if self.eventNamesById == nil then
        self.eventNamesById = {}
        for key, value in pairs(world.event) do
            self.eventNamesById[value] = key
        end
    end

    local eventName = self.eventNamesById[event.id] or event.id
    local initiator = event.initiator
    if not initiator then
        local message = string.format("Event: %s, no initiator", tostring(eventName))
        env.info("[all-events] " .. message)
        trigger.action.outText(message, messageDuration)
        return
    end

    local unitName = initiator.getName and initiator:getName() or "n/a"
    local group = initiator.getGroup and initiator:getGroup() or nil
    local groupId = group and group:getID() or nil
    local groupName = group and group:getName() or "n/a"

    local message = string.format(
        "Event: %s, initiator: %s, group: %s (ID: %s)",
        tostring(eventName),
        tostring(unitName),
        tostring(groupName),
        tostring(groupId)
    )
    env.info("[all-events] " .. message)
    trigger.action.outText(message, messageDuration)
end

world.addEventHandler(allEventsHandler)
