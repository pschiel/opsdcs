-- Positions of the TV cameras (Common/camera.lua sets one on a camera; EFM/src/cockpit/camera.cpp has the meaning of
-- each value). Car coordinates: x forward, y up from the ground, z right, metres; PITCH degrees down, YAW degrees
-- right, FOV horizontal degrees. MIRROR 1: the TV pages show the picture mirrored left to right. CHASE_BACK and
-- CHASE_HEIGHT above 0: the camera flies that far behind and above the car along its level heading and looks at the
-- point CHASE_LOOK above it, CHASE_YAW degrees around it to its right (POS, PITCH and YAW do not count then).
return {
    -- Above the rear, looking back and a little down; mirrored like a rear mirror (further back, the camera sees parts
    -- of the car: exhaust pipes, rear panel)
    rear = { POS_X = -1.70, POS_Y = 1.00, POS_Z = 0.0, PITCH = 10.0, YAW = 180.0, FOV = 70.0, MIRROR = 1,
        CHASE_BACK = 0.0, CHASE_HEIGHT = 0.0, CHASE_LOOK = 0.0, CHASE_YAW = 0.0 },
    -- In front of the nose, looking forward and a little down (closer, the camera sees the back of the fog lights and the
    -- bumper)
    front = { POS_X = 5.00, POS_Y = 0.95, POS_Z = 0.0, PITCH = 10.0, YAW = 0.0, FOV = 70.0, MIRROR = 0,
        CHASE_BACK = 0.0, CHASE_HEIGHT = 0.0, CHASE_LOOK = 0.0, CHASE_YAW = 0.0 },
}
