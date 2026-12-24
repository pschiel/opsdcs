Goldeneye.sensors["Super-Cyclope"] = {
    type = "IR",                -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 100,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 40,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1,            -- m, minimum slant range
    maxDistance = 457,          -- m, maximum slant range
    frameCount = 3600,          -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SAT Super Cyclope 8-12 µm IR line scanner in the F1CR gun bay; day/night low-level strips, live datalink to ground",
    details = "SAT SCM 2400 infrared line scanner (8-12 µm, cooled, 0.15 °C sensitivity) fitted in place of one 30 mm gun. A spinning mirror sweeps across the track and the aircraft's motion builds a continuous heat picture. Low level only, below about 1,500 ft, at night or in cloud.",
    carriers = {
        "Mirage F1CR: internal, right gun bay (one source says left)",
        "Mirage IVP: CT52 pod",
        "COR-2 export pod (Mirage F1EH/EQ, Mirage 2000RAD)",
    },
    operation = "Run by the SNAR at programmed points or manually. No documented in-flight display; only the later FLIR pod was shown on the HUD. Cannot be used with a centreline beam fitted.",
    output = "IR strip imagery on tape and live by datalink to the SARA ground station.",
    notes = "No precise target identification. maxDistance matches the 1,500 ft limit. A line scanner builds a strip, so the along-track FOV has no meaning; scan angle not published, FOV not sourced. No source for the Jaguar.",
    sources = {
        "http://www.er133belfort.free.fr/fra/vie/presse01.php",
        "https://escadrilles.org/reportages/er-2-33-savoie",
        "https://3af.fr/global/gene/link.php?doc_link=/docs/comaero_05.1_carpentier_equipements_i.pdf&fg=1",
    },
}
