Goldeneye.sensors["KA-99"] = {
    type = "Panoramic",         -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 180,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 28.1,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 152,          -- m, minimum slant range
    maxDistance = 6000,         -- m, maximum slant range
    frameCount = 750,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Fairchild KA-99 9 in panoramic camera: 180° horizon-to-horizon scan on 5 in film, F-14 TARPS center bay",
    details = "Low/medium-altitude panoramic camera: 9 in lens, 180 deg scan across the track, 5 in film, about 2,000 ft per load. Modes CTR (55 % overlap at nadir), LEFT and RIGHT (focus 30 deg below the horizon to that side). Autofocus down to 500 ft; external tanks block part of the scan. Later replaced by the KS-153A with a 24 in lens for longer stand-off.",
    carriers = {
        "F-14A/B/D TARPS pod: center bay",
    },
    operation = "RIO TARPS panel: PAN switch BIT/OFF/CTR/LEFT/RIGHT, PAN status light and frame counter; run with the FILM switch (MARK/RUN) or the pilot's bomb button. DCS simulates it with 750 frames at one frame per second.",
    output = "5 in panoramic negatives, read in the carrier's intelligence centre (CVIC).",
    notes = "horizFOV sourced; vertFOV 2*atan(2.25/9) (calc, 4.5 in film width assumed). frameCount and interval as in DCS. minDistance from the 500 ft autofocus limit; maxDistance estimated. LEFT/RIGHT modes not modelled.",
    sources = {
        "NAVAIR 01-F14AAP-1 F-14B NATOPS, chapter 24: https://server.3rd-wing.net/public/Bureau_VF31/Docs%20F-14%20r%C3%A9el/NAVAIR%2001-F14AAP-1%20-%20NATOPS%20Flight%20Manual%20-%20F-14B.pdf",
        "https://en.wikipedia.org/wiki/Tactical_Airborne_Reconnaissance_Pod_System",
        "DCS F-14 manual pp. 432-435",
    },
}
