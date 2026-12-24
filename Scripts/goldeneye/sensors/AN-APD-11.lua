Goldeneye.sensors["AN-APD-11"] = {
    type = "SLAR",              -- Frame | LOROP | Panoramic | IR | SLAR | ELINT (README: Sensor types)
    horizFOV = 15,              -- deg, picture width (Panoramic, IR: sweep across the track)
    vertFOV = 4.5,              -- deg, picture height (Panoramic, IR: thickness along the track)
    minDistance = 100,          -- m, minimum slant range
    maxDistance = 74000,        -- m, maximum slant range
    frameCount = 3600,          -- frames per film
    frameInterval = 0.5,        -- s between frames
    night = true,               -- false: only while the sun is up | true | "flash" (flash cartridges, same as true for now)

    -- info only, not used by the script
    description = "AN/APD-11 side-looking radar (RF-4E): radar map strip beside the track, datalinked to a ground station, all weather",
    details = "Side-looking airborne radar: a long fixed antenna paints a radar map strip parallel to the flight path, day, night and through cloud. APD-11 is the RF-4E version, part of the AN/UPD-6 system (aircraft plus ground station). The RF-4C/B used the AN/APQ-102 (fairings on both sides of the lower nose), later the APD-10 with a UPD-8 datalink.",
    carriers = {
        "RF-4E (Luftwaffe AG 51/52): centreline pod",
        "APQ-102 / APD-10: RF-4C, RF-4B, RB-57",
    },
    operation = "Back-seat system. Recorded on film in the aircraft and/or datalinked in real time; Luftwaffe border runs were received at ground stations in Bremgarten and Leck.",
    output = "Radar map film strip; real-time ground display via datalink.",
    notes = "No precise target identification. Not a camera: better modelled as a strip beside the track (one or both sides). dataLink: AN/UPD-6 ground station link. FOV, ranges and frames not sourced.",
    sources = {
        "https://warhistory.org/article/luftwaffe-rf-4e",
        "https://www.aircraftinformation.info/JB_AIF/usaf_fighters/f4_9.html",
        "https://radionerds.com/images/6/6d/AIR_RAD_HTM.txt",
    },
}
