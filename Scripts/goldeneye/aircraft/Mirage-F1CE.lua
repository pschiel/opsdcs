-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["Mirage-F1CE"] = {
    -- gun ammunition of the empty loadout; the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.DEFA552_30"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "Nose",  -- F1CR nose bay: Omera 33 frame or Omera 40 panoramic camera
        "IR",    -- F1CR internal Super Cyclope IR line scanner
        "Pod",   -- centreline pod: Presto, RP35P, Raphael-TH SLAR, ASTAC ELINT, Harold LOROP or COR-2
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["Omera-33 vert"] = { sensor = "Omera-33", position = { x = 5, y = -0.8, z = 0 }, yaw = 0, pitch = -90 },
        ["Omera-40 vert"] = { sensor = "Omera-40", position = { x = 5, y = -0.8, z = 0 }, yaw = 0, pitch = -90 },
        ["Presto-Pod right 73"] = { sensor = "Presto-Pod", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -73 },
        ["RP35P vert"] = { sensor = "RP35P", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = -90 },
        ["RP35P right 22.5"] = { sensor = "RP35P", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -22.5 },
        ["Raphael-TH right 7"] = { sensor = "Raphael-TH", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -7 },
        ["Super-Cyclope vert"] = { sensor = "Super-Cyclope", position = { x = 1, y = -1, z = 0.5 }, yaw = 0, pitch = -90 },
        ["Harold-Pod fwd 15"] = { sensor = "Harold-Pod", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = -15 },
        ["ASTAC pod"] = { sensor = "ASTAC", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = 0 },
        ["COR-2 vert"] = { sensor = "COR-2", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = -90 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "Omera 33 vertical",
            Nose = { "Omera-33 vert" },
        },
        {
            name = "Omera 40 panoramic",
            Nose = { "Omera-40 vert" },
        },
        {
            name = "Presto pod right",
            Pod  = { "Presto-Pod right 73" },
        },
        {
            name = "RP35P camera tank",
            notes = "Two 600 mm cameras, one vertical and one oblique (ER133); oblique angle not sourced.",
            Pod  = { "RP35P vert", "RP35P right 22.5" },
        },
        {
            name = "Raphael-TH SLAR right",
            notes = "Strip 60-100 km to the side from 30,000 ft is 5-8.5 deg below the horizon (ER133, calc).",
            Pod  = { "Raphael-TH right 7" },
        },
        {
            name = "Super Cyclope IR",
            IR   = { "Super-Cyclope vert" },
        },
        {
            name = "Harold pod (export)",
            notes = "Export F1EQ only. Forward 15 deg down; a LOROP pod normally looks to the side.",
            Pod  = { "Harold-Pod fwd 15" },
        },
        {
            name = "ASTAC ELINT",
            Pod  = { "ASTAC pod" },
        },
        {
            name = "COR-2 pod (export)",
            notes = "Export F1EH/F1EQ only; modelled by its panoramic camera.",
            Pod  = { "COR-2 vert" },
        },
        {
            name = "Omera 33 + Presto",
            Nose = { "Omera-33 vert" },
            Pod  = { "Presto-Pod right 73" },
        },
        {
            name = "Omera 33 + Raphael-TH",
            Nose = { "Omera-33 vert" },
            Pod  = { "Raphael-TH right 7" },
        },
        {
            name = "Omera 33 + ASTAC",
            Nose = { "Omera-33 vert" },
            Pod  = { "ASTAC pod" },
        },
        {
            name = "Omera 40 + Cyclope",
            Nose = { "Omera-40 vert" },
            IR   = { "Super-Cyclope vert" },
        },
        {
            name = "Omera 40 + ASTAC",
            Nose = { "Omera-40 vert" },
            Pod  = { "ASTAC pod" },
        },
        {
            name = "Omera 40 + Raphael-TH",
            Nose = { "Omera-40 vert" },
            Pod  = { "Raphael-TH right 7" },
        },
    },

    -- info only, not used by the script
    description = "Mirage F1CE/EE as the French Mirage F1CR recce fighter: nose camera, gun-bay IR scanner and centreline pods",
    reconVariant = "Mirage F1CR (France, 1983-2014); export F1EQ (Iraq) and F1EH (Morocco) with pods",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "The F1CR carried either an Omera 33 vertical or an Omera 40 panoramic camera under the nose, a Super Cyclope IR line scanner in place of one gun, and one centreline pod: RP35P camera tank, Presto, Raphael-TH SLAR or ASTAC ELINT. Harold and COR-2 were export pods. The aircraft stayed armed (one gun, missiles).",
    operation = "Missions planned on CINNA consoles and loaded by cartridge into the nav/attack/recce system (SNAR, ULISS 47 INS, later GPS), which triggered the sensors automatically at planned points; manual 'opportunité' mode for unplanned targets. The nav data block was printed on each frame. The pilot marked crosses on a 1:50,000 map, radioed a report 20 min before landing; RECCEXREP due 45 min after shutdown. IR and SLAR imagery went live by datalink to the SARA ground station. No photo of the recce control box found.",
    notes = "Super Cyclope cannot be used together with a centreline beam fitted.",
    sources = {
        "http://www.er133belfort.free.fr/fra/vie/presse01.php",
        "https://escadrilles.org/reportages/er-2-33-savoie",
        "https://3af.fr/global/gene/link.php?doc_link=/docs/comaero_10.2_bonnet_avions_militaires_ii.pdf&fg=1",
    },
}
Goldeneye.aircraft["Mirage-F1EE"] = Goldeneye.aircraft["Mirage-F1CE"]
