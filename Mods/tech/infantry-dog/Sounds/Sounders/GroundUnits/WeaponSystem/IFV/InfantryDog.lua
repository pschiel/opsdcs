dofile("Tools.lua")
dofile("GroundUnits/WeaponSystem/Tools/weapons.lua")

infantry_dog_weapons = weapons:new()
infantry_dog_weapons:addLauncher(1, 1, {single_shot = "InfantryDog/Attack"})
