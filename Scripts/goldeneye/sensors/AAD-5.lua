Goldeneye.sensors["AAD-5"] = {
    type = "IR",                -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 120,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 40,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 150,          -- m, minimum slant range
    maxDistance = 3000,         -- m, maximum slant range
    frameCount = 3600,          -- frames per film
    frameInterval = 1,          -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Honeywell AN/AAD-5 IR line scanner, narrow/wide field selectable, records heat imagery on film, day and night",
    details = "Infrared line scanner built by Honeywell: a rotating mirror sweeps across the track and the aircraft's motion builds a continuous heat picture on film. Narrow (NFOV) and wide (WFOV) fields; NFOV only up to a speed-to-height ratio of 0.357; automatic V/H; cooldown up to about 17 min.",
    carriers = {
        "F-14 TARPS pod: aft bay",
        "RF-4C, RF-4E (Luftwaffe, Japan), F-111C",
    },
    operation = "F-14 RIO TARPS panel: IRLS switch OFF/STBY/NFOV/WFOV, IR NR (not ready) and IR LS lights, film counter in feet. Not simulated in the DCS F-14.",
    output = "Continuous IR film strip with a data block (a 1985 print reads 'AAD-5, NFOV').",
    notes = "Scan angles and film length not found: horizFOV is a typical wide-field value (estimate), along-track has no meaning for a line scanner. Ranges, frameCount and interval are estimates.",
    sources = {
        "https://biomedicaloptics.spiedigitallibrary.org/conference-proceedings-of-spie/101/0000/ANAAD-5-Infrared-Sensor/10.1117/12.955372.full",
        "NAVAIR 01-F14AAP-1 F-14B NATOPS, chapter 24",
    },
}
