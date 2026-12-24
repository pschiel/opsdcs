Goldeneye.sensors["F-95-Camera"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 41,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 0,            -- m, minimum slant range
    maxDistance = 1524,         -- m, maximum slant range
    frameCount = 1000,          -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = "flash",            -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Vinten F95 70 mm low-level reconnaissance camera, 3 in lens, up to 12 frames/s, daylight only",
    details = "Small (about 6 kg) Vinten 70 mm film camera for fast, low, daylight oblique shots: 57x57 mm frames, 2-12 frames/s, interchangeable lenses (1.5, 3, 4, 6, 12 in). In RAF service from the 1950s to 2004.",
    carriers = {
        "Harrier GR1/GR3: one camera behind a window in the left side of the nose, oblique",
        "Red Baron pod (4x F95 + IR line scanner): Swedish SF/SH 37 Viggen, Danish Draken and F-16A (from 1994), centreline",
        "MB-339: underwing Vinten pod with 4 cameras",
        "Hunter FGA.9, Jaguar, Phantom FGR.2, Canberra, CF-104 (Vinten pods)",
    },
    operation = "Pilot selects cameras and frame rate on a camera control panel and runs them with a button for the length of the run. Fixed obliques are aimed by flying the aircraft; on the Harrier a mark on the canopy served as the sight. Later marks took automatic V/H and printed time and frame number on the film.",
    output = "70 mm roll film, 1,000-1,250 frames per magazine, wet-processed at the recce intelligence centre and read on light tables, often as stereo pairs.",
    notes = "FOV for the 3 in lens (calc; 4 in: 31.8, 6 in: 21.3, 12 in: 10.8 deg). frameCount: magazine 1,000-1,250 (RAF Museum). Ranges and interval not sourced (2-12 frames/s). The Red Baron pod was Swedish/Danish, not Norwegian or Belgian; the AJ/AJS 37 nose has no F95.",
    sources = {
        "https://collections.rafmuseum.org.uk/collection/object/object-409654/",
        "https://de.wikipedia.org/wiki/Aufkl%C3%A4rungsbeh%C3%A4lter",
        "https://www.f-16.net/f-16_versions_article24.html",
    },
}
