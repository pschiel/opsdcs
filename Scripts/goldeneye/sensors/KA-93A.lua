Goldeneye.sensors["KA-93A"] = {
    type = "Panoramic",         -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 145,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 10.7,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1524,         -- m, minimum slant range
    maxDistance = 9144,         -- m, maximum slant range
    frameCount = 1296,          -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "KA-93 24 in prism panoramic camera, 145° sector scan on 5 in film, RF-5E Tigereye pallet 2, high altitude",
    details = "Compact CAI prism-scanning panoramic camera: 24 in lens, 5 in film, sector scan of about 145 deg, forward motion compensation and autofocus; 60x4.5 in negatives.",
    carriers = {
        "RF-5E Tigereye: nose pallet 2 (with KA-56E)",
        "F-111C (RAAF), Ryan 124I drone",
    },
    operation = "RF-5E: the mission computer runs the cameras automatically with speed from the INS and height from the radar altimeter. The pilot selects overfly, left oblique or right oblique. A video viewfinder (visible and IR) shows the ground below; the HUD gives time, speed and heading for manual runs on targets of opportunity.",
    output = "Long panoramic negatives; Saudi RF-5Es had portable processing and interpretation vans carried by C-130.",
    notes = "FOV: about 145 deg scan (Northrop engineer), along track 10.7 deg (calc, 24 in lens on 4.5 in film). No source for RF-4 use. Ranges, frameCount and interval not sourced.",
    sources = {
        "https://doi.org/10.1117/12.954824",
        "https://doi.org/10.1117/12.932759",
        "https://www.youtube.com/watch?v=p9GkWsvw48M",
    },
}
