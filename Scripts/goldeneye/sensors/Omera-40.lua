Goldeneye.sensors["Omera-40"] = {
    type = "Panoramic",         -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 180,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41.6,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 0,            -- m, minimum slant range
    maxDistance = 1524,         -- m, maximum slant range
    frameCount = 800,           -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Omera 40 horizon-to-horizon panoramic film camera, 75 mm rotating prism, under-nose bay; low-level day recce",
    details = "Panoramic film camera: a 75 mm lens looks through a rotating prism that sweeps from horizon to horizon across the track while the film runs behind a slit. 70 mm film, frames about 57x216-250 mm, up to 10 frames/s. Main daytime low-level sensor of the F1CR, used at 500-3,000 ft and down to 200 ft at 600 kt.",
    carriers = {
        "Mirage F1CR: under-nose camera station, alternative to the Omera 33",
        "Jaguar A (French): nose",
        "COR-2 export pod",
    },
    operation = "Same as the Omera 33: automatic at planned points from the SNAR or manual 'opportunité' mode; passes abeam or over the target at 200-1,000 ft. Each frame carries the nav data block (time, heading, height, coordinates, roll, pitch).",
    output = "B&W panoramic negatives, magazine about 800 frames (215 m film; 1978 catalogue: 75 m = 300 frames).",
    notes = "FOV 180 deg scan, along track 2*atan(28.5/75) = 41.6 (calc). frameCount from ESC1 (catalogue: 300). Ranges and interval not sourced (max rate 10 frames/s).",
    sources = {
        "http://www.er133belfort.free.fr/fra/vie/presse01.php",
        "https://escadrilles.org/reportages/er-2-33-savoie",
        "https://collection-appareils.fr/x/html/camera-16655.html",
    },
}
