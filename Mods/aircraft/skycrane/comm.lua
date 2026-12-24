-- Radio menu: stock aircraft menu (ATC F5, Tanker F6, AWACS F7, Ground Crew F8) with the
-- sling-load cargo menu on F6 instead of the Tanker, as the helicopter comm.lua files load it.
-- For data object reference: see $OPSDCS_ROOT/skills/dcs-flyable/references/stubs/comm.lua
local parameters = {
    fighter = false,
    radar = false,
    ECM = false,
    refueling = false,
}
utils.verifyChunk(utils.loadfileIn('Scripts/UI/RadioCommandDialogPanel/Config/LockOnAirplane.lua', getfenv()))(parameters)
utils.verifyChunk(utils.loadfileIn('Scripts/UI/RadioCommandDialogPanel/Config/Common/Cargo.lua', getfenv()))(6)
