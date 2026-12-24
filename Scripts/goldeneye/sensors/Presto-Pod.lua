Goldeneye.sensors["Presto-Pod"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 10,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 10,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1524,         -- m, minimum slant range
    maxDistance = 31400,        -- m, maximum slant range
    frameCount = 350,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "PRESTO stand-off pod: steerable 610 mm film camera, 520 kg, oblique shots ~30 km from 30,000 ft",
    details = "PRESTO (POD de REconnaissance STand-Off, Thomson-CSF MDS 610): a 4.6 m, 520 kg centreline pod with a steerable Omera-type film camera, 610 mm lens, 114x111 mm frames. Photographs targets about 30 km to the side from 30,000 ft, up to 40,000 ft. 7 pods, in service from about 2000 (Afghanistan, Mali).",
    carriers = {
        "Mirage F1CR: centreline, about 2000-2014",
    },
    operation = "Up to 36 targets programmed during mission planning and shot automatically, or manual triggering. Film cannot be transmitted in flight.",
    output = "Film, 350 frames per magazine; ready 30 min after engine shutdown, interpreted images sent to command about 1 h later.",
    notes = "FOV and frameCount from ESC1. maxDistance: 30 km to the side from 30,000 ft (ESC1), slant about 31.4 km; one source claims 50+ km from 10,000 m. minDistance and interval not sourced.",
    sources = {
        "https://escadrilles.org/reportages/er-2-33-savoie",
        "https://escadrilles.org/reportages/2-33-savoie",
        "https://aviationsmilitaires.net/v3/kb/externalload/show/1673/thomson-csf-mds-610-presto",
    },
}
