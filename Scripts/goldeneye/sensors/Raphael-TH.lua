Goldeneye.sensors["Raphael-TH"] = {
    type = "SLAR",              -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 11.4,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 5,                -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 60000,        -- m, minimum slant range
    maxDistance = 100000,       -- m, maximum slant range
    frameCount = 3600,          -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Raphaël-TH X-band side-looking radar pod: all-weather 40 km wide radar strip out to 100 km, live datalink to ground",
    details = "Thomson-CSF RAPHAËL-TH, an X-band side-looking airborne radar in a roughly 600 kg centreline pod. Maps a 40 km wide strip parallel to the track, out to 100 km to the side, about 3 m range resolution, day, night and through cloud. Export version: SLAR 2000.",
    carriers = {
        "Mirage F1CR: centreline (retired from French use by the mid-2000s)",
        "Mirage F1EQ (Iraq), Mirage 2000RAD (UAE, as SLAR 2000)",
    },
    operation = "Runs flown at altitude fully on autopilot, since roll doubles the image; usually as a pair to double the swath. The pod makes the aircraft sideslip and reluctant to turn. In-flight display not documented.",
    output = "Radar map strips on a digital recorder and live by datalink to the SARA ground station.",
    notes = "No precise target identification. Strip from 60 to 100 km to the side (ER133); a SLAR has no frame FOV, better modelled as a continuous strip beside the track. FOV, frameCount and interval not sourced.",
    sources = {
        "http://www.er133belfort.free.fr/fra/vie/presse01.php",
        "https://radartutorial.eu/19.kartei/08.airborne/karte068.en.html",
    },
}
