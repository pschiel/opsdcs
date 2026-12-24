-- Parameters for LockOnAirplane.lua
local parameters = {
    fighter = true,   -- Enables fighter-only radio branches (for example the "Go Pincher" submenu).
    radar = true,     -- Enables the "Radar" submenu and radar-related AWACS option wiring.
    ECM = true,       -- Enables the "ECM" submenu.
    refueling = true, -- Enables refueling-related items: "Fly to Tanker" in "Go To", Common/Tanker.lua integration
    naval = true,     -- Extends ATC airbase categories with ships 
}

-- For data object reference: see $OPSDCS_ROOT/skills/dcs-flyable/references/stubs/comm.lua

-- Verified loads in comm environment:
--  utils.loadfileIn(path, getfenv())  - loads content from <path> as a Lua chunk in the current comm environment.
--  utils.verifyChunk(...)             - validates that loaded chunk (and returns an executable function).
--  (...)(parameters)                  - executes that returned function, passing parameters as varargs (...) to the loaded file.
-- Called script can access passed parameters via `local parameters = ...`

-- Shared base aircraft radio menu config.
-- Loads ATC (F5), Tanker (F6), AWACS (F7), Ground Crew (F8)
utils.verifyChunk(utils.loadfileIn('Scripts/UI/RadioCommandDialogPanel/Config/LockOnAirplane.lua', getfenv()))(parameters)

-- Carpet-specific root command (F9). Generic menu examples live in Debug Mod.
local function build_open_ramp(self, menu)
    menu.items[9] = {
        name = 'Open ramp',
        command = {
            perform = function(self)
                if data.pUnit and data.pUnit:isExist() then
                    data.pUnit:openRamp(true)
                end
            end
        },
    }
end
table.insert(data.rootItem.builders, build_open_ramp)
