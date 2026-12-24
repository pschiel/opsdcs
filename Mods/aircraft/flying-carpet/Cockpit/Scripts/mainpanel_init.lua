log.info("[flying-carpet] mainpanel_init.lua")

-- Cockpit EDM (Shapes/Cockpit_FlyingCarpet.edm). Its origin is Views.lua CockpitLocalPoint
-- (character eye); CPT_AircraftOrigin in the blend offsets exterior coordinates by -eye.
shape_name = "Cockpit_FlyingCarpet"

LoRegisterPanelControls()
