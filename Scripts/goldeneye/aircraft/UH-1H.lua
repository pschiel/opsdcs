-- Mount orientation: yaw right positive, pitch up positive (deg).
Goldeneye.aircraft["UH-1H"] = {
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Frame",  -- KS-87B in the left door; test sensor
        "Pan",    -- test: Omera 40 panoramic camera
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["Testsensor vert"] = { sensor = "Testsensor", position = { x = 0, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["Omera-40 vert"] = { sensor = "Omera-40", position = { x = 0, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-87B left 30"] = { sensor = "KS-87B", position = { x = 0, y = 0, z = -1 }, yaw = -90, pitch = -30 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Test: vertical + panoramic",
            Frame = { "Testsensor vert" },
            Pan   = { "Omera-40 vert" },
        },
        {
            name = "KS-87B door, left oblique",
            Frame = { "KS-87B left 30" },
        },
    },
}
