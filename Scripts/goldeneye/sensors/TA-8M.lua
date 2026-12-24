Goldeneye.sensors["TA-8M"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 44,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 44,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 30,           -- m, minimum slant range
    maxDistance = 1500,         -- m, maximum slant range
    frameCount = 675,           -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Oude Delft TA-8M 70 mm camera in the Orpheus pod, 70 mm lens (rear pair also 100 or 150 mm)",
    details = "Almost identical to the TA-7M: 70 mm film, 57x57 mm frames, automatic iris, 1/376-1/7500 s, film speed driven by V/H. Orpheus pod: nose camera and front left/right pair with 70 mm lenses, rear left/right pair with 70, 100 or 150 mm. Best results at 30-500 m, 500-1100 km/h.",
    carriers = {
        "Orpheus pod (Oude Delft/Fokker/NLR), centreline: RF-104G (Netherlands, 306 Sqn, from 1974), later F-16A",
    },
    operation = "Runs fully automatically when the pilot switches cameras and/or the scanner on at a cockpit control panel.",
    output = "70 mm film, 45 m cassette per sensor, about 4 m used per target.",
    notes = "FOV 70 mm lens on 57 mm frames (calc; 100 mm 31.8, 150 mm 21.5). frameCount from 45 m film (calc, perforation pitch assumed). maxDistance and interval estimated.",
    sources = {
        "historicalfighters.com/systems/orpheus-recce-system/",
    },
}
