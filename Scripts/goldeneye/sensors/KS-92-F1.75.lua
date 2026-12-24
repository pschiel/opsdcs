Goldeneye.sensors["KS-92-F1.75"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 65.3,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 65.3,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1,            -- m, minimum slant range
    maxDistance = 5000,         -- m, maximum slant range
    frameCount = 500,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "RF-5A nose: KS-92 70 mm frame camera with 1.75 in wide-angle lens (65°), low-level side obliques",
    details = "The KS-92 (see KS-92.lua) with the 1.75 in (44.5 mm) lens cone for wide low-level coverage.",
    carriers = {
        "RF-5A nose",
    },
    operation = "As the KS-92.",
    output = "70 mm film, about 500 frames per camera.",
    notes = "FOV: 1.75 in on 57 mm frames (calc). frameCount from the 100 ft magazine. Ranges and interval not sourced.",
    sources = {
        "https://www.joebaugher.com/usaf_fighters/f5_4.html",
    },
}
