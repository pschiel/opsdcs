Goldeneye.sensors["AAS-18"] = {
    type = "IR",                -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 120,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 40,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 152,          -- m, minimum slant range
    maxDistance = 15240,        -- m, maximum slant range
    frameCount = 115,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "AN/AAS-18 IR line scanner, RF-4C belly aft of the nose gear, heat strip on film for night recce",
    details = "Infrared reconnaissance set of the RF-4C, installed just aft of the nose wheel bay; records heat pictures onto up to 350 ft of film. Initially defective and improved later. The AN/AAD-5 (dual fields, automatic V/H) is the alternative and later set.",
    carriers = {
        "RF-4C (AAS-18 or AAD-5), RF-4B (between the intake splitter plates)",
        "RF-4E (Luftwaffe, Japan): AAD-5",
    },
    operation = "Back-seat controlled, automatic V/H. No in-flight IR display found.",
    output = "Continuous film strip, up to 350 ft.",
    notes = "Line scanner: the along-track FOV has no meaning; values not sourced. For the RF-4E the set is usually the AAD-5.",
    sources = {
        "https://www.aircraftinformation.info/JB_AIF/usaf_fighters/f4_9.html",
        "https://hikokikumo.sakuraweb.com/AT-RF4-Equipment-001.htm",
    },
}
