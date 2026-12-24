Goldeneye.sensors["AFA-A-39"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 43.7,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 38.7,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 500,          -- m, minimum slant range
    maxDistance = 5000,         -- m, maximum slant range
    frameCount = 200,           -- frames per film
    frameInterval = 0.7,        -- s between frames
    night = "flash",            -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Soviet A-39 frame camera, 100 mm lens, 70x80 mm on 80 mm film, 200 frames; MiG-21R pod D vertical, oblique, forward",
    details = "Small (8 kg) Soviet frame camera: Uran-27 100 mm f/2.5 lens, 70x80 mm frames on 19 m of 80 mm film (at least 200 frames), shutter 1/700-1/1800 s, intervals 0.7, 1.2, 2, 4, 8 or 16 s. Rated for 500-5000 m at 500-1500 km/h; ground cover 0.8 x 0.7 of the height.",
    carriers = {
        "MiG-21R pod D: six cameras (2 forward-oblique, 2 vertical, 2 side-oblique); pod R: one",
        "MiG-21F-13/M (in place of the right landing light), Su-17M3R KKR-1 pod, Su-7B, Yak-25R, Mi-8",
        "L-39 PFK-5 pod",
    },
    operation = "MiG-21R pod D panel under the windshield arch: altitude selector (0.2-10 km) sets the frame interval (0.7-16 s; forward pair 2-16 s), variant switch 4x A-39 or slit camera + 2 side A-39, separate switch for the forward pair, camera heating, pod/radar selector, run switch, blinking status lights and a hatches-open light.",
    output = "Panchromatic or false-colour film to the regiment's photo lab; no datalink.",
    notes = "FOV from the Polish MiG-21R manual (54 deg is the nominal diagonal lens field). frameCount, interval and ranges match the sources. Su-24MR use doubtful.",
    sources = {
        "Samolot MiG-21R - Metodyka szkolenia lotniczego cz. II (1980), tables 2.1-2.3 (local scan)",
        "http://www.photohistory.ru/index.php?pid=1241453447774908",
        "https://www.rwd-mb3.de/ftechnik/pages/afa39.htm",
    },
}
