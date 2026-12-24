-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
-- Aermacchi recce pod on the inner left wing pylon: forward, vertical, port and starboard Vinten 70 mm cameras.
Goldeneye.aircraft["MB-339A"] = {
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Forward",   -- Vinten pod: forward camera
        "Vertical",  -- Vinten pod: vertical camera
        "Left",      -- Vinten pod: left camera
        "Right",     -- Vinten pod: right camera
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["F-95-Camera fwd 15"] = { sensor = "F-95-Camera", position = { x = 0.5, y = -0.8, z = -1.5 }, yaw = 0, pitch = -15 },
        ["F-95-Camera vert"] = { sensor = "F-95-Camera", position = { x = 0, y = -0.8, z = -1.5 }, yaw = 0, pitch = -90 },
        ["F-95-Camera left 30"] = { sensor = "F-95-Camera", position = { x = 0, y = -0.8, z = -1.5 }, yaw = -90, pitch = -30 },
        ["F-95-Camera right 30"] = { sensor = "F-95-Camera", position = { x = 0, y = -0.8, z = -1.5 }, yaw = 90, pitch = -30 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Vinten pod (4x F95)",
            notes = "Camera directions from the pod cutaway; depression angles and lenses not sourced (forward 15, sides 30 deg down and 3 in lenses assumed).",
            Forward  = { "F-95-Camera fwd 15" },
            Vertical = { "F-95-Camera vert" },
            Left     = { "F-95-Camera left 30" },
            Right    = { "F-95-Camera right 30" },
        },
    },

    -- info only, not used by the script
    description = "MB-339A with the Aermacchi recce pod: four Vinten 70 mm cameras (forward, vertical, left, right)",
    reconVariant = "MB-339A with Aermacchi recce pod (Italian Air Force and others)",
    historical = "dedicated",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "An Aermacchi pod on the inner left wing pylon (station 3) with four high-speed Vinten 70 mm cameras of about 500 frames each, most likely F95 (Type 360), with pressurisation, lens heating and jettisonable window covers. The similar South African Impala pod had four Vinten 360 cameras (forward, port, starboard, down). In DCS the store 'Photo-Recon Pod (4*70mm Vinten Cameras)' exists on pylon 3 but does nothing.",
    operation = "Control panel on the right console of the front cockpit, camera trigger on the front stick.",
    notes = "The F-95 sensor file uses the RAF 1,000-frame magazine; this pod had about 500 frames per camera.",
    sources = {
        "https://storiadellefreccetricolori.it/pdf/MB339.pdf (pp. 51-52)",
        "https://mail.saairforce.co.za/the-airforce/weapons/81/f95-reconnaissance-pod",
        "https://forum.dcs.world/topic/358662-photo-recon-pod",
    },
}
Goldeneye.aircraft["MB-339APAN"] = Goldeneye.aircraft["MB-339A"]
