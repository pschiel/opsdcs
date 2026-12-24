Goldeneye.sensors["AKK-Long-Range-Pod"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 10.7,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 5.4,              -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 90,           -- m, minimum slant range
    maxDistance = 27780,        -- m, maximum slant range
    frameCount = 710,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SH 37 stand-off pod: forward-looking SKa 24D 600 mm camera, 5.7x11.4 cm film, ship identification at range",
    details = "Probably the 'avståndskamerakapsel' (stand-off camera pod): a small pod on the right fuselage pylon with one forward-looking SKa 24D, a SKa 24 body with a 609.6 mm f/5.6 lens, 57x114 mm frames on 127 mm film, 2-5 frames/s, automatic exposure and motion compensation; camera 49 kg with film. For identifying ships from a distance.",
    carriers = {
        "SH 37: right fuselage pylon (normally always fitted)",
    },
    operation = "Run through the CK 37 computer; details not found.",
    output = "Film, 710 frames per 45 m Estar load.",
    notes = "FOV: 609.6 mm on 114x57 mm (calc). Carried by the SH 37, not the SF 37; the abbreviation AKK itself is not in the sources. Ranges and interval not sourced (2-5 frames/s).",
    sources = {
        "https://f11museum.se/spaning/s37/pdf/avstkamerakapsel.pdf",
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_stridsberg.pdf",
    },
}
