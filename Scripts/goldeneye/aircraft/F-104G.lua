-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
-- RF-104G camera fits: KS-67A trio (internal), TA-7M trimetrogon (Dutch), Orpheus pod (Dutch, centreline).
Goldeneye.aircraft["F-104G"] = {
    -- gun ammunition of the empty loadout (from dcs.log refusals); the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.M61_20_HE_INVIS"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Forward",   -- Orpheus pod: TA-8M forward oblique
        "Vertical",  -- RF-104G nose: KS-67A or TA-7M vertical
        "Oblique",   -- left and right obliques: RF-104G nose KS-67A or TA-7M, Orpheus pod TA-8M
        "IR",        -- Orpheus pod: IRLS-5 IR line scanner
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["KS-67A vert"] = { sensor = "KS-67A", position = { x = 3, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-67A left 45"] = { sensor = "KS-67A", position = { x = 3, y = -1, z = -0.2 }, yaw = -90, pitch = -45 },
        ["KS-67A right 45"] = { sensor = "KS-67A", position = { x = 3, y = -1, z = 0.2 }, yaw = 90, pitch = -45 },
        ["TA-7M vert"] = { sensor = "TA-7M", position = { x = 3, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["TA-7M left 46"] = { sensor = "TA-7M", position = { x = 3, y = -1, z = -0.2 }, yaw = -90, pitch = -46 },
        ["TA-7M right 46"] = { sensor = "TA-7M", position = { x = 3, y = -1, z = 0.2 }, yaw = 90, pitch = -46 },
        ["TA-8M fwd 15"] = { sensor = "TA-8M", position = { x = 1, y = -1.2, z = 0 }, yaw = 0, pitch = -15 },
        ["TA-8M left 30"] = { sensor = "TA-8M", position = { x = 0, y = -1.2, z = -0.2 }, yaw = -90, pitch = -30 },
        ["TA-8M right 30"] = { sensor = "TA-8M", position = { x = 0, y = -1.2, z = 0.2 }, yaw = 90, pitch = -30 },
        ["TA-8M left 10"] = { sensor = "TA-8M", position = { x = -1, y = -1.2, z = -0.2 }, yaw = -90, pitch = -10 },
        ["TA-8M right 10"] = { sensor = "TA-8M", position = { x = -1, y = -1.2, z = 0.2 }, yaw = 90, pitch = -10 },
        ["IRLS-5 vert"] = { sensor = "IRLS-5", position = { x = -1.5, y = -1.2, z = 0 }, yaw = 0, pitch = -90 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "RF-104G KS-67A x3",
            notes = "Vertical plus left and right oblique behind the nose gear; oblique tilt not sourced (45 deg assumed).",
            Vertical = { "KS-67A vert" },
            Oblique  = { "KS-67A left 45", "KS-67A right 45" },
        },
        {
            name = "RF-104G TA-7M x3",
            notes = "Dutch trimetrogon: left oblique, vertical, right oblique; oblique tilt not sourced (46 deg makes 44 deg frames meet the vertical).",
            Vertical = { "TA-7M vert" },
            Oblique  = { "TA-7M left 46", "TA-7M right 46" },
        },
        {
            name = "Orpheus pod",
            notes = "Five TA-8M (nose oblique, low and high side obliques) and IRLS-5; tilt angles not sourced.",
            Forward  = { "TA-8M fwd 15" },
            Oblique  = { "TA-8M left 30", "TA-8M right 30", "TA-8M left 10", "TA-8M right 10" },
            IR       = { "IRLS-5 vert" },
        },
    },

    -- info only, not used by the script
    description = "F-104G as the RF-104G: three nose cameras (KS-67A or TA-7M) or the Orpheus centreline pod",
    reconVariant = "RF-104G (Germany, Netherlands, Italy); Orpheus pod (Netherlands, from 1974)",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "RF-104G: three 70 mm cameras (vertical and side obliques) in a bulge behind the nose gear, KS-67A on most aircraft, Oude Delft TA-7M on Dutch aircraft. The Orpheus pod held five TA-8M cameras and an IRLS-5 infrared line scanner.",
    operation = "TA-7M: rate set on a cockpit control panel from a V/H chart, later automatic; filming started with the gun trigger. Orpheus: runs automatically when the pilot switches it on at its control panel. The DCS F-104G camera controls (master arm ARMT & CAM, trigger first detent, shutter B/H/D) are the gun camera, not implemented in DCS.",
    notes = "Camera tilt angles not sourced.",
    sources = {
        "rolfferch.de/F104G/TA-7M_4-9-12.pdf",
        "historicalfighters.com/systems/orpheus-recce-system/",
        "aircraftinformation.info/JB_AIF/usaf_fighters/f104_14.html",
        "DCS F-104 Flight Manual pp. 74, 77",
    },
}
