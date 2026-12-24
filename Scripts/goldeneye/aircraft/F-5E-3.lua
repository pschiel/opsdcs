-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["F-5E-3"] = {
    -- gun ammunition of the empty loadout; the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.M39_20_HEI_T"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Forward",   -- station 1: forward oblique camera
        "Left",      -- station 2: left camera
        "Right",     -- station 3: right camera
        "Vertical",  -- vertical camera; RF-5E pallets: panoramic cameras and IR line scanner
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["KS-92 vert"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-92 left 56"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -56 },
        ["KS-92 right 56"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0.3 }, yaw = 90, pitch = -56 },
        ["KS-92 fwd 20"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0 }, yaw = 0, pitch = -20 },
        ["KS-92 left 15"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -15 },
        ["KS-92 right 15"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0.3 }, yaw = 90, pitch = -15 },
        ["KS-92 left 73"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -73 },
        ["KS-92 right 73"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0.3 }, yaw = 90, pitch = -73 },
        ["KS-92 left 65"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -65 },
        ["KS-92 right 65"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0.3 }, yaw = 90, pitch = -65 },
        ["KS-92 left 83"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -83 },
        ["KS-92 right 83"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0.3 }, yaw = 90, pitch = -83 },
        ["KS-92 left 45"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -45 },
        ["KS-92-F1.75 left 27"] = { sensor = "KS-92-F1.75", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -27 },
        ["KS-92-F1.75 right 27"] = { sensor = "KS-92-F1.75", position = { x = 6, y = -0.4, z = 0.3 }, yaw = 90, pitch = -27 },
        ["KS-92 left 5"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = -0.3 }, yaw = -90, pitch = -5 },
        ["KS-92 right 5"] = { sensor = "KS-92", position = { x = 6, y = -0.4, z = 0.3 }, yaw = 90, pitch = -5 },
        ["KS-87B fwd 16"] = { sensor = "KS-87B", position = { x = 7, y = -0.3, z = 0 }, yaw = 0, pitch = -16 },
        ["KA-95 vert"] = { sensor = "KA-95", position = { x = 6, y = -0.5, z = 0 }, yaw = 0, pitch = -90 },
        ["KA-56E vert"] = { sensor = "KA-56E", position = { x = 5.5, y = -0.5, z = 0 }, yaw = 0, pitch = -90 },
        ["IR-Line-Scanner vert"] = { sensor = "IR-Line-Scanner", position = { x = 5, y = -0.5, z = 0 }, yaw = 0, pitch = -90 },
        ["KA-93A vert"] = { sensor = "KA-93A", position = { x = 6, y = -0.5, z = 0 }, yaw = 0, pitch = -90 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Vert, L/R 56",
            Left     = { "KS-92 left 56" },
            Right    = { "KS-92 right 56" },
            Vertical = { "KS-92 vert" },
        },
        {
            name = "Fwd 20, L/R 15",
            Forward = { "KS-92 fwd 20" },
            Left    = { "KS-92 left 15" },
            Right   = { "KS-92 right 15" },
        },
        {
            name = "Fwd 20, L/R 73",
            Forward = { "KS-92 fwd 20" },
            Left    = { "KS-92 left 73" },
            Right   = { "KS-92 right 73" },
        },
        {
            name = "Fwd 20, L/R 65",
            Forward = { "KS-92 fwd 20" },
            Left    = { "KS-92 left 65" },
            Right   = { "KS-92 right 65" },
        },
        {
            name = "Fwd 20, L/R 83",
            Forward = { "KS-92 fwd 20" },
            Left    = { "KS-92 left 83" },
            Right   = { "KS-92 right 83" },
        },
        {
            name = "Vertical",
            Vertical = { "KS-92 vert" },
        },
        {
            name = "Left 45",
            Left = { "KS-92 left 45" },
        },
        {
            name = "Forward 20 + vertical",
            Forward  = { "KS-92 fwd 20" },
            Vertical = { "KS-92 vert" },
        },
        {
            name = "Fwd 20, wide L/R 27",
            Forward = { "KS-92 fwd 20" },
            Left    = { "KS-92-F1.75 left 27" },
            Right   = { "KS-92-F1.75 right 27" },
        },
        {
            name = "Fwd 20, L/R 5",
            Forward = { "KS-92 fwd 20" },
            Left    = { "KS-92 left 5" },
            Right   = { "KS-92 right 5" },
        },
        {
            name = "RF-5E pallet 1",
            notes = "Pallet contents from secondary sources; KS-87 lens and forward depression not sourced (KS-87B 3 in, 16 deg assumed); IR-Line-Scanner stands in for the RS-710E.",
            Forward  = { "KS-87B fwd 16" },
            Vertical = { "KA-95 vert", "KA-56E vert", "IR-Line-Scanner vert" },
        },
        {
            name = "RF-5E pallet 2",
            Vertical = { "KA-93A vert", "KA-56E vert" },
        },
    },

    -- info only, not used by the script
    description = "F-5E as the RF-5A / RF-5E Tigereye: camera nose with several film cameras",
    reconVariant = "RF-5A (camera nose, many air forces), CF-5A/NF-5A recce nose (Canada, Netherlands), RF-5E Tigereye/Tigergazer (palletized nose: Malaysia, Saudi Arabia, Taiwan)",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "RF-5A and CF-5A: a nose with 70 mm film cameras at forward, left, right and vertical stations, set on the ground in several arrangements. RF-5E: interchangeable pallets (KS-87 forward oblique, KA-95 and KA-56 panoramic, IR line scanner; or KA-93 high-altitude panoramic; or a LOROP camera).",
    operation = "CF-5A: CAMERA CONTROL panel on the left console with MASTER (OFF/MAN/4 FPS), MODE (DAY/OFF/NIGHT), a five-way camera select stick (LEFT/RIGHT/FWD/ALL, push for vertical), OPERATION STICK/CONT, groundspeed and height windows with knobs and a height scale x1/x10/x100, frames-remaining counters, DULL and FREE RUN lights, camera lights on the main panel and a camera button on the stick. RF-5E: the mission computer ran the cameras automatically from INS speed and radar altitude, a video viewfinder showed the ground, the HUD gave cues for opportunity runs.",
    notes = "KS-92 confirmed for the RF-5A, which had four cameras (forward oblique plus trimetrogon left/vertical/right, or split vertical, six basic configurations). Do not model the RF-5A on the CF-5A's three-camera nose.",
    sources = {
        "CF-5A operating instructions EO 05-205A-1 pp. 1-21-1 to 1-21-6 (local scan)",
        "https://www.youtube.com/watch?v=p9GkWsvw48M",
    },
}
