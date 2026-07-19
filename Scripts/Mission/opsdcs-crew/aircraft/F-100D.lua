OpsdcsCrew["F-100D"] = {
    options = {
        showHighlights = true,
        playSounds = false,
    },
    procedures = {
        {
            name = "Cold Start",
            start_state = "coldstart-before-start",
        },
    },
    states = {
        -- Cold Start
        ["coldstart-before-start"] = {
            text = "Coldstart",
            conditions = {
                -- OXYGEN SUPPLY to ON and flow to NORMAL
                -- Check OXYGEN FLOW and gauge
                -- THUNDERSTORM, INSTRUMENTAL and CONSOLE LIGHTS to ON
                -- POSITION LIGHTS to ON
                -- EXT FLOOD LIGHTS and BEACON LIGHTS to ON
                -- ENG MASTER to ON and cover DOWN
                -- ? Check xy, altimeter, ..?
            },
            next_state = "coldstart-engine-start",
        },
        ["coldstart-engine-start"] = {
            text = "Engine Start",
            conditions = {
                -- Ground Crew F2 F1 Ground Power ON
                -- Check Lights? (Cauton panel)
                -- BATTERY to ON
                -- COMM to BOTH
                -- Set frequency as required
                -- Ground Crew F5 F1 Air Supply Connect
                -- Press and hold STARTER ENGINE IGNITION for 3 sec
                -- Ground Crew F5 F3 Air Supply Apply
                -- Check RPM 12-16%
                -- Move throttle to IDLE
                -- Check RPM 60%, OIL, TEMP, HYD PRESS
                -- Ground Crew F5 F2 Air Supply Disconnect
                -- Ground Crew F2 F2 Ground Power OFF
            },
        },
        ["hydraulic-system-check"] = {
            text = "Hydraulic System Check",
            conditions = {
                -- Check fuel (5x)
                -- BATTERY to OFF
                -- trim button , check light
                -- hyd pressure test
                -- stick forward. check press. ground crew check no aileron deflection
                -- pull aft. check press. ground crew check no elevator deflection
                -- hyd system 2, repeat
                -- hyd to util
                -- rudder check, left and right, check press. ground crew check movement
                -- hyd to alt, repeat
            }
        },
        [""] = {
            text = "",
            conditions = {
                -- gun sight brightness up, MODE SEL to SIGHT/RADAR
                -- check pipper sight
                -- DC fuel boost pump check, hold OFF, check pipper, release
                -- set flaps to intermediate
                -- set gun mode sel to off
                -- set ground control freq for taxi clearance
                -- set WCRS as required
                -- set pitch/yaw dampener to engage (diff to manual?)
                -- test canopy actuation, leave open
                -- landing light on
                -- IFF: set squad code, set to NORM
                -- TACAN: set channel, xray, set to T/R
                -- (final checks?)
                -- pull safety pins for canopy jettison and ejection seat
                -- (wave pins, store pins)
            },
        },
        ["taxi"] = {
            text = "Taxi",
            conditions = {
                -- throttle up
                -- moving: brake test
                -- nws on
                -- anti skid to ON, cover DOWN
                -- canopy closed
                -- check takeoff trim
                -- check pitot heat on
                -- check external tanks selected
            }
        },
    },
    args = {
    },
    excludeDebugArgs = {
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
