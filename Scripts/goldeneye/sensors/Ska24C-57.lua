Goldeneye.sensors["Ska24C-57"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 90,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 53,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 30,           -- m, minimum slant range
    maxDistance = 8000,         -- m, maximum slant range
    frameCount = 710,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SF 37 nose: SKa 24C/57 vertical overview camera, 57 mm wide-angle lens, 5.7x11.4 cm frames",
    details = "Wide-angle version of the SKa 24C (57 mm f/2.8) looking straight down: the overview frame for the two SKa 31 long-focal cameras at high altitude, and a low-level overview camera.",
    carriers = {
        "SF 37 / AJSF 37 nose: camera 4, vertical",
    },
    operation = "As the other SF 37 nose cameras: run by the CK 37 computer, always used together with the SKa 31 pair at high altitude.",
    output = "Film, as the SKa 24C.",
    notes = "FOV from 57 mm on 114x57 mm (calc). maxDistance: the SKa 31 high-altitude band (4-8 km) it overviews. frameCount as the SKa 24C. minDistance and interval assumed like the SKa 24C.",
    sources = {
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_stridsberg.pdf",
    },
}
