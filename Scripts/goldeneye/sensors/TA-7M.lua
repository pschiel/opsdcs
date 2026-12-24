Goldeneye.sensors["TA-7M"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 44,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 44,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 50,           -- m, minimum slant range
    maxDistance = 1500,         -- m, maximum slant range
    frameCount = 450,           -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Oude Delft TA-7M 70 mm low-level camera, 70 mm f/1.6 lens; three as trimetrogon behind the RF-104G nose gear",
    details = "70 mm film frame camera, 57x57 mm frames, 70 mm f/1.6 standard lens (52 mm optional), 1.5-15 frames/s, continuously moving film for image motion compensation, low altitude only. Night variant TA-7M1: vertical only, 100 mm f/1.2 lens, 240-750 m, electronic flash.",
    carriers = {
        "RF-104G (Netherlands, 306 Sqn): left oblique, vertical, right oblique behind the nose gear",
    },
    operation = "Rate selector on a cockpit control panel, first set from a speed/height (V/H) chart, later fed automatically; filming started with the gun trigger.",
    output = "70 mm film, 450 frames (100 ft standard base) or 650 frames (150 ft thin base).",
    notes = "FOV 70 mm lens on 57 mm frames (calc 44.3). frameCount and the 4 frames/s interval from the TA-7M document. minDistance and maxDistance estimated (low-level camera).",
    sources = {
        "rolfferch.de/F104G/TA-7M_4-9-12.pdf",
        "the306sqn.com/f-104-serials-en-info",
    },
}
