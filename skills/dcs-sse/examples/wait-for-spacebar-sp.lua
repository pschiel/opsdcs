-- SP only: use the internal Mission Editor wait-for-user mechanism.

local continueFlag = "SSE_EXAMPLE_CONTINUE"
local backFlag = "SSE_EXAMPLE_BACK"

-- Arm DCS's built-in Space/Backspace listener in the internal mission state.
local startWaitCode = "a_clear_flag(%q);a_clear_flag(%q);c_start_wait_for_user(%q,%q)"
local _, success = net.dostring_in("mission", string.format(startWaitCode, continueFlag, backFlag, continueFlag, backFlag))
if not success then
    trigger.action.outText("Could not start wait-for-user", 5)
    return
end
trigger.action.outText("Press SPACE to continue or BACKSPACE to go back", 10)

-- Poll the listener flags from SSE until either key is pressed.
local checkFlagsCode = "return (c_flag_is_true(%q) and '1' or '0')..(c_flag_is_true(%q) and '1' or '0')"
local function poll(_, time)
    local keys, ok = net.dostring_in("mission", string.format(checkFlagsCode, continueFlag, backFlag))
    if not ok then return nil end
    if keys == "10" or keys == "01" then
        net.dostring_in("mission", "c_stop_wait_for_user()")
        trigger.action.outText(keys == "10" and "SPACE pressed" or "BACKSPACE pressed", 5)
        return nil
    end
    return time + 0.2
end

timer.scheduleFunction(poll, nil, timer.getTime() + 0.2)
