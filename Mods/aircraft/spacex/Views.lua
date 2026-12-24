-- Points are {forward, up, right} from the model origin, 18 m above the engine exits.
ViewSettings = {
    Cockpit = {
        [1] = {
            CockpitLocalPoint = { 0, 67 - 18, 0 },
            CameraViewAngleLimits = { 20, 140 },
            CameraAngleRestriction = { false, 90, 0.5 },
            CameraAngleLimits = { 200, -90, 110 },
            EyePoint = { 0, 0, 0 },
            ShoulderSize = 0.2,
            Allow360rotation = true,
            limits_6DOF = {
                x = { -5, 5 }, y = { -5, 5 }, z = { -5, 5 }, roll = 180,
            },
        },
    },
    Chase = { LocalPoint = { -20, 17, 0 }, AnglesDefault = { 0, -5 } },
    Arcade = { LocalPoint = { -20, 17, 0 }, AnglesDefault = { 0, -5 } },
}
SnapViews = { [1] = {} }
