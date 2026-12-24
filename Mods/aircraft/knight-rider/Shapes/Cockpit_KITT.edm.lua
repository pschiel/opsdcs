-- Cockpit light and reflections of Cockpit_KITT.edm. The baked indirect light is in Cockpit_KITT.edm.ilv.
-- Check reflections after a new start of DCS and after a start from the Mission Editor: a mission restart
-- can hide problems.
-- Without the ILV, the beige can turn deep orange. Bake it in ModelViewer, with the doors, windows and hatch closed
-- (ImGui toolbox -> ILVBuilder): Grid X -1.85..1.10, Y -0.80..0.25, Z -0.45..1.22,
-- size 16 x 8 x 10, Knot Samples 16 x 16, Light Bounces probably 3 (not confirmed).

-- Half the size of the cabin in metres: forward/aft, up/down, left/right (DCS default 2.0, 1.5, 1.0).
-- With the default, the side mirror shows the beige cabin.
CockpitElipsoid = { 1.2, 0.5, 0.85 }

-- Forward, up, sideways from the model origin, the driver's eyes: about 0.5 m above the roof. With the
-- reflection point at the eyes, the side windows show a cut-off seat.
CockpitElipsoidOffsetPos = { -0.3, 0.75, 0.0 }

-- Scale of the raindrops on the windows (DCS default 1.0).
CockpitDropletScale = 0.5

-- Where the wipers remove the raindrops. Green: WINDSHIELD_WIPER_0, blue: WINDSHIELD_WIPER_1 (cockpit parameters,
-- on above 0). Without a mask, each parameter clears all windows. Made by Sources/build_kitt_wipers.py.
CockpitAIS_Texture = "kitt_cockpit_glass_wipers"

-- Side mirrors: mirrors0 and mirrors1
MirrorsRenderScheme = 2
