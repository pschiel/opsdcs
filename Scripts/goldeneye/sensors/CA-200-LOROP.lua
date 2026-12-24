Goldeneye.sensors["CA-200-LOROP"] = {
    type = "LOROP",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 3.9,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 3.9,              -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 3048,         -- m, minimum slant range
    maxDistance = 50000,        -- m, maximum slant range
    frameCount = 350,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SH 37 centreline pod: CA-200 (SKa 35) 1676 mm gyro-stabilised side-looking LOROP camera, 11.4 cm film",
    details = "US-built long-range oblique camera, Swedish name SKa 35: 1676 mm (66 in) f/5.6, 114x114 mm frames, up to 305 m of thin-base film, looks sideways through a mirror (left or right, 4.5-19 deg below the horizon without vignetting), gyro-stabilised in roll and yaw, strip or target-tracking mode, 377 kg. Carried in a converted centreline drop tank.",
    carriers = {
        "SH 37: centreline pod (two cameras bought, four aircraft modified in the 1980s)",
    },
    operation = "Programmed and controlled through the CK 37 computer from values the pilot enters; always flown in pairs at high altitude along coastlines (Baltic). Mission data exposed on the edge of every frame.",
    output = "Film developed at the intelligence centre.",
    notes = "FOV: 1676 mm on 114 mm frames (calc). SH 37 only; maker unconfirmed (KS-127 family). Ranges, frameCount and interval not sourced.",
    sources = {
        "https://f11museum.se/spaning/sensorer/pdf/ca200_ska35_data.pdf",
        "https://f11museum.se/spaning/s37/pdf/s37_i_spaningsflygsystemet.pdf",
    },
}
