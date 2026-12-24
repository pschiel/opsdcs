Goldeneye.sensors["KA-56E"] = {
    type = "Panoramic",         -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 180,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 74,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1,            -- m, minimum slant range
    maxDistance = 915,          -- m, maximum slant range
    frameCount = 648,           -- frames per film
    frameInterval = 0.25,       -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "KA-56E low-altitude panoramic camera: rotating prism, horizon-to-horizon strip on 5 in film, for 200-1,000 ft passes",
    details = "Fairchild low-altitude panoramic camera: a rotating prism in front of a 3 in f/4.5 lens sweeps 180-200 deg across the track and about 74 deg along it, on 5 in film. About 41 kg with magazine; usable at 250 ft and 600 kt. Built-in film data recorder prints annotation on each frame.",
    carriers = {
        "RF-4C: station 2 (low-altitude station)",
        "RF-4E (Luftwaffe, Turkey, Japan)",
        "RF-101C, RB-57E, RF-8G, RF-5E pallet 2, F-111C/RF-111C",
    },
    operation = "Selected and run by the crew; automatic exposure and V/H-driven forward-motion compensation and cycling.",
    output = "Long panoramic negatives with strong distortion toward the edges, read on light tables.",
    notes = "FOV matches the sources. Ranges, frameCount and interval not sourced.",
    sources = {
        "https://digital.library.unt.edu/ark:/67531/metadc2273829/m2/1/high_res_d/1988-02_IAPP_Journal_February_1988.pdf",
        "https://www.nationalmuseum.af.mil/Visit/Museum-Exhibits/Fact-Sheets/Display/Article/579605/optical-reconnaissance-cameras",
    },
}
