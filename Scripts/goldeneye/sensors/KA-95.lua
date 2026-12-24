Goldeneye.sensors["KA-95"] = {
    type = "Panoramic",         -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 140,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 21.2,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 600,          -- m, minimum slant range
    maxDistance = 9000,         -- m, maximum slant range
    frameCount = 500,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Fairchild KA-95 prism panoramic camera, 12 in f/4 lens, 5 in film, medium altitude, RF-5E Tigereye pallet 1",
    details = "Medium-altitude prism panoramic camera: 12 in f/4 lens, 5 in film, selectable scan angle.",
    carriers = {
        "RF-5E Tigereye: nose pallet 1 (with KA-56E and an IR line scanner)",
        "possibly the Japanese RF-4E TAC pod (listed as KS-95B, unclear)",
    },
    operation = "RF-5E: run automatically by the mission computer from INS speed and radar altitude; overfly, left or right oblique selectable.",
    output = "5 in panoramic negatives.",
    notes = "vertFOV 2*atan(2.25/12) (calc). Scan angle not found (140 estimated; another source says about 190); ranges, frameCount and interval are estimates.",
    sources = {
        "https://doi.org/10.1117/12.932759",
        "https://designation-systems.net/usmilav/jptds/k.html",
        "https://www.youtube.com/watch?v=p9GkWsvw48M",
    },
}
