Goldeneye.sensors["Ska31"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 21.7,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 21.7,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 30,           -- m, minimum slant range
    maxDistance = 9144,         -- m, maximum slant range
    frameCount = 196,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SF 37 nose: Omera SKa 31 600 mm vertical camera (two fitted), 23x23 cm film, high-altitude and stand-off photos",
    details = "Large Omera vertical camera, 600 mm f/5.6, 23x23 cm frames, shutter 1/200-1/600 s. Two in the rear of the SF 37 nose. Used for high-altitude verticals at 4-8 km and for stand-off obliques taken while banking hard or climbing, since the windows face down. Always used with the SKa 24C/57 overview frame.",
    carriers = {
        "SF 37 / AJSF 37 nose: cameras 5 and 6, vertical (probably split vertical, unverified)",
    },
    operation = "High/stand-off tactic: the pilot enters photo altitude (and distance) for the target waypoint on the nav panel; the HUD time line lights 40 s before the pull-up point; 5 g afterburner pull-up, photos in the climb, roll inverted, push, roll upright over the target. Magazines changed through the right nose hatch.",
    output = "23x23 cm negatives, developed in the mobile lab trailers.",
    notes = "FOV: 600 mm on 23 cm frames (calc). The sources mount it vertical, obliques only by banking. Ranges, frameCount and interval not sourced.",
    sources = {
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_stridsberg.pdf",
        "https://f11museum.se/spaning/s37/pdf/s37_i_spaningsflygsystemet.pdf",
        "https://sv.wikipedia.org/wiki/SF_37",
    },
}
