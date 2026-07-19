OpsdcsCrew["F-4E-45MC"] = {
    options = {
        showHighlights = true,
        playSounds = false,
    },
    procedures = {
        {
            name = "Cold Start",
            start_state = "coldstart",
        },
    },
    states = {
        ["coldstart"] = {
            text = "Coldstart",
            conditions = {
                -- @TODO
            },
            next_state = "coldstart-complete",
        },
        ["coldstart-complete"] = {
            text = "Cold start complete",
        },
    },
    args = {
    },
    excludeDebugArgs = {
        [1305] = true,
        [1309] = true,
        [1310] = true,
        [1313] = true,
        [1314] = true,
        [1315] = true,
        [1316] = true,
        [1317] = true,
        [1319] = true,
        [1320] = true,
        [1902] = true,
        [1905] = true,
    },
    params = {
    },
    indications = {
        [1] = {
        },
        [2] = {
        },
        [3] = {
        }
    },
    commands = {},
}
