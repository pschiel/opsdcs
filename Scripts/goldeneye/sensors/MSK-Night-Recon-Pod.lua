Goldeneye.sensors["MSK-Night-Recon-Pod"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 120,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 30,           -- m, minimum slant range
    maxDistance = 1640,         -- m, maximum slant range
    frameCount = 300,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SF/SH 37 MSK night pod: 3 SKa 34 76 mm cameras fanned 120° + invisible near-IR flash, night photos below 500 m",
    details = "MSK (Mörkerspaningskapsel, night recce pod). The left pod holds three SKa 34 cameras (76 mm) pointing left-oblique, vertical and right-oblique, fanned to 120 deg, plus a BXE 103 flash unit with four lamps; the right pod holds only a flash unit to light the side shadowed by the drop tank. The flash is filtered to near-IR, invisible to the eye, and the cameras use IR-sensitive film. About 20 kVA from the aircraft generator. 1976-2005, first used on the S 35E.",
    carriers = {
        "SF 37: MSK left and right on the fuselage pylons",
        "SH 37: MSK left (right pylon: SKa 24D pod or flash pod)",
    },
    operation = "Frame timing and flash synchronised automatically through the CK 37 computer; used below 500 m (SH 37: up to 300 m).",
    output = "IR film, developed in the mobile lab trailers.",
    notes = "Flash photography on IR film, not thermal imaging. 120 deg across is sourced; 41 along track inferred from an assumed 57 mm frame. Ranges, frameCount and interval not sourced.",
    sources = {
        "https://ka3kamratforening.se/infotavlor/engelska/drc-msk-left.html",
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_flyghistorisk_revy.pdf",
    },
}
