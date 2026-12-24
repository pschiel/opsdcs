-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["F-16C_50"] = {
    allowedAmmoTypes = {
        ["weapons.shells.M61_20_HE"] = true,
        ["weapons.shells.M61_20_PGU27"] = true,
        ["weapons.shells.M61_20_PGU28"] = true,
        ["weapons.bombs.BDU_33"] = true,
        ["weapons.missiles.AIM_120C"] = true,
        ["AIM_9X"] = true,
        ["CATM_9M"] = true,
        ["weapons.bombs.Mk_82"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Frame",  -- frame cameras: TARS, Red Baron F95s, Presto, Omera 33, KS-87B, test sensor
        "Pan",    -- panoramic camera: Omera 40
        "IR",     -- IR line scanner (Red Baron pod)
        "LOROP",  -- CA-200 LOROP pod
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["Testsensor vert"] = { sensor = "Testsensor", position = { x = 0, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["Omera-40 vert"] = { sensor = "Omera-40", position = { x = 1, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["Omera-33 vert"] = { sensor = "Omera-33", position = { x = 0, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["Omera-40 vert 2"] = { sensor = "Omera-40", position = { x = 0, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-87B fwd 45"] = { sensor = "KS-87B", position = { x = 2, y = -1, z = 0 }, yaw = 0, pitch = -45 },
        ["CA-200-LOROP left 10"] = { sensor = "CA-200-LOROP", position = { x = 0, y = -1, z = 0 }, yaw = -90, pitch = -10 },
        ["Presto-Pod vert"] = { sensor = "Presto-Pod", position = { x = 0, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["TARS-LA right 18"] = { sensor = "TARS-LA", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -18 },
        ["TARS-LA left 18"] = { sensor = "TARS-LA", position = { x = 0, y = -1.2, z = 0 }, yaw = -90, pitch = -18 },
        ["TARS-HA right 18"] = { sensor = "TARS-HA", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -18 },
        ["TARS-HA left 18"] = { sensor = "TARS-HA", position = { x = 0, y = -1.2, z = 0 }, yaw = -90, pitch = -18 },
        ["F-95-Camera right 28.5"] = { sensor = "F-95-Camera", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -28.5 },
        ["F-95-Camera left 28.5"] = { sensor = "F-95-Camera", position = { x = 0, y = -1.2, z = 0 }, yaw = -90, pitch = -28.5 },
        ["F-95-Camera right 69.5"] = { sensor = "F-95-Camera", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -69.5 },
        ["F-95-Camera left 69.5"] = { sensor = "F-95-Camera", position = { x = 0, y = -1.2, z = 0 }, yaw = -90, pitch = -69.5 },
        ["IR-Line-Scanner vert"] = { sensor = "IR-Line-Scanner", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = -90 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Test: vertical + panoramic",
            Frame = { "Testsensor vert" },
            Pan   = { "Omera-40 vert" },
        },
        {
            name = "Omera 33 vertical",
            Frame = { "Omera-33 vert" },
        },
        {
            name = "Omera 40 panoramic",
            Pan   = { "Omera-40 vert 2" },
        },
        {
            name = "KS-87B forward oblique",
            Frame = { "KS-87B fwd 45" },
        },
        {
            name = "CA-200 LOROP left",
            LOROP = { "CA-200-LOROP left 10" },
        },
        {
            name = "Presto Pod vertical",
            Frame = { "Presto-Pod vert" },
        },
        {
            name = "TARS low alt L/R",
            notes = "The real TARS has a forward-oblique and a mid-bay sensor, no low-altitude sensor; see sensors/TARS-LA.lua.",
            Frame = { "TARS-LA right 18", "TARS-LA left 18" },
        },
        {
            name = "TARS high alt L/R",
            Frame = { "TARS-HA right 18", "TARS-HA left 18" },
        },
        {
            name = "Red Baron pod",
            notes = "Red Baron was a Swedish/Danish pod (Danish F-16A from 1994).",
            Frame = { "F-95-Camera right 28.5", "F-95-Camera left 28.5", "F-95-Camera right 69.5", "F-95-Camera left 69.5" },
            IR    = { "IR-Line-Scanner vert" },
        },
    },

    -- info only, not used by the script
    description = "F-16C with a centreline recce pod: TARS (ANG), Red Baron (Danish F-16A) or DB-110 (Polish Block 52+)",
    reconVariant = "F-16C Block 30 with TARS (US ANG), F-16A with Red Baron / Orpheus / MRP pods (Denmark, Netherlands, Belgium), F-16C Block 52+ with DB-110 (Poland)",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "The F-16 never had a recce variant; it carried pods on the centreline and stayed fully armed. TARS: digital forward and mid-bay sensors on tape. Red Baron: four F95 cameras and an IR line scanner on film. DB-110: digital EO/IR long-range sensor with datalink.",
    operation = "TARS was controlled through the electronic-warfare management controls (countermeasures panel); in the interim pod the uncage button marked interesting frames. DB-110 is run from the MFD with planned targets, opportunity shots, in-flight image review and datalink.",
    notes = "The first six payloads are test payloads (fixture-recon-pass.lua uses 'Test: vertical + panoramic').",
    sources = {
        "https://www.f-16.net/f-16_versions_article24.html",
        "https://irp.fas.org/program/collect/tars.htm",
        "https://www.f-16.net/f-16-news-article2133.html",
    },
}
