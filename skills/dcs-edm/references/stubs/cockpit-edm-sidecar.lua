---@meta
--- Lighting file of a cockpit EDM, saved beside it as `<shape>.edm.lua`; declarations only.
--- Keep DCS's spelling `Elipsoid`. Axis labels and defaults: comments in
--- `$DCS_GAME_ROOT/Mods/aircraft/F-100D/Cockpit/Shape/cockpit_F100.edm.lua`.

---@type number[]|nil {diffuse from the cube map, specular, diffuse from the environment map}: strength of the indirect light. Solid surfaces use the third value in the shader with cockpit global illumination, otherwise the first; when DCS uses which: cockpit-lighting-and-mirrors.md. Glass uses the first. The first two also set how strongly the previous cube map lights a new one. Default {2, 2, 1}. Lower values make the cockpit darker, but do not remove a wrong tint.
CockpitIBL = nil

---@type number[]|nil {forward/aft, up/down, left/right} m: half the size of the ellipsoid around the reflection point that stands for the walls of the cabin, for cube map reflections and cube map diffuse light (glass, and solid surfaces in the shader without cockpit global illumination). Default {2, 1.5, 1}.
CockpitElipsoid = nil

---@type number[]|nil {forward, up, sideways} m: offset of the reflection point, where the cube map is taken, from P; {0, 0, 0} = no shift. P and how to choose the offset: cockpit-lighting-and-mirrors.md. The sign of the sideways value is untested. Stock: F-16C, F-4E.
CockpitElipsoidOffsetPos = nil

---@type number[]|nil {forward/aft, up/down, left/right} m: half the size of the range around the reflection point in which glass reflects the cockpit cube map; outside, the reflection gradually fades to the environment. Instrumental glass ignores it and always reflects the cube map. Default {5, 5, 5}.
CockpitElipsoidGlassReflection = nil

---@type number|nil Scale of the raindrops on cockpit glass: lower values make smaller drops. Default 1. A mission restart is enough to compare values.
CockpitDropletScale = nil

---@type string|nil Mask texture name without extension, with the UVs of the cockpit glass. Green/blue: areas that WINDSHIELD_WIPER_0/1 clear of raindrops. Red: de-icing, untested. Without a mask, WINDSHIELD_WIPER_0 clears all windows.
CockpitAIS_Texture = nil

---@type number|nil Scale of the ice texture on cockpit glass, with the UVs of the normal map; untested. Stock: 0.18 (Mi-24P, SA342).
CockpitIcingTexScale = nil

---@type number[][]|nil {{x, y, z}}: stops the lighting of new cube maps with the previous one if the reflection point is there. With an ILV, {{0, 0, 0}} removes the remaining tint from reflections if the origin of the cockpit EDM is at seat 1's CockpitLocalPoint and CockpitElipsoidOffsetPos is {0, 0, 0}; other offsets are untested. Without an ILV, it does not prevent a strong tint of the cabin. Does not change the shape of reflections. Stock: one point (Mi-24P, SA342).
CockpitBanRecursiveIBL = nil

---@type integer|nil Number of mirror views: N renders mirrors0 to mirrors<N-1>. At most 3: flaps_data targets above 2 overwrite other mirror settings. An animated mirror needs at least 2, and flaps_data targets 0 and 1; with 1 or a single entry, its view does not move.
MirrorsRenderScheme = nil
