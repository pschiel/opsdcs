ViewSettings = {
    Cockpit = {
        [1] = {
            CockpitLocalPoint = { 0.86, 1.48, -0.425 }, -- character eye; cockpit EDM origin (CPT_AircraftOrigin offsets content by -eye)
            CameraViewAngleLimits = { 20, 140 },
            CameraAngleRestriction = { false, 90, 0.5 },
            CameraAngleLimits = { 200, -80, 110 },
            EyePoint = { 0.05, 0, 0 },
            ShoulderSize = 0.2,
            Allow360rotation = false,
            limits_6DOF = {
                x = { -1, 1 },
                y = { -1, 1 },
                z = { -1, 1 },
                roll = 90,
            },
        },
    },
    Chase = {
        LocalPoint = { 2.51, 3.604, 0 },
        AnglesDefault = { 180, -8 },
    },
    Arcade = {
        LocalPoint = { -13.79, 6.204, 0 },
        AnglesDefault = { 0, -8 },
    },
}

SnapViews = {
    [1] = {
        [13] = { -- default cockpit view; eye = CockpitLocalPoint + trans + head rotation * EyePoint
            viewAngle = 85.0000,
            hAngle = 3.55,
            vAngle = -16.0000,
            x_trans = -0.0085,
            y_trans = -0.0144,
            z_trans = 0.0000,
            rollAngle = 0.000000,
        },
        [14] = {
            x_trans = 0.200,
            y_trans = -0.064,
            z_trans = 0.000,
        },
    },
}
