Goldeneye.sensors["ASTAC"] = {
    type = "ELINT",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 360,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 180,              -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1,            -- m, minimum slant range
    maxDistance = 200000,       -- m, maximum slant range
    frameCount = 10800,         -- frames per film
    frameInterval = 1,          -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "ASTAC passive ELINT pod: detects, identifies and locates enemy radars; 4.1 m, 400 kg, centreline",
    details = "Thomson-CSF/Thales ASTAC (Analyseur de Signaux TACtiques): a 4.1 m, 400 kg supersonic pod with forward and side antennas. Passively detects, identifies and locates radar emitters (search radars, SAMs, ships) by interferometry.",
    carriers = {
        "Mirage F1CR: centreline, from 1994",
        "Mirage 2000D (French, from about 2012), Mirage 2000-5 (Taiwan)",
        "RF-4E/EJ (Japan)",
    },
    operation = "Listening zones are drawn on the ground as quadrilaterals; the pod records automatically whenever the aircraft is inside one, even during a photo sortie. Flown low and fast to provoke SAM radars, or high for long-range search radar detection.",
    output = "Emitter list with locations (electronic order of battle), analysed by ELINT specialists; optional real-time relay to a ground station.",
    notes = "Only radar emitters, no optical FOV; FOV, ranges and frames not sourced. No source for the F-16 or the plain F-4E.",
    sources = {
        "http://www.er133belfort.free.fr/fra/vie/presse01.php",
        "https://thalesgroup.com/en/astac-tactical-signals-analyzer",
    },
}
