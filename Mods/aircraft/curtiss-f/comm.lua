-- Radio menu: stock aircraft menu (ATC F5, Tanker F6, AWACS F7, Ground Crew F8).
-- For data object reference: see $OPSDCS_ROOT/skills/dcs-flyable/references/stubs/comm.lua
local parameters = {
    fighter = false,
    radar = false,
    ECM = false,
    refueling = false,
}
utils.verifyChunk(utils.loadfileIn('Scripts/UI/RadioCommandDialogPanel/Config/LockOnAirplane.lua', getfenv()))(parameters)
return _("Curtiss Model F Pilot")
