Goldeneye.sensors["Omera-33"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 41.6,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41.6,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1524,         -- m, minimum slant range
    maxDistance = 3048,         -- m, maximum slant range
    frameCount = 380,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Omera 33 vertical film camera, 150 mm lens, 114 mm frames, under-nose bay; medium-altitude mapping",
    details = "Medium-format film camera of the Omera 31 family, looking straight down from a bay under the Mirage F1CR nose. 114x114 mm frames on 126 mm B&W film, 150 mm standard lens (300 and 600 mm also quoted), up to 5 frames/s, film motion compensation from V/H. Used at 2,000-5,000 ft for targets and 5,000-20,000 ft for mapping strips.",
    carriers = {
        "Mirage F1CR: under-nose camera station, alternative to the Omera 40 (one or the other)",
        "similar Omera 31: Mirage IIIR, Etendard IVP",
    },
    operation = "Triggered by the F1CR nav/attack/recce system (SNAR) at planned points loaded by cartridge, or manually in 'opportunité' mode. Vertical runs lined up by eye from a slight descent, yawing the nose to check the line-up. No image in flight; time, heading, height, coordinates, roll and pitch printed on the film.",
    output = "B&W negatives 114x114 mm, magazine 380 frames (1978 catalogue: 240). Express processing after engine stop; RECCEXREP due 45 min after shutdown.",
    notes = "FOV from 150 mm lens on 114 mm frames (calc; 300 mm: 21.6, 600 mm: 10.9 deg). frameCount from ESC1 (catalogue: 240). Ranges and interval not sourced (max rate 5 frames/s).",
    sources = {
        "http://www.er133belfort.free.fr/fra/vie/presse01.php",
        "https://escadrilles.org/reportages/er-2-33-savoie",
        "https://collection-appareils.fr/x/html/camera-16655.html",
    },
}
