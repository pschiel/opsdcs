-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["F-4E-45MC"] = {
    -- gun ammunition of the empty loadout; the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["supply.shells.1"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    -- (RF-4 nose: 5 sensor groups, IR line scanner and SLAR share station 4)
    stations = {
        "Forward",  -- station 1: forward oblique KS-87, nose window
        "Low",      -- station 2: left/right obliques, low-altitude KA-56 panoramic
        "High",     -- station 3: split verticals, high-altitude panoramic (KA-91/KA-93), KS-127A LOROP
        "Sensors",  -- IR line scanner behind the nose gear, SLAR along the lower nose, ASTAC ELINT pod
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["KS-87B fwd 23.5"] = { sensor = "KS-87B", position = { x = 7, y = -0.5, z = 0 }, yaw = 0, pitch = -23.5 },
        ["KS-87B left 30"] = { sensor = "KS-87B", position = { x = 6, y = -0.5, z = -0.5 }, yaw = -90, pitch = -30 },
        ["KS-87B right 30"] = { sensor = "KS-87B", position = { x = 6, y = -0.5, z = 0.5 }, yaw = 90, pitch = -30 },
        ["KA-56E vert"] = { sensor = "KA-56E", position = { x = 6, y = -0.8, z = 0 }, yaw = 0, pitch = -90 },
        ["AAD-5 vert"] = { sensor = "AAD-5", position = { x = 3, y = -1, z = 0 }, yaw = 0, pitch = -90 },
        ["AN-APD-11 left 4.5"] = { sensor = "AN-APD-11", position = { x = 4, y = -0.8, z = -0.6 }, yaw = -90, pitch = -4.5 },
        ["AN-APD-11 right 4.5"] = { sensor = "AN-APD-11", position = { x = 4, y = -0.8, z = 0.6 }, yaw = 90, pitch = -4.5 },
        ["KS-87B left 37.5"] = { sensor = "KS-87B", position = { x = 6, y = -0.5, z = -0.5 }, yaw = -90, pitch = -37.5 },
        ["KS-87B right 37.5"] = { sensor = "KS-87B", position = { x = 6, y = -0.5, z = 0.5 }, yaw = 90, pitch = -37.5 },
        ["KS-87B vert"] = { sensor = "KS-87B", position = { x = 6, y = -0.8, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-87B vert 2"] = { sensor = "KS-87B", position = { x = 5, y = -0.8, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-87B fwd 43.5"] = { sensor = "KS-87B", position = { x = 7, y = -0.5, z = 0 }, yaw = 0, pitch = -43.5 },
        ["KS-87B left 15"] = { sensor = "KS-87B", position = { x = 6, y = -0.5, z = -0.5 }, yaw = -90, pitch = -15 },
        ["KS-87B right 15"] = { sensor = "KS-87B", position = { x = 6, y = -0.5, z = 0.5 }, yaw = 90, pitch = -15 },
        ["KA-91 vert"] = { sensor = "KA-91", position = { x = 5, y = -0.8, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-87B left 5"] = { sensor = "KS-87B", position = { x = 6, y = -0.5, z = -0.5 }, yaw = -90, pitch = -5 },
        ["KA-93A vert"] = { sensor = "KA-93A", position = { x = 5, y = -0.8, z = 0 }, yaw = 0, pitch = -90 },
        ["KS-127A left 11"] = { sensor = "KS-127A", position = { x = 5, y = -0.5, z = -0.5 }, yaw = -90, pitch = -11 },
        ["ASTAC pod"] = { sensor = "ASTAC", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = 0 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Low altitude",
            Forward = { "KS-87B fwd 23.5" },
            Low     = { "KS-87B left 30", "KS-87B right 30", "KA-56E vert" },
            Sensors = { "AAD-5 vert", "AN-APD-11 left 4.5", "AN-APD-11 right 4.5" },
        },
        {
            name = "Medium altitude",
            Forward = { "KS-87B fwd 23.5" },
            Low     = { "KS-87B left 37.5", "KS-87B right 37.5" },
            High    = { "KS-87B vert", "KS-87B vert 2" },
            Sensors = { "AAD-5 vert", "AN-APD-11 left 4.5", "AN-APD-11 right 4.5" },
        },
        {
            name = "Steep fwd, flat sides",
            Forward = { "KS-87B fwd 43.5" },
            Low     = { "KS-87B left 15", "KS-87B right 15" },
            High    = { "KS-87B vert", "KS-87B vert 2" },
            Sensors = { "AAD-5 vert", "AN-APD-11 left 4.5", "AN-APD-11 right 4.5" },
        },
        {
            name = "High alt KA-91",
            High    = { "KA-91 vert" },
            Sensors = { "AAD-5 vert", "AN-APD-11 left 4.5", "AN-APD-11 right 4.5" },
        },
        {
            name = "High alt KA-93A",
            notes = "No source shows the KA-93 on the RF-4 (RF-5E, F-111C).",
            Low     = { "KS-87B left 5" },
            High    = { "KA-93A vert" },
            Sensors = { "AAD-5 vert", "AN-APD-11 left 4.5", "AN-APD-11 right 4.5" },
        },
        {
            name = "LOROP KS-127A",
            notes = "KS-127A sits in the nose, looking out one side window chosen before the mission (not in a pod).",
            Forward = { "KS-87B fwd 43.5" },
            Low     = { "KS-87B left 15", "KS-87B right 15" },
            High    = { "KS-87B vert", "KS-87B vert 2", "KS-127A left 11" },
            Sensors = { "AAD-5 vert", "AN-APD-11 left 4.5", "AN-APD-11 right 4.5" },
        },
        {
            name = "ELINT (ASTAC)",
            notes = "ASTAC is documented on the Japanese RF-4E/EJ only.",
            Sensors = { "ASTAC pod" },
        },
    },

    -- info only, not used by the script
    description = "F-4E as the RF-4C/RF-4E Phantom: camera nose with three stations, IR line scanner and side-looking radar",
    reconVariant = "RF-4C (USAF), RF-4E (Luftwaffe, Greece, Turkey, Japan, Israel), RF-4B (USMC)",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "The RF-4 replaced the radar with a camera nose: station 1 forward oblique or vertical (KS-87), station 2 low-altitude panoramic or a fan of KS-87 (KA-56), station 3 high-altitude panoramic (KA-91) or split verticals; an IR line scanner behind the nose gear, a side-looking radar along the lower nose (APQ-102, APD-10/11) and photoflash cartridges for night. Some carried the KS-127A LOROP camera inside the nose.",
    operation = "Pilot: recon control panel on the main panel (selector OFF/STA 1/STA 2/BOTH/RSO SELECT/FILM EJECT, master operate button, flashing operate lights, mount knobs, film counter), stick trigger for extra pictures, a downward viewfinder with drift scale and a moving grid to check V/H, a canopy-rail oblique sight. Back seat (RSO/WSO): camera select buttons with green select and amber fail lights, DAY/OFF/NIGHT L/NIGHT R, flash cartridge count, overlap 12/56 %, cloud cover, window defog, film counters, data block (time, position, altitudes, heading, attitude) on every frame. RF-4B NATOPS; RF-4C/E similar.",
    notes = "IR line scanner: AN/AAD-5 as on the German and Japanese RF-4E (the RF-4C used the AN/AAS-18, see sensors/AAS-18.lua).",
    sources = {
        "RF-4B NATOPS NAVWEPS 01-245FDC-1 pp. 1-127 to 1-143 (local scan)",
        "https://www.aircraftinformation.info/JB_AIF/usaf_fighters/f4_9.html",
        "https://hikokikumo.sakuraweb.com/AT-RF4-Equipment-001.htm",
    },
}
