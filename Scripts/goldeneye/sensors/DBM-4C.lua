Goldeneye.sensors["DBM-4C"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 28.8,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 21.2,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 0,            -- m, minimum slant range
    maxDistance = 3000,         -- m, maximum slant range
    frameCount = 600,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "DBM-4C aft strike camera, 16 mm motion picture, 17-68 mm zoom; F-100D strike camera pod, looks back for BDA",
    details = "16 mm internally loaded reel motion-picture camera in the F-100D strike camera pod, looking aft and down 0-25 deg (DCS default 15) or 45-60 deg (default 45), zoom 17-68 mm (DCS default 20).",
    carriers = {
        "F-100D strike camera pod: aft camera",
    },
    operation = "DCS F-100D: starts with the bomb button after the start delay (0-30 s, default 5); ground crew sets zoom and tilt. Records only in cockpit view; files saved at mission end.",
    output = "16 mm film (DCS: AVI video in Saved Games/DCS F-100D).",
    notes = "FOV for the 20 mm default on a 16 mm frame 10.26x7.49 mm (calc; 17 mm 33.6x24.8, 68 mm 8.6x6.3). Frame rate and magazine not found: frameCount, interval and maxDistance estimated.",
    sources = {
        "https://grinnellidesigns.github.io/f-100d-manual/Strike%20Camera/strike_camera.html",
    },
}
