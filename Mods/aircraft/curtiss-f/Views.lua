-- Head pivot in DCS {forward, up, right}. The cockpit EDM keeps the exterior coordinates (anchor {0, 0, 0}).
-- Seat 1 is the left seat; eye height set in DCS (head low enough to see the wheel below the coaming).
ViewSettings = {
    Cockpit = {
        CockpitAnchorPoint = { 0, 0, 0 },
        [1] = {
            CockpitLocalPoint = { 0.69, -0.07, -0.27 },
            CameraViewAngleLimits = { 20, 140 },
            CameraAngleRestriction = { false, 90, 0.5 },
            CameraAngleLimits = { 200, -90, 110 },
            EyePoint = { 0, 0, 0 },
            ShoulderSize = 0.2,
            Allow360rotation = true,
            limits_6DOF = {
                x = { -0.6, 0.6 }, y = { -0.4, 0.5 }, z = { -0.4, 0.6 }, roll = 45,
            },
        },
    },
    Chase = { LocalPoint = { -10, 3, 0 }, AnglesDefault = { 0, -10 } },
    Arcade = { LocalPoint = { -12, 4, 0 }, AnglesDefault = { 0, -10 } },
}

-- [13]: start view of the seat (FOV, angles, offset from the head pivot): a little down at the instruments.
SnapViews = {
    [1] = {
        [13] = {
            viewAngle = 80,
            hAngle = 0,
            vAngle = -12,
            x_trans = 0,
            y_trans = 0,
            z_trans = 0,
            rollAngle = 0,
        },
    },
}
