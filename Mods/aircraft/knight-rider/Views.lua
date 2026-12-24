ViewSettings = {
    Cockpit = {
        [1] = {
            CockpitLocalPoint = { -0.42, 1.00, -0.385 }, -- driver's eyes and origin of Cockpit_KITT.edm (COCKPIT_ORIGIN in build_kitt_split.py): seat and steering wheel centre, 16 cm in front of the headrest
            CameraViewAngleLimits = { 20, 140 },
            CameraAngleRestriction = { false, 90, 0.5 },
            CameraAngleLimits = { 200, -90, 110 },
            EyePoint = { 0, 0, 0 },
            ShoulderSize = 0.2,
            Allow360rotation = true,
            limits_6DOF = {
                x = { -5, 5 },
                y = { -3, 5 },
                z = { -5, 5 },
                roll = 180,
            },
        },
    },
    Chase = {
        LocalPoint = { -8, 5, 0 },
        AnglesDefault = { 0, -12 },
    },
    Arcade = {
        LocalPoint = { -8, 5, 0 },
        AnglesDefault = { 0, -12 },
    },
}

-- Snap views of the driver: [1] to [10] = LWin+Num0 to Num9, [13] = default view. Angles in degrees: hAngle + = left,
-- vAngle + = up; x_trans, y_trans, z_trans: metres forward, up, right from the default eye point; viewAngle as in [13].
SnapViews = {
    [1] = {
        [1] = { -- LWin+Num0: left TV
            viewAngle = 20,
            hAngle = -46.47,
            vAngle = -18.15,
            x_trans = 0,
            y_trans = 0,
            z_trans = 0,
            rollAngle = 0,
        },
        [2] = { -- LWin+Num1: center console
            viewAngle = 27.91,
            hAngle = -89.98,
            vAngle = -55.18,
            x_trans = 0.144,
            y_trans = 0.035,
            z_trans = -0.005,
            rollAngle = 0,
        },
        [3] = { -- LWin+Num2: roof console
            viewAngle = 77.73,
            hAngle = -45.50,
            vAngle = 38.76,
            x_trans = 0,
            y_trans = 0,
            z_trans = 0.299,
            rollAngle = 0,
        },
        [4] = { -- LWin+Num3: both TVs and the POWER and mode buttons
            viewAngle = 35.82,
            hAngle = -52.95,
            vAngle = -22.77,
            x_trans = 0,
            y_trans = 0,
            z_trans = 0,
            rollAngle = 0,
        },
        [5] = { -- LWin+Num4: right buttons of the steering wheel
            viewAngle = 31.87,
            hAngle = -2.62,
            vAngle = -23.68,
            x_trans = 0,
            y_trans = -0.127,
            z_trans = 0.218,
            rollAngle = 0,
        },
        [6] = { -- LWin+Num5: left buttons of the steering wheel
            viewAngle = 31.87,
            hAngle = 7.59,
            vAngle = -23.56,
            x_trans = 0,
            y_trans = -0.127,
            z_trans = -0.187,
            rollAngle = 0,
        },
        [7] = { -- LWin+Num6: engine start lamps (P ENG)
            viewAngle = 51.64,
            hAngle = 0.68,
            vAngle = -29.28,
            x_trans = 0.424,
            y_trans = 0,
            z_trans = -0.008,
            rollAngle = 0,
        },
        [13] = { -- default cockpit view; seat_points in mainpanel_init.lua moves the camera forward
            -- 90 degrees on a 16:9 screen. DCS reads the angle as if for a 5:4 screen (85 here starts at 105):
            -- tan(viewAngle / 2) = tan(wanted / 2) x (5/4) / (16/9)
            viewAngle = 70.22,
            hAngle = 0,
            vAngle = 0,
            x_trans = 0,
            y_trans = 0,
            z_trans = 0,
            rollAngle = 0,
        },
    },
}
