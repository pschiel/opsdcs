Goldeneye.sensors["K-38"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 14.3,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 14.3,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 3000,         -- m, minimum slant range
    maxDistance = 20000,        -- m, maximum slant range
    frameCount = 250,           -- frames per film
    frameInterval = 2,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "K-38 aerial camera with 36 in lens; two as split verticals in the RF-100A nose",
    details = "Long-focal-length film camera for high-altitude verticals, 36 in lens.",
    carriers = {
        "RF-100A 'Slick Chick': two split-vertical K-38",
    },
    operation = "Not found.",
    output = "Film negatives.",
    notes = "FOV assumes 9x9 in frames with the 36 in lens (calc 14.3; format unverified). Ranges, frameCount and interval estimated. RF-100A fit from secondary sources only.",
    sources = {
        "Super Sabre Society material (secondary, via search summary)",
    },
}
