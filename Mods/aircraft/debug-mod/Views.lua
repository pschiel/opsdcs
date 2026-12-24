ViewSettings = {
    Cockpit = {
        CockpitAnchorPoint = { 0, 3.2, 0 }, -- cockpit EDM origin; seat points move only the camera
        [1] = {
            CockpitLocalPoint = { 0.5, 3.2, 0 },
            CameraViewAngleLimits = { 20, 140 },
            CameraAngleRestriction = { false, 90, 0.5 },
            CameraAngleLimits = { 200, -80, 110 },
            EyePoint = { 0.05, 0, 0 },
            ShoulderSize = 0.2,
            Allow360rotation = false,
            limits_6DOF = {
                x = { -1.3, 1 },
                y = { -1.7, 1 },
                z = { -1, 1 },
                roll = 90,
            },
        },
        [2] = { -- seat 2, 0.8 m behind seat 1
            CockpitLocalPoint = { -0.8, 3.2, 0 },
            CameraViewAngleLimits = { 20, 140 },
            CameraAngleRestriction = { false, 90, 0.5 },
            CameraAngleLimits = { 200, -80, 110 },
            EyePoint = { 0.05, 0, 0 },
            ShoulderSize = 0.2,
            Allow360rotation = false,
            limits_6DOF = {
                x = { -1.3, 1 },
                y = { -1.7, 1 },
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
        [13] = {
            viewAngle = 88.727844,
            hAngle = 0.000000,
            vAngle = -9.678451,
            x_trans = 0.264295,
            y_trans = -0.564373,
            z_trans = 0.000000,
            rollAngle = 0.000000,
        },
        [14] = {
            x_trans = 0.200,
            y_trans = -0.564,
            z_trans = 0.000,
        },
    },
    [2] = {
        [13] = {
            viewAngle = 88.727844,
            hAngle = 0.000000,
            vAngle = -9.678451,
            x_trans = 0.264295,
            y_trans = -0.564373,
            z_trans = 0.000000,
            rollAngle = 0.000000,
        },
        [14] = {
            x_trans = 0.200,
            y_trans = -0.564,
            z_trans = 0.000,
        },
    },
}
