Goldeneye.sensors["KS-87D"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 41.1,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41.1,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 230,          -- m, minimum slant range
    maxDistance = 3048,         -- m, maximum slant range
    frameCount = 2700,          -- frames per film
    frameInterval = 1,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "KS-87D frame camera with 6 in lens in the F-14 TARPS forward bay, vertical or 16° forward oblique",
    details = "The KS-87 frame camera (4.5x4.5 in frames on 5 in film) with a 6 in lens in a two-position mount: vertical, or forward oblique depressed 16 deg, about 15 s to swing between them. In the forward position the top of the frame is near the horizon, so it also traces the flight path.",
    carriers = {
        "F-14A/B/D TARPS pod: forward bay",
    },
    operation = "RIO TARPS panel: FRAME switch OFF/VERT/FWD, FRAME and MOUNT lights, frame counter. DCS: FRAME switch VERT/FWD (forward modelled at 45 deg), 2,700 frames at one per second.",
    output = "4.5 in square negatives.",
    notes = "FOV: 6 in lens on 4.5 in frames (calc). frameCount and interval as in DCS (real magazine not found). minDistance uncertain, maxDistance as the KS-87B.",
    sources = {
        "NAVAIR 01-F14AAP-1 F-14B NATOPS, chapter 24",
        "https://en.wikipedia.org/wiki/Tactical_Airborne_Reconnaissance_Pod_System",
        "DCS F-14 manual pp. 432-435",
    },
}
