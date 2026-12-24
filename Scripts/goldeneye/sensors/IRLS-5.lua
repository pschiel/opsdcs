Goldeneye.sensors["IRLS-5"] = {
    type = "IR",                -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 120,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 40,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 30,           -- m, minimum slant range
    maxDistance = 500,          -- m, maximum slant range
    frameCount = 3600,          -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "IRLS-5 infrared line scanner in the Orpheus pod: heat strip under the flight path, day and night",
    details = "Infrared line scanner with a 3-mirror rotor at 12,000 rpm (600 lines/s, calc).",
    carriers = {
        "Orpheus pod, centreline: RF-104G (Netherlands), later F-16A",
    },
    operation = "Switched on with the pod cameras at the cockpit control panel; runs automatically.",
    output = "Continuous IR film strip.",
    notes = "Scan angle not found: horizFOV estimated, along-track has no meaning for a line scanner. maxDistance from the pod's best altitude (30-500 m). frameCount and interval estimated.",
    sources = {
        "historicalfighters.com/systems/orpheus-recce-system/",
    },
}
