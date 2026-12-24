-- SAM Rapier Tracker
add_cargo({
    Name =  "oc_sam_rapier_tracker",
    DisplayName = _("SAM Rapier Tracker Cargo"),
    ShapeName = "oc_sam_rapier_tracker", -- "rapier_fsa_optical_tracker_unit"
    ShapeNameDestr = "rapier_fsa_optical_tracker_unit_p_1",
    Life = 100,
    mass = 1500,
    minMass = 1500,
    maxMass = 1500,
    AttachPoint = {-0.07, 1.55, 0.00}, -- model-local x, y (up), z
})
