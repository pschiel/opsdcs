Goldeneye.sensors["N-9"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 11.7,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 8.6,              -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 0,            -- m, minimum slant range
    maxDistance = 3000,         -- m, maximum slant range
    frameCount = 600,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Type N-9 forward strike camera, 16 mm motion picture, 20-80 mm zoom; F-100D strike camera pod",
    details = "Motion-picture camera in the F-100D strike camera pod (under the left wing, not jettisonable), looking forward and 0-20 deg down (DCS default 5), zoom 20-80 mm (DCS default 50).",
    carriers = {
        "F-100D strike camera pod: forward camera",
    },
    operation = "DCS F-100D: starts with the bomb button and runs for the overrun time (0-30 s, default 10) after release; ground crew sets zoom and tilt. Records only in cockpit view; files saved at mission end.",
    output = "16 mm film (DCS: AVI video in Saved Games/DCS F-100D).",
    notes = "FOV for the 50 mm default on a 16 mm frame 10.26x7.49 mm (calc; 20 mm 28.8x21.2, 80 mm 7.3x5.4; film size inferred). Frame rate and magazine not found: frameCount, interval and maxDistance estimated (Goldeneye samples frames, not 16 fps).",
    sources = {
        "https://grinnellidesigns.github.io/f-100d-manual/Strike%20Camera/strike_camera.html",
    },
}
