-- Over-wing vapor of KITT's open wings, for effects_presets in KITT.lua (OVERWING_VAPOR). Spawn points:
-- Shapes/kitt_vapor.owv, written by Shapes/Sources/build_kitt_wings.py (write_vapor). Values of the stock C-101 preset,
-- with smaller blobs for the short chord (0.85 m at the car, 0.43 m at the tip).
Presets =
{
	KITT_VAPOR =
	{
		{
			Type = "overwingVapor",
			ShadingFX = "ParticleSystem2/overwingVapor.fx",
			UpdateFX  = "ParticleSystem2/overwingVaporComp.fx",
			Technique = "techOverwingVapor",

			Texture = "overwingVapor.dds",
			TextureDetailNoise = "puffNoise.png",
			LODdistance = 1500,

			SpawnLocationsFile = "kitt_vapor.owv",

			ParticlesCount = 300,
			ParticleSize = 0.5, -- m
			ScaleOverAgeFactor = 1.8, -- scale = ParticleSize * (1 + normalized age * ScaleOverAgeFactor)

			VaporLengthMax = 3.0, -- m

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
