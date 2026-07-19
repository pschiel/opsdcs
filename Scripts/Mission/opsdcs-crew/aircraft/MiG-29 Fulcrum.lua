OpsdcsCrew["MiG-29 Fulcrum"] = {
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
        -- Cold Start
        ["coldstart"] = {
            text = "Coldstart",
            conditions = {
                { text = "Place wheel chocks", cond = { "skip" }, hide = 1, action = "placeWheelChocks" },
                { text = "Connect ground power", cond = { "skip" }, hide = 1, action = "connectGroundPower", duration = 9 },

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
        [1020] = true,
        [1021] = true,
        [1023] = true,
        [1030] = true,
        [1031] = true,
        [1034] = true,
        [1035] = true,
        [1036] = true,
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
