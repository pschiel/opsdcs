Goldeneye.sensors["TARS-HA"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 22,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 22,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1737,         -- m, minimum slant range
    maxDistance = 10058,        -- m, maximum slant range
    frameCount = 12000,         -- frames per film
    frameInterval = 0.3,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "TARS mid-bay MAEO: 12 in digital electro-optical sensor, vertical or side oblique from 15,000 ft and up, daytime",
    details = "Mid bay of the F-16 TARS pod: Lockheed Martin Fairchild MAEO (Medium Altitude Electro-Optical, from the ATARS program), 12 in focal length, vertical or side oblique, used above 15,000 ft. Requirement: NIIRS 5 at 30,000 ft slant range. 129 lb.",
    carriers = {
        "F-16C/D Block 30 (ANG), Egypt: TARS centreline pod",
    },
    operation = "Same pod controls as the forward sensor (electronic-warfare management controls); MAEO could be steered to target coordinates independently of the flight path in ATARS.",
    output = "Digital frames on tape, exploited at the squadron ground station.",
    notes = "22x22 fits a CA-260 with a 6 in lens (about 22.5 deg, sensor size assumed); no MAEO FOV found. frameCount: about 12,000 images on tape. Ranges not sourced.",
    sources = {
        "https://www.thefreelibrary.com/Pods+are+filling+manned+tactical+reconnaissance+roles.+(Recce+Pieces).-a088252789",
        "https://janes.migavia.com/usa/lockheed-martin/f-16.html",
    },
}
