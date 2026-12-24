-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["L-39ZA"] = {
    -- gun ammunition of the empty loadout; the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.GSH23_23_HE_T"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Pod",  -- PFK-5 photo pod: AFA-39 vertical camera
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["AFA-A-39 vert"] = { sensor = "AFA-A-39", position = { x = 0, y = -1, z = -1.5 }, yaw = 0, pitch = -90 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "PFK-5 photo pod (AFA-39)",
            notes = "Number and direction of the cameras not sourced: assumed one vertical AFA-39.",
            Pod = { "AFA-A-39 vert" },
        },
    },

    -- info only, not used by the script
    description = "L-39ZA with the PFK-5 photo container on the left inner pylon (AFA-39 cameras)",
    reconVariant = "L-39 with PFK-5 photo pod (Czechoslovakia; shown at Le Bourget 1977); L-39C recce trial with 4x AFA-39",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "A pylon-mounted photo container with AFA-39 film cameras, used for light reconnaissance and training.",
    operation = "Not documented.",
    notes = "Pod contents only partly sourced.",
    sources = {
        "DCS L-39 manual, History chapter",
    },
}
Goldeneye.aircraft["L-39C"] = Goldeneye.aircraft["L-39ZA"]
