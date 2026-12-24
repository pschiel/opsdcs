Goldeneye.sensors["K-17C"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 74,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 74,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 300,          -- m, minimum slant range
    maxDistance = 10000,        -- m, maximum slant range
    frameCount = 250,           -- frames per film
    frameInterval = 2,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Fairchild K-17C aerial camera, 9x9 in frames, 6 in lens; RF-100A prime vertical and trimetrogon",
    details = "Large-format film frame camera: 9x9 in negatives, 6 in lens, about 250-390 exposures per magazine.",
    carriers = {
        "RF-100A 'Slick Chick': prime vertical K-17C plus a K-17 trimetrogon (vertical and obliques)",
    },
    operation = "Not found.",
    output = "9x9 in negatives.",
    notes = "FOV 6 in lens on 9 in frames (calc 73.7). frameCount from the magazine (low end). Ranges and interval estimated. RF-100A fit from secondary sources only.",
    sources = {
        "Smithsonian NASM, Fairchild K-17C camera record",
    },
}
