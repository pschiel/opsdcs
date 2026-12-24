local function seat(point, azimuth)
    return {
        CockpitLocalPoint = point,
        CockpitLocalPointAzimuth = azimuth,
        CameraViewAngleLimits = { 20, 140 },
        CameraAngleRestriction = { false, 90, 0.5 },
        CameraAngleLimits = { 200, -90, 110 },
        EyePoint = { 0, 0, 0 },
        ShoulderSize = 0.2,
        Allow360rotation = true,
        limits_6DOF = {
            x = { -1, 0.6 }, y = { -0.5, 0.4 }, z = { -1.2, 0.5 }, roll = 45,
        },
    }
end

-- Head pivots in DCS {forward, up, right}. The cockpit EDM origin is the pilot's eye (seat 1).
ViewSettings = {
    Cockpit = {
        CockpitAnchorPoint = { 8.62, -0.95, 0.595 },
        [1] = seat({ 8.62, -0.95, 0.595 }, 0),   -- pilot, right front seat
        [2] = seat({ 8.62, -0.95, -0.595 }, 0),  -- copilot, left front seat
        [3] = seat({ 7.90, -1.67, -0.52 }, 180), -- aft pilot (crane operator), facing aft at the rear windows; eye 65 cm above the seat
    },
    Chase = { LocalPoint = { -20, 8, 0 }, AnglesDefault = { 0, -12 } },
    Arcade = { LocalPoint = { -20, 8, 0 }, AnglesDefault = { 0, -12 } },
}

-- [13]: start view of the seat (FOV, angles from the seat's view frame, offset from its head pivot). The front
-- seats look 12 deg down at the main gauges; the aft pilot looks slightly down, at the winch and the load. viewAngle is the horizontal
-- FOV of a 5:4 screen: 70.2 shows 90 deg horizontally on 16:9 (wider screens see more at the sides).
local front = { viewAngle = 70.2, hAngle = 0, vAngle = -12, x_trans = 0, y_trans = 0, z_trans = 0, rollAngle = 0 }
SnapViews = {
    [1] = { [13] = front },
    [2] = { [13] = front },
    [3] = {
        [13] = { viewAngle = 70.2, hAngle = 0, vAngle = -11, x_trans = 0, y_trans = 0, z_trans = 0, rollAngle = 0 },
    },
}