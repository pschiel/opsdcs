Goldeneye.sensors["Ska24C"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 51,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 27,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 30,           -- m, minimum slant range
    maxDistance = 3048,         -- m, maximum slant range
    frameCount = 710,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SF 37 nose: Omera SKa 24C/120 film camera, 120 mm lens, 5.7x11.4 cm frames; three give horizon-to-horizon low-level cover",
    details = "Roll-film serial camera (Omera type 31-1, rebuilt SKa 24B from the S 35E): 120 mm f/2.8 lens, 5.7x11.4 cm half-frames on 127 mm film, up to 10 frames/s, automatic exposure per camera, image-motion compensation from the CK 37 computer. Low level, about 30-500 m at around 1000 km/h. The vertical overview camera is the 57 mm version (Ska24C-57).",
    carriers = {
        "SF 37 / AJSF 37 nose: three cameras, forward-oblique, left and right oblique (cameras 1-3)",
    },
    operation = "No presets: the CK 37 computer sets motion compensation, exposure and frame interval; the pilot selects and fires (control panel and trigger names not found). A vertical camera sight replaces the radar display; a data camera records sensor, position, heading, speed and attitude on its own film.",
    output = "Film developed by the squadron's mobile intelligence platoon in towed lab trailers: 4 min to develop, 10 min for a 45 m film developed and dried, prints in 30 s.",
    notes = "FOV from 120 mm on 114x57 mm (calc; 114 mm side assumed across track). frameCount: 45 m Estar film = 710 frames (sheet of the sister SKa 24D). Ranges and interval not sourced (max 10 frames/s).",
    sources = {
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_stridsberg.pdf",
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_flyghistorisk_revy.pdf",
        "https://f11museum.se/spaning/s37/pdf/avstkamerakapsel.pdf",
    },
}
