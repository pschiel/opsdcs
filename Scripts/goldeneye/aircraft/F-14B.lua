-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
-- The DCS F-14 has native TARPS photos (images saved after the flight); these payloads add Goldeneye markers.
Goldeneye.aircraft["F-14B"] = {
    -- gun ammunition of the empty loadout (from dcs.log refusals); the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.M56A3_HE_RED"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Frame",  -- TARPS forward bay: KS-87D frame camera, vertical or forward oblique
        "Pan",    -- TARPS center bay: KA-99 panoramic camera
        "IR",     -- TARPS aft bay: AN/AAD-5 IR line scanner
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["KS-87D vert"] = { sensor = "KS-87D", position = { x = -0.5, y = -1.2, z = 0.6 }, yaw = 0, pitch = -90 },
        ["KA-99 vert"] = { sensor = "KA-99", position = { x = -1.5, y = -1.2, z = 0.6 }, yaw = 0, pitch = -90 },
        ["AAD-5 vert"] = { sensor = "AAD-5", position = { x = -2.5, y = -1.2, z = 0.6 }, yaw = 0, pitch = -90 },
        ["KS-87D fwd 16"] = { sensor = "KS-87D", position = { x = -0.5, y = -1.2, z = 0.6 }, yaw = 0, pitch = -16 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "TARPS vertical",
            notes = "TARPS: KS-87 vertical + KA-99 + IR",
            Frame = { "KS-87D vert" },
            Pan   = { "KA-99 vert" },
            IR    = { "AAD-5 vert" },
        },
        {
            name = "TARPS forward",
            notes = "KS-87 forward + KA-99 + IR. Forward 16 deg as in NATOPS; DCS models it at 45 deg.",
            Frame = { "KS-87D fwd 16" },
            Pan   = { "KA-99 vert" },
            IR    = { "AAD-5 vert" },
        },
        {
            name = "TARPS vertical, no IR",
            notes = "KS-87 vertical + KA-99: the cameras DCS simulates; no IR scanner.",
            Frame = { "KS-87D vert" },
            Pan   = { "KA-99 vert" },
        },
    },

    -- info only, not used by the script
    description = "F-14A/B with the TARPS pod: frame camera, panoramic camera and IR line scanner, operated by the RIO",
    reconVariant = "F-14A/B/D with TARPS (US Navy, 1981-2006)",
    historical = "dedicated",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "TARPS (Tactical Air Reconnaissance Pod System) on the right rear fuselage station: KS-87D frame camera (vertical or 16 deg forward oblique), KA-99 panoramic camera (later KS-153A with 24 in lens) and AN/AAD-5 IR line scanner. In DCS: KS-87 2,700 frames, KA-99 750 frames, one frame per second, images written after the flight with units circled; the IR scanner is not simulated. Pods were interchangeable between all F-14 versions.",
    operation = "RIO 'RECON' panel on the left console: status lights FRAME, MOUNT, SC, PAN, ECS, IR NR, IR LS; counters FRAMES (KS-87), FRAMES (KA-99), FEET (AAD-5); FRAME switch OFF/VERT/FWD, PAN switch BIT/OFF/CTR/LEFT/RIGHT, IRLS switch OFF/STBY/NFOV/WFOV; DATA and MAN V/H warning lights; VEL KT x10 and ALT FT x100 thumbwheels; SYSTEM RESET/RDY/OFF, EXPOSURE OVER/NORM/UNDER, V/H MAN/AUTO/TEST, FILM MARK/RUN/OFF. The pilot's bomb button runs all ready sensors. DCS models only FILM and FRAME (plus the bomb button and Jester).",
    notes = "KA-99 LEFT/RIGHT modes not modelled.",
    sources = {
        "NAVAIR 01-F14AAP-1 F-14B NATOPS, chapter 24: https://server.3rd-wing.net/public/Bureau_VF31/Docs%20F-14%20r%C3%A9el/NAVAIR%2001-F14AAP-1%20-%20NATOPS%20Flight%20Manual%20-%20F-14B.pdf",
        "https://f14.manuals.heatblur.se/f14ab/systems/tarps.html",
        "DCS F-14 manual pp. 432-435",
    },
}
Goldeneye.aircraft["F-14A-135-GR"] = Goldeneye.aircraft["F-14B"]
