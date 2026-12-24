Goldeneye.sensors["Vka-702"] = {
    type = "IR",                -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 120,             -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 40,               -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 152,          -- m, minimum slant range
    maxDistance = 15240,        -- m, maximum slant range
    frameCount = 115,           -- frames per film
    frameInterval = 1,          -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "SF 37 nose: VKA 702 cooled thermal IR line scanner, prints a continuous heat strip on film, low level day/night",
    details = "Thermal IR line scanner (VKA = värmekamera) in the middle of the nose, looking down through a narrow slit window. A rotating prism sweeps across the track; the detector is cooled to -196 °C, about 0.2 °C resolution. LEDs write the signal line by line onto film. Probably built by Texas Instruments.",
    carriers = {
        "SF 37 / AJSF 37 nose (part of the low-altitude system)",
    },
    operation = "Run by the CK 37 computer with the low-altitude cameras; no in-flight display found.",
    output = "Continuous film strip, warm objects light; interpreted next to the simultaneous SKa 24 frame.",
    notes = "Scan angle not found; 120 deg is typical but unverified. A line scanner has no along-track FOV. Ranges, frames and interval not sourced.",
    sources = {
        "http://www.fht.nu/bilder/Flygvapnet/Flygvapennytt/fv_nytt_1_99_ornens_oga.pdf",
        "https://f11museum.se/spaning/s37/pdf/s37_i_spaningsflygsystemet.pdf",
    },
}
