-- Fill the open Rearm & Refuel window (Ground Crew > Rearm & Refuel) and press OK, from the `gui` Lua state.
-- Stub: ../dcs-hooks/references/stubs/gui.lua (MissionResourcesDialog).
--
-- Use: open the window (radio-menu-select.lua: RM.go({'Ground Crew', 'Rearm'})), then
-- dcs_control.py lua --env gui --file rearm-refuel-window.lua with PRESET and FUEL set below.
-- OK sends one ground-crew request per changed part: "request refueling" when the fuel slider changed,
-- "request rearming" when the loadout changed. PRESET = nil keeps the loadout, FUEL = nil keeps the fuel.

local PRESET = "M134 Minigun*2, XM158*2" -- preset name as shown under "Select loadout"
local FUEL = 100 -- percent

local m = MissionResourcesDialog
assert(m.isVisible(), "Rearm & Refuel window not open")

if PRESET then
  local lb, hit = m.listBoxPreset, nil
  for i = 0, lb:getItemCount() - 1 do
    if lb:getItem(i).name == PRESET then hit = lb:getItem(i) end
  end
  assert(hit, "preset not found: " .. PRESET)
  lb:selectItem(hit)
  lb.onChange(lb, hit) -- same as clicking the item
end
if FUEL then m.sldrFuel:setValue(FUEL) end

local pylons = {}
for n, p in pairs(m.currentPayload.pylons) do pylons[n] = p.clsid end
m.onButtonOk()
return pylons
