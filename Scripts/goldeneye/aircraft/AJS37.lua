-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["AJS37"] = {
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Low",   -- SF 37 nose: SKa 24C forward, left and right obliques (low altitude)
        "High",  -- SF 37 nose: SKa 24C/57 vertical overview and 2x SKa 31 verticals (high altitude)
        "IR",    -- SF 37 nose: VKa 702 IR line scanner
        "Pod",   -- pods: MSK night pod, SH 37 AKK long-range pod, CA-200 LOROP
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["Ska24C fwd 15"] = { sensor = "Ska24C", position = { x = 7, y = -0.3, z = 0 }, yaw = 0, pitch = -15 },
        ["Ska24C left 45"] = { sensor = "Ska24C", position = { x = 6.5, y = -0.5, z = -0.4 }, yaw = -90, pitch = -45 },
        ["Ska24C right 45"] = { sensor = "Ska24C", position = { x = 6.5, y = -0.5, z = 0.4 }, yaw = 90, pitch = -45 },
        ["Ska24C-57 vert"] = { sensor = "Ska24C-57", position = { x = 6, y = -0.7, z = 0 }, yaw = 0, pitch = -90 },
        ["Ska31 vert"] = { sensor = "Ska31", position = { x = 5.5, y = -0.7, z = -0.2 }, yaw = 0, pitch = -90 },
        ["Ska31 vert 2"] = { sensor = "Ska31", position = { x = 5.5, y = -0.7, z = 0.2 }, yaw = 0, pitch = -90 },
        ["Vka-702 vert"] = { sensor = "Vka-702", position = { x = 5, y = -0.7, z = 0 }, yaw = 0, pitch = -90 },
        ["MSK-Night-Recon-Pod vert"] = { sensor = "MSK-Night-Recon-Pod", position = { x = 0, y = -1, z = -1 }, yaw = 0, pitch = -90 },
        ["AKK-Long-Range-Pod fwd 5"] = { sensor = "AKK-Long-Range-Pod", position = { x = 0, y = -1, z = 1 }, yaw = 0, pitch = -5 },
        ["CA-200-LOROP right 11"] = { sensor = "CA-200-LOROP", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -11 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "SF 37 nose",
            notes = "SF 37 camera nose (7 cameras + IR)",
            Low  = { "Ska24C fwd 15", "Ska24C left 45", "Ska24C right 45" },
            High = { "Ska24C-57 vert", "Ska31 vert", "Ska31 vert 2" },
            IR   = { "Vka-702 vert" },
        },
        {
            name = "SF 37 nose + MSK",
            notes = "SF 37 camera nose + MSK night pod",
            Low  = { "Ska24C fwd 15", "Ska24C left 45", "Ska24C right 45" },
            High = { "Ska24C-57 vert", "Ska31 vert", "Ska31 vert 2" },
            IR   = { "Vka-702 vert" },
            Pod  = { "MSK-Night-Recon-Pod vert" },
        },
        {
            name = "SH 37 AKK + MSK",
            notes = "AKK pod on the right fuselage pylon looks forward; depression not sourced (5 deg assumed).",
            Pod  = { "AKK-Long-Range-Pod fwd 5", "MSK-Night-Recon-Pod vert" },
        },
        {
            name = "SH 37 CA-200 LOROP",
            notes = "CA-200 LOROP pod looking right; 4.5-19 deg below the horizon usable.",
            Pod  = { "CA-200-LOROP right 11" },
        },
        {
            name = "SH 37 AKK + CA-200",
            notes = "SH 37 stand-off pod + CA-200 LOROP",
            Pod  = { "AKK-Long-Range-Pod fwd 5", "CA-200-LOROP right 11" },
        },
    },

    -- info only, not used by the script
    description = "AJS 37 as the SF 37 / SH 37 recce Viggen: camera nose with seven cameras and IR, night and LOROP pods",
    reconVariant = "SF 37 (photo recce) and SH 37 (sea recce), later AJSF 37 / AJSH 37 (Sweden)",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "The SF 37 nose held seven cameras (three SKa 24C/120 for horizon-to-horizon low-level cover, an SKa 24C/57 vertical overview camera, two SKa 31/600 vertical high-altitude cameras) and the VKa 702 IR line scanner, up to 75 frames/s in total. Night: MSK pods with cameras and near-IR flash on the fuselage pylons. The SH 37 had a radar nose and carried the stand-off camera pod (SKa 24D) on the right pylon, the MSK on the left, and in the 1980s on four aircraft the CA-200 LOROP pod on the centreline.",
    operation = "No manual exposure or rate settings: the CK 37 central computer ran the cameras. A vertical camera sight replaced the radar display. For high or stand-off photos the pilot entered photo altitude (and distance) for the target waypoint; a HUD time line appeared 40 s before the pull-up point. A data camera recorded sensor, position, heading, speed and attitude; a tape recorder took spoken observations. Control panel and trigger names not found.",
    notes = "The SH 37 has no camera nose, and the AJ/AJS 37 itself had none either.",
    sources = {
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_stridsberg.pdf",
        "https://f11museum.se/spaning/s37/pdf/spaningsviggen_flyghistorisk_revy.pdf",
        "https://ka3kamratforening.se/infotavlor/engelska/drc-msk-left.html",
        "http://flygplanshistorik.se/37/37sf.htm",
    },
}
