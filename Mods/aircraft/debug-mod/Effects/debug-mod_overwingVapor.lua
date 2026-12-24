-- Over-wing vapor preset for debug-mod.lua effects_presets (OVERWING_VAPOR,
-- file = current_mod_path.."/Effects/debug-mod_overwingVapor.lua").
-- Stock C-101 preset values with OpacityMax 0.8 and ParticleSize 1.0. Spawn points: Shapes/debug-mod_vapor.owv,
-- written by Shapes/Sources/build_debug_mod.py (edm_snippets.plan/write_overwing_vapor).
Presets =
{
	DEBUG_VAPOR =
	{
		{
			Type = "overwingVapor",
			ShadingFX = "ParticleSystem2/overwingVapor.fx",
			UpdateFX  = "ParticleSystem2/overwingVaporComp.fx",
			Technique = "techOverwingVapor",

			Texture = "overwingVapor.dds",
			TextureDetailNoise = "puffNoise.png",
			LODdistance = 1500,

			SpawnLocationsFile = "debug-mod_vapor.owv",

			ParticlesCount = 300,
			ParticleSize = 1.0,
			ScaleOverAgeFactor = 1.8, -- scale = ParticleSize * (1 + normalized age * ScaleOverAgeFactor)

			VaporLengthMax = 7.0, -- meters

			AlbedoSRGB = 0.86,

			OpacityMax = 0.8,
			OpacityOverPower = { -- vapor power -> normalized opacity (sqrt)
				{0.0,   0.0},
				{0.125, 0.35355339},
				{0.25,  0.5},
				{0.5,   0.70710678},
				{1.0,   1.0},
			},
		}
	}
}
