Goldeneye.sensors["KS-92"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 41,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 41,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1,            -- m, minimum slant range
    maxDistance = 5000,         -- m, maximum slant range
    frameCount = 500,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "RF-5A nose: KS-92 70 mm frame camera, 3 in lens, 500 frames, forward/side oblique or vertical",
    details = "70 mm pulse-operated frame camera (J.A. Maurer KS-92A): 57x57 mm frames, 100 ft magazine with about 500 frames, own light sensor and automatic exposure, lens cones 1.75, 3, 6 and 12 in. Low and medium altitude.",
    carriers = {
        "RF-5A nose: four cameras (forward oblique, trimetrogon left/vertical/right, or split vertical; six basic configurations); Iran, Greece, Morocco, Norway, South Korea, South Vietnam, Thailand, Turkey",
        "Spanish SRF-5A",
    },
    operation = "RF-5A controls not found. The similar Canadian CF-5A: camera control panel on the left console (MASTER, MODE DAY/NIGHT, camera select stick, STICK/CONT, groundspeed and height knobs, frames-remaining counters), camera button on the stick, no viewfinder.",
    output = "70 mm film, squadron photo lab. All four cameras reloaded in 5 minutes.",
    notes = "FOV for the 3 in lens (calc; 6 in: 21, 12 in: 10.7 deg). frameCount from the 100 ft magazine. Ranges and interval not sourced.",
    sources = {
        "https://www.joebaugher.com/usaf_fighters/f5_4.html",
    },
}
