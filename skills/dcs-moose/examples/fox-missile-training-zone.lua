-- Create a FOX training zone around the current player. Load MOOSE first.
local radius = 50000
local player = world.getPlayer()

if not player then
    for _, side in ipairs({ coalition.side.RED, coalition.side.BLUE }) do
        player = coalition.getPlayers(side)[1]
        if player then break end
    end
end
assert(player, "FOX example requires an active player unit")

if FoxTrainingDemo then
    if FoxTrainingDemo.trainer then
        pcall(FoxTrainingDemo.trainer.Stop, FoxTrainingDemo.trainer)
    end
    if FoxTrainingDemo.zone then
        pcall(FoxTrainingDemo.zone.UndrawZone, FoxTrainingDemo.zone)
    end
end

local point = player:getPoint()
local zone = ZONE_RADIUS:New("FOX Training Demo", { x = point.x, y = point.z }, radius, true)
zone:DrawZone(-1, { 0, 1, 0 }, 1, { 0, 1, 0 }, 0.05, 2, true)

local trainer = FOX:New()
trainer:AddSafeZone(zone)
trainer:AddLaunchZone(zone)
trainer:SetExplosionDistance(300)
trainer:SetDefaultLaunchMarks(false)

function trainer:OnAfterMissileDestroyed(_, _, _, missile)
    env.info("FOX example destroyed " .. (missile and missile.missileType or "unknown missile"))
end

FoxTrainingDemo = { trainer = trainer, zone = zone }
trainer:Start()

trigger.action.outText("FOX training active. Re-slot once so FOX registers the player.", 10)
