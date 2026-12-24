Goldeneye.sensors["KS-127A"] = {
    type = "LOROP",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 3.9,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 3.9,              -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 3048,         -- m, minimum slant range
    maxDistance = 50000,        -- m, maximum slant range
    frameCount = 350,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "KS-127A 66 in LOROP camera inside the RF-4 nose, one side oblique, stand-off photos 50+ km from 35-40,000 ft",
    details = "66 in (1,676 mm) f/8 long-range oblique film camera by CAI with folded optics, fitting inside an unmodified RF-4 nose (stations 2 and 3). Stabilized scan head pointed remotely by the crew; automatic temperature, focus and exposure. About 50 cm detail from 40,000 ft at roughly 50 km.",
    carriers = {
        "RF-4C (24 aircraft, e.g. Alabama ANG in Desert Shield): nose stations 2 and 3, left or right window chosen before the mission",
        "RF-4E (Greece, Japan)",
    },
    operation = "Crew points the stabilized head remotely from the cockpit (exact controls unconfirmed); focus and exposure automatic.",
    output = "5 in film frames (format unconfirmed), ground processed.",
    notes = "FOV: 4.5 in frame at 66 in (calc, frame size unconfirmed; the similar KA-102A is stated as 3.9 deg). Not in the G-139 pod (that carried the HIAC-1). Ranges, frameCount and interval not sourced.",
    sources = {
        "https://doi.org/10.1117/12.959259",
        "https://www.aircraftinformation.info/JB_AIF/usaf_fighters/f4_9.html",
        "https://hikokikumo.sakuraweb.com/AT-RF4-Equipment-001.htm",
    },
}
