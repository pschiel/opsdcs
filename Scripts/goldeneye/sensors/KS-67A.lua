Goldeneye.sensors["KS-67A"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 41,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 50,           -- m, minimum slant range
    maxDistance = 1500,         -- m, maximum slant range
    frameCount = 450,           -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "KS-67A 70 mm camera, three in the RF-104G nose bay: vertical plus left and right oblique",
    details = "70 mm film frame camera; three in the bulge behind the RF-104G nose gear doors (vertical and side obliques).",
    carriers = {
        "RF-104G (internal fit on most aircraft; Dutch aircraft carried theirs in a ventral pack)",
    },
    operation = "Not found.",
    output = "70 mm film.",
    notes = "Lens, frame rate and magazine not found: FOV assumes a 3 in lens on 57 mm frames (calc 41); ranges, frameCount and interval as the TA-7M (estimates).",
    sources = {
        "aircraftinformation.info/JB_AIF/usaf_fighters/f104_14.html",
    },
}
