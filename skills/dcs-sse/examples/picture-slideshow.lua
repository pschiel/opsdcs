-- Load in SSE to show pictures from the mission archive in sequence through the internal a_out_picture action, then set a flag.
-- Add these files to the mission archive before running the script.
local pictures = {
    "images/picture1.jpg",
    "images/picture2.jpg",
    "images/picture3.jpg",
}
local secondsPerPicture = 5
local completionFlag = "slideshow_done"
local currentPicture = 1

local function showNextPicture(_, time)
    if currentPicture > #pictures then
        net.dostring_in("mission", "a_out_picture_stop()")
        trigger.action.setUserFlag(completionFlag, true)
        return
    end

    -- Build and execute the internal mission action used to display each picture.
    local code = string.format(
        "a_out_picture(%q, %s, false, 0, %q, %q, 100, %q, 255)",
        pictures[currentPicture],
        tostring(secondsPerPicture),
        "1",
        "1",
        "1"
    )
    net.dostring_in("mission", code)
    currentPicture = currentPicture + 1
    return time + secondsPerPicture
end

timer.scheduleFunction(showNextPicture, nil, timer.getTime() + 0.1)
