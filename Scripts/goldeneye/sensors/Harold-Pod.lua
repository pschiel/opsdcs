Goldeneye.sensors["Harold-Pod"] = {
    type = "LOROP",             -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 3.8,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 3.8,              -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 1524,         -- m, minimum slant range
    maxDistance = 100000,       -- m, maximum slant range
    frameCount = 300,           -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = false,              -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "Harold AA-3-38 LOROP pod: 1,700 mm Omera 38 film camera, 680 kg, oblique photos up to ~100 km stand-off",
    details = "Dassault/TRT-Omera AA-3-38 'HAROLD', a 680 kg centreline pod with one Omera 38 film camera on a 1,700 mm lens. Long-range oblique photography from high altitude; about 2 m resolution claimed at 100 km.",
    carriers = {
        "Mirage F1EQ (Iraq): centreline",
        "export Mirage 2000 / Mirage 2000RAD (UAE): centreline",
    },
    operation = "Not documented; probably triggered by the export nav/attack computer at programmed points or manually.",
    output = "Film, processed after landing.",
    notes = "FOV 1,700 mm lens assuming 114 mm frames (calc, frame size unconfirmed). maxDistance about 100 km stand-off (HELION). No source puts it on the French F1CR or Mirage IIIR; export aircraft only. minDistance, frameCount and interval not sourced.",
    sources = {
        "https://dokumen.pub/the-iran-iraq-war-3-iraqs-triumph-9781913336943.html",
        "https://janes.migavia.com/?id=458:mirage-2000&view=article",
        "https://3af.fr/global/gene/link.php?doc_link=/docs/comaero_10.2_bonnet_avions_militaires_ii.pdf&fg=1",
    },
}
