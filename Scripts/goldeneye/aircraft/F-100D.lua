-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
-- The DCS F-100D records its strike cameras natively (AVI); these payloads add Goldeneye markers.
Goldeneye.aircraft["F-100D"] = {
    -- gun ammunition of the empty loadout (from dcs.log refusals); the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.F100_M39_20_HEI_T"] = true,
        ["weapons.shells.F100_M39_20_API"] = true,
        ["weapons.shells.F100_M39_20_HEI"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Forward",   -- strike camera pod: N-9 forward camera
        "Aft",       -- strike camera pod: DBM-4C aft camera (bomb damage)
        "Vertical",  -- RF-100A: K-17C vertical and 2x K-38 split verticals
        "Oblique",   -- RF-100A: K-17C left and right obliques
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["N-9 fwd 5"] = { sensor = "N-9", position = { x = 1, y = -1, z = -2.5 }, yaw = 0, pitch = -5 },
        ["DBM-4C aft 15"] = { sensor = "DBM-4C", position = { x = -1, y = -1, z = -2.5 }, yaw = 180, pitch = -15 },
        ["K-38 left 85"] = { sensor = "K-38", position = { x = 4, y = -1, z = -0.2 }, yaw = -90, pitch = -85 },
        ["K-38 right 85"] = { sensor = "K-38", position = { x = 4, y = -1, z = 0.2 }, yaw = 90, pitch = -85 },
        ["K-17C vert"] = { sensor = "K-17C", position = { x = 3, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["K-17C left 30"] = { sensor = "K-17C", position = { x = 2.5, y = -1, z = -0.2 }, yaw = -90, pitch = -30 },
        ["K-17C right 30"] = { sensor = "K-17C", position = { x = 2.5, y = -1, z = 0.2 }, yaw = 90, pitch = -30 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Strike camera pod",
            notes = "DCS defaults: N-9 forward 5 deg down at 50 mm, DBM-4C aft 15 deg down at 20 mm.",
            Forward  = { "N-9 fwd 5" },
            Aft      = { "DBM-4C aft 15" },
        },
        {
            name = "RF-100A cameras",
            notes = "Two split-vertical K-38, prime vertical K-17C and a K-17 trimetrogon; split and oblique angles not sourced.",
            Vertical = { "K-38 left 85", "K-38 right 85", "K-17C vert" },
            Oblique  = { "K-17C left 30", "K-17C right 30" },
        },
    },

    -- info only, not used by the script
    description = "F-100D with the strike camera pod (BDA film), or as the RF-100A camera aircraft",
    reconVariant = "F-100D strike camera pod (native in DCS); RF-100A 'Slick Chick' (converted F-100A, 1950s)",
    historical = "dedicated",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "The DCS F-100D carries a non-jettisonable strike camera pod under the left wing with a forward N-9 and an aft DBM-4C 16 mm motion-picture camera, recorded to AVI files. The RF-100A had five cameras in a modified nose and gun bay: two split-vertical K-38 (36 in), a prime vertical K-17C and a K-17 trimetrogon.",
    operation = "DCS F-100D: strike cameras start with the bomb button, ground crew sets zoom, tilt, start delay and overrun; the gun camera (KB-3) runs on the trigger first detent. RF-100A operation not found.",
    notes = "RF-100A fit from secondary sources only.",
    sources = {
        "https://grinnellidesigns.github.io/f-100d-manual/Strike%20Camera/strike_camera.html",
        "Super Sabre Society material (secondary)",
    },
}
