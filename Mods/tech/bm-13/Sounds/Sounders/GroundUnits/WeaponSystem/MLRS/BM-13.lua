-- Local manual crank loop and stock Grad-family launch audio.
dofile("Tools.lua")
dofile("GroundUnits/WeaponSystem/Tools/weapons.lua")
dofile("GroundUnits/WeaponSystem/Tools/AutoGunSounds.lua")
dofile("GroundUnits/WeaponSystem/Tools/CannonSounds.lua")
dofile("GroundUnits/WeaponSystem/Tools/MissileSounds.lua")

OPS_BM13_weapons = weapons:new()
OPS_BM13_weapons:addTurret(1, "GroundUnits/WeaponSystem/MLRS/ops_bm_13_crank")
OPS_BM13_weapons:addLauncher(1, 1, GRAD_9M22U)
