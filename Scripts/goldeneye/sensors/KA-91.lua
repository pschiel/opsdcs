Goldeneye.sensors["KA-91"] = {
    type = "Panoramic",         -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 60,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 14.3,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 915,          -- m, minimum slant range
    maxDistance = 6096,         -- m, maximum slant range
    frameCount = 330,           -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "KA-91 high-altitude panoramic camera, 18 in lens, 5 in film, stabilized in RF-4 station 3, 330 frames per load",
    details = "Large high-altitude panoramic camera (CAI/Recon-Optical): 18 in f/4 lens, 4.5x19 in negatives on 5 in film, 500 ft loads, autofocus. Case about 18x24.5x28 in, in a stabilized mount under the nose ahead of the cockpit.",
    carriers = {
        "RF-4C/RF-4B: station 3 (alternative to KA-55A)",
        "RF-4E (Japan, KA-91B)",
        "OC-135B Open Skies",
    },
    operation = "Selected from the recce panel; autofocus, exposure and motion compensation automatic (partly unconfirmed).",
    output = "4.5x19 in panoramic negatives, 330 per magazine.",
    notes = "FOV: 18 in lens on 4.5x19 in negatives, about 60 deg scan and 14.3 deg along track (calc; other scan modes may exist). frameCount 330 per load (NSN data). Ranges and interval not sourced.",
    sources = {
        "https://nsnparts.us/parts/nsn/6720001382914.html",
        "https://hikokikumo.sakuraweb.com/AT-RF4-Equipment-001.htm",
    },
}
