Goldeneye.sensors["RP35P"] = {
    type = "Frame",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 10.9,            -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 10.9,             -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 457,          -- m, minimum slant range
    maxDistance = 2133,         -- m, maximum slant range
    frameCount = 400,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "RP35P camera tank: converted drop tank with two 600 mm Omera 33 cameras (vertical + oblique), centreline station",
    details = "A 'bidon photo': the Mirage F1's RP35 drop tank converted to hold two fixed Omera 33 cameras with 600 mm lenses, one vertical and one oblique. A vertical frame covers only about 300 m of ground at 5,000 ft; used at 5,000-10,000 ft to identify vehicles.",
    carriers = {
        "Mirage F1CR: centreline station",
    },
    operation = "The only F1CR sensor without automatic (SNAR-programmed) triggering: the pilot fires it manually. Obliques aimed with a fold-down sight along the canopy; vertical runs needed GPS line-up within about 100 m.",
    output = "B&W negatives 114x114 mm, as the Omera 33.",
    notes = "FOV per camera: 600 mm on 114 mm frames (calc). The tank holds two cameras, vertical and oblique (oblique depression unknown): use two mounts. Ranges, frameCount and interval not sourced.",
    sources = {
        "http://www.er133belfort.free.fr/fra/vie/presse01.php",
        "https://www.globalsecurity.org/military/world/europe/mirage-f1-specs.htm",
    },
}
