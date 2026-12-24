Goldeneye.sensors["COR-2"] = {
    type = "Panoramic",         -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 180,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41.6,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 0,            -- m, minimum slant range
    maxDistance = 3000,         -- m, maximum slant range
    frameCount = 840,           -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Dassault COR-2 export recce pod: fan of four Omera 35 cameras, Omera 40 panoramic and Super Cyclope IR linescan",
    details = "Dassault multi-sensor pod developed for Morocco's Mirage F1EH: 400 kg, up to 600 kt and 38,000 ft. Holds a fan of four Omera 35 frame cameras (114 mm frames, 150-600 mm lenses), an Omera 40 panoramic camera and a Super Cyclope IR line scanner (fit possibly configurable).",
    carriers = {
        "Mirage F1EH (Morocco): centreline",
        "Mirage F1EQ (Iraq, 8 pods), Mirage 2000RAD (UAE)",
    },
    operation = "Not documented; probably a cockpit sight and a control box on the export aircraft.",
    output = "Film plus IR tape.",
    notes = "FOV of its Omera 40 panoramic camera (calc); the four Omera 35 cameras are about 41.6 deg each at 150 mm. Export only, never French Air Force. Ranges, frameCount and interval not sourced.",
    sources = {
        "https://janes.migavia.com/?id=458:mirage-2000&view=article",
        "https://dokumen.pub/the-iran-iraq-war-3-iraqs-triumph-9781913336943.html",
    },
}
