-- Mount orientation: yaw right positive, pitch up positive (deg). Vertical cameras: pitch -90;
-- their horizontal FOV then spans across track, the vertical FOV along track.
Goldeneye.aircraft["M-2000C"] = {
    -- gun ammunition of the empty loadout; the "weapons not allowed" message lists the names of other loads
    allowedAmmoTypes = {
        ["weapons.shells.DEFA554_30_HE"] = true,
    },
    -- up to 4 stations, switched together: REC ON <station> in the F10 menu, in this order
    stations = {
        "SLAR",   -- SLAR 2000 pod: Raphael-TH side-looking radar
        "Pan",    -- COR-2 pod: panoramic camera
        "LOROP",  -- Harold LOROP pod
    },
    -- installed cameras: sensor, position (m: x forward, y up, z right), yaw/pitch/roll (deg, roll optional)
    mounts = {
        ["Raphael-TH right 7"] = { sensor = "Raphael-TH", position = { x = 0, y = -1.2, z = 0 }, yaw = 90, pitch = -7 },
        ["COR-2 vert"] = { sensor = "COR-2", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = -90 },
        ["Harold-Pod fwd 15"] = { sensor = "Harold-Pod", position = { x = 0, y = -1.2, z = 0 }, yaw = 0, pitch = -15 },
    },
    -- payloads: cameras per station (station names from the list above; unused stations are left out)
    payloads = {
        {
            name = "SLAR 2000 right",
            notes = "Strip 60-100 km to the side from 30,000 ft is 5-8.5 deg below the horizon.",
            SLAR  = { "Raphael-TH right 7" },
        },
        {
            name = "COR-2 pod",
            Pan   = { "COR-2 vert" },
        },
        {
            name = "Harold LOROP pod",
            notes = "Forward 15 deg down; a LOROP pod normally looks to the side.",
            LOROP = { "Harold-Pod fwd 15" },
        },
    },

    -- info only, not used by the script
    description = "Mirage 2000C as the export Mirage 2000RAD: centreline recce pods (COR-2, SLAR 2000, Harold)",
    reconVariant = "Mirage 2000RAD (UAE); export Mirage 2000 with Harold; French Mirage 2000D with ASTAC (from about 2012)",
    historical = "plausible",       -- dedicated: real recon version | plausible: a close sibling had one | made-up
    details = "The UAE Mirage 2000RAD carried the COR-2 multi-camera pod as standard, the SLAR 2000 side-looking radar pod or the Harold long-range camera pod on the centreline. France never used a recce Mirage 2000 with cameras; the Mirage 2000D carried the ASTAC ELINT pod after the F1CR retired.",
    operation = "Not documented for the export versions.",
    sources = {
        "https://janes.migavia.com/?id=458:mirage-2000&view=article",
        "https://3af.fr/global/gene/link.php?doc_link=/docs/comaero_10.2_bonnet_avions_militaires_ii.pdf&fg=1",
    },
}
