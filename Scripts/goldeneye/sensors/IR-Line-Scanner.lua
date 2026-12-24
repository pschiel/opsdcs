Goldeneye.sensors["IR-Line-Scanner"] = {
    type = "IR",                -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 100,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 40,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1,            -- m, minimum slant range
    maxDistance = 457,          -- m, maximum slant range
    frameCount = 3600,          -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "IR linescan in recce pods: wide side-to-side heat strip under the flight path, recorded on film, works at night",
    details = "Pod-mounted infrared line scanner: a spinning mirror sweeps a thin line across the ground under the aircraft, and the forward motion builds a continuous heat picture on film. Sees warm engines, fires and disturbed ground, by night. Red Baron pod: Texas Instruments RS-702 type; later pods: BAe 401/4000, Vinten 8220 Vigil.",
    carriers = {
        "Red Baron pod: Swedish Viggen, Danish Draken and F-16A",
        "Orpheus pod (Dutch/Belgian F-16), MRP with Vigil (Belgian/Danish F-16)",
        "Jaguar and Tornado (BAe line scanners)",
    },
    operation = "Switched on for the run; scan rate matched to V/H (set or automatic). Most pods have no in-flight display; the film is read after landing.",
    output = "Continuous film strip, read on light tables next to the optical imagery.",
    notes = "A line scanner has no along-track FOV; typical scan about 120 deg or more across the track (unsourced). All values not sourced.",
    sources = {
        "https://de.wikipedia.org/wiki/Aufkl%C3%A4rungsbeh%C3%A4lter",
        "https://www.aircraftinformation.info/JB_AIF/usaf_fighters/f4_9.html",
    },
}
