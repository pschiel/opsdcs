Goldeneye.sensors["TARS-LA"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 138,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 80,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 80,           -- m, minimum slant range
    maxDistance = 701,          -- m, maximum slant range
    frameCount = 12000,         -- frames per film
    frameInterval = 0.3,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "TARS forward framing sensor: 25 MP digital KS-87 derivative, forward oblique, recorded to tape, daytime",
    details = "TARS (Theater Airborne Reconnaissance System) is a digital, film-free centreline pod on Air National Guard F-16C Block 30s, built on the Terma MRP pod body. Its forward bay holds a Recon/Optical CA-260/25A, a KS-87 converted to a 25-megapixel sensor, looking forward-oblique at 2-3 frames/s.",
    carriers = {
        "F-16C/D Block 30 (ANG, from 1998-99), Egypt: centreline pod",
    },
    operation = "Controlled through the F-16's electronic-warfare management controls. In the interim pod the pilot marked interesting frames with the uncage button. INS, radar altimeter and GPS data are stored with each image. No live image display in the baseline pod.",
    output = "Digital frames on tape (about 12,000 images), exploited at a squadron ground station within hours of landing; datalink was a growth option.",
    notes = "TARS has no low-altitude sensor; 138x80 resembles the ATARS (F/A-18D) low-altitude sensor and has no source. frameCount: about 12,000 images on tape (interim pod). Better named TARS forward (this) and TARS MAEO (mid bay). FOV and ranges not sourced.",
    sources = {
        "https://www.thefreelibrary.com/Pods+are+filling+manned+tactical+reconnaissance+roles.+(Recce+Pieces).-a088252789",
        "https://www.globalsecurity.org/intell/systems/tars.htm",
        "https://www.f-16.net/f-16_versions_article24.html",
    },
}
