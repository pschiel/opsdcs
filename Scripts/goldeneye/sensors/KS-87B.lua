Goldeneye.sensors["KS-87B"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 73.7,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 73.7,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1524,         -- m, minimum slant range
    maxDistance = 3048,         -- m, maximum slant range
    frameCount = 2400,          -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = "flash",            -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "KS-87B frame camera, 4.5 in square frames on 5 in film, 3 in lens, forward oblique station in the RF-4 nose",
    details = "Medium-size film frame camera (Chicago Aerial Industries, later Recon/Optical) behind a flat window: 4.5x4.5 in frames on 5 in roll film, screw-on lens cones (1.75, 3, 6, 12, 18 in). The standard Western tactical frame camera from the 1960s on.",
    carriers = {
        "RF-4C/E/B: station 1 forward oblique or vertical, station 2 side oblique or 3-camera fan, station 3 split verticals",
        "Luftwaffe RF-4E: 5x KS-87B",
        "RF-5E Tigereye: nose",
        "F-14 TARPS pod: forward bay, vertical or forward oblique",
        "RF-101B/C, C-26, OC-135B",
    },
    operation = "Selected from the recce controls; mount angle set on the ground (RF-4C) or from the cockpit (RF-4B). V/H drives the cycle rate and image-motion compensation; exposure automatic; data block on the film (details unconfirmed).",
    output = "5 in film, roughly 1,200 frames per 500 ft load; in Vietnam processed in mobile vans right after landing.",
    notes = "FOV for the 3 in lens (calc; 6 in: 41.1, 12 in: 21.2 deg). frameCount not sourced (a 500 ft load gives roughly 1,200 frames, magazine sizes vary). Ranges and interval not sourced.",
    sources = {
        "https://www.nationalmuseum.af.mil/Visit/Museum-Exhibits/Fact-Sheets/Display/Article/579605/optical-reconnaissance-cameras",
        "https://hikokikumo.sakuraweb.com/AT-RF4-Equipment-001.htm",
        "https://www.aircraftinformation.info/JB_AIF/usaf_fighters/f4_9.html",
    },
}
