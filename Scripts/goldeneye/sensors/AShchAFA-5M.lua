Goldeneye.sensors["AShchAFA-5M"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 80.7,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 49,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 90,           -- m, minimum slant range
    maxDistance = 1200,         -- m, maximum slant range
    frameCount = 200,           -- frames per film
    frameInterval = 0.7,        -- s between frames
    night = "flash",            -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Soviet AShchAFA-5M twin-lens 200 mm slit camera: continuous 81° strip on 19 cm film, 90-1200 m, MiG-21R pod D",
    details = "Automatic slit (strip) camera: film moves continuously past a fixed slit at the speed of the image, so it records one continuous strip of the route, no frames and no shutter. Two 200 mm f/6.3 lenses, together 80.7 deg across the track; film 19 cm x 28.5 m at 30-300 mm/s; 500-1500 km/h, 90-1200 m; swath 1.7 x height.",
    carriers = {
        "MiG-21R pod D: behind the forward A-39 pair (two rectangular windows)",
        "Tu-95MR (AShchAFA-5 family)",
    },
    operation = "Selected on the pod D variant switch (slit camera + 2 side A-39); the hatches open and the run switch starts it. Its command unit sets the film speed (V/H) with an altitude-correction block.",
    output = "One continuous film strip, roughly 95-950 s of route depending on film speed.",
    notes = "horizFOV, minDistance and maxDistance from the Polish manual. A slit camera has no along-track FOV: vertFOV 49, frameCount and interval are stand-ins until strips are modelled.",
    sources = {
        "Samolot MiG-21R - Metodyka szkolenia lotniczego cz. II (1980), table 2.2 (local scan)",
        "https://www.photohistory.ru/1275974631909672.html",
    },
}
