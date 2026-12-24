-- Custom uh1h_pipeJetFire preset. debug-mod.lua effects_presets {effect = "APU_STARTUP_BLAST",
-- file = <this file>} registers the first Presets entry as "DebugModUH1H_pipeJetFire.lua" (the key
-- below is ignored); {effect = "JET_ENGINE_STARTUP_BLAST", preset = "DebugModUH1H_pipeJetFire.lua"}
-- uses it.
-- Default Effect of Config/Effects/ParticleSystem2/UH1H_pipeJetFire.lua with Speed x10 and
-- Lifetime /10: same length, shorter growth time.
Presets =
{
	DEBUG_FAST =
	{
		{
			Type = "uh1h_pipeJetFire",
			Texture = "debug-mod_checker.dds", -- stock: firePuff_05.dds
			ParticlesLimit = 1000,
			LODdistance = 10000,

			Lifetime = 0.27,
			RadiusMin = 0.05,
			Radius = 0.18,    -- meters
			ScaleBase = 0.35, -- meters
			Speed = 12.0,     -- m/s

			DistMax = 0.007,
			TrailLength = {
				{0, 0.1},
				{0.15, 1.0},
				{0.5, 0.4},
				{1.0, 1.0}
			}
		}
	},
}
