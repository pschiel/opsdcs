-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["MiG-21Bis"] = {
    -- gun ammunition of the empty loadout (from dcs.log refusals); the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.GSH_23_HE"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Main",     -- container D, variant switch: 4x AFA-39 (2 vertical, left, right) or slit camera + left/right
        "Forward",  -- container D, forward pair switch: 2x AFA-39 forward obliques
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["AFA-A-39 vert"] = { sensor = "AFA-A-39", position = { x = -1, y = -1, z = -0.1 }, yaw = 0, pitch = -90 },
        ["AFA-A-39 vert 2"] = { sensor = "AFA-A-39", position = { x = -1, y = -1, z = 0.1 }, yaw = 0, pitch = -90 },
        ["AFA-A-39 left 45"] = { sensor = "AFA-A-39", position = { x = -1, y = -1, z = -0.2 }, yaw = -90, pitch = -45 },
        ["AFA-A-39 right 45"] = { sensor = "AFA-A-39", position = { x = -1, y = -1, z = 0.2 }, yaw = 90, pitch = -45 },
        ["AFA-A-39 fwd-left 20"] = { sensor = "AFA-A-39", position = { x = 1, y = -1, z = -0.2 }, yaw = -27, pitch = -20 },
        ["AFA-A-39 fwd-right 20"] = { sensor = "AFA-A-39", position = { x = 1, y = -1, z = 0.2 }, yaw = 27, pitch = -20 },
        ["AShchAFA-5M vert"] = { sensor = "AShchAFA-5M", position = { x = 0, y = -1, z = 0 }, yaw = 0, pitch = -90 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Pod D: 4x AFA-39",
            notes = "Pod D: 4x AFA-39 (vertical + side)",
            Main    = { "AFA-A-39 vert", "AFA-A-39 vert 2", "AFA-A-39 left 45", "AFA-A-39 right 45" },
        },
        {
            name = "Pod D: 4x AFA-39 + fwd",
            notes = "Pod D: 4x AFA-39 + forward pair",
            Main    = { "AFA-A-39 vert", "AFA-A-39 vert 2", "AFA-A-39 left 45", "AFA-A-39 right 45" },
            Forward = { "AFA-A-39 fwd-left 20", "AFA-A-39 fwd-right 20" },
        },
        {
            name = "Pod D: slit + side",
            notes = "Pod D: slit camera + 2 side AFA-39",
            Main    = { "AShchAFA-5M vert", "AFA-A-39 left 45", "AFA-A-39 right 45" },
        },
        {
            name = "Pod D: slit + side + fwd",
            notes = "Pod D: slit camera + side + forward pair",
            Main    = { "AShchAFA-5M vert", "AFA-A-39 left 45", "AFA-A-39 right 45" },
            Forward = { "AFA-A-39 fwd-left 20", "AFA-A-39 fwd-right 20" },
        },
    },

    -- info only, not used by the script
    description = "MiG-21bis as the MiG-21R: centreline recce container D (cameras), N (night), R (ELINT) or T (TV)",
    reconVariant = "MiG-21R (Izdeliye 94R), Warsaw Pact and others",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "The MiG-21R carried one of several centreline containers: D (day: six A-39 cameras, 2 forward-oblique, 2 vertical, 2 side-oblique, plus the AShchAFA-5M slit camera), N (night: UA-47 camera with flares), R (Romb ELINT plus one A-39) or T (TV with datalink). The containers were MiG-21R-specific.",
    operation = "A control box under the windshield arch above the gunsight, one version per container. D box: altitude selector 0.2-10 km that sets the frame interval (0.7-16 s), variant switch (4x A-39 or slit camera + 2 side A-39), separate switch for the forward pair, camera heating, pod/radar selector (not both), run switch, status lights blinking while the cameras work, hatches-open light, plus RWR, flare controls and a tape recorder. AP-155 autopilot for low-level runs.",
    notes = "Forward pair angles (27 deg out, 20 deg down) not sourced; side-oblique depression not sourced (45 deg assumed).",
    sources = {
        "Samolot MiG-21R - Metodyka szkolenia lotniczego cz. II (1980), sect. 2.1 (local scan)",
        "http://www.16va.be/page_control_boxes_mig-21r_eng.html",
        "https://www.16va.be/3.4_la_reco_part1_eng.html",
    },
}
