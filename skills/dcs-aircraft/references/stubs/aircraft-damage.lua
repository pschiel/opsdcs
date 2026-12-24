---@meta
-------------------------------------------------------------------------------
--- Schema: aircraft descriptor (add_aircraft), damage cells, X-ray model, fires, breakoff debris.
--- AircraftData fields of this topic; the other topics: aircraft.lua header.
-------------------------------------------------------------------------------

---@class AircraftData
--- Damage model
---@field XRayShape? string X-ray (warbird) damage-model shape; the unit does not spawn unless every innard of that model has a property record in the descriptor
---@field legacyDetachFX? any core database only
---@field legacyGenericDamageFX? any core database only
--- Damage, fires and debris
---@field fires_pos? AircraftVec3[] fire/smoke positions by fixed slot, aircraft frame {forward, up, right}; destroying a slot's cell lights the fire there; slot order: damage.md "Fire slots"
---@field Damage? AircraftDamageMap structural damage-cell map, often produced by verbose_to_dmg_properties(...)
---@field DamageParts? table<integer, string> integer-keyed detached/destroyed debris shape names

---X-ray model only (XRayShape)
---@class AircraftDamageConstruction
---@field durability? number divides the damage per hit (10 gives about a tenth)
---@field skin? "Aluminum"|"Steel"|"Plywood"|"Rubber"|"Glass"|"WoodPlank"|"Fabric" cell skin; Fabric takes many times the damage of Aluminum or Steel
---@field spar? "Rod"|"Truss"|"FlangeBeam" weakest to strongest; acts through the cell's XSpar... innard
---@field min_max_arg_to_break? {minimal: number, maximal: number} propeller blade cells: window of the propeller rotation arg (0..1 per turn, minimal > maximal wraps), about a third of a turn per blade; likely the blade breaks on a prop strike only inside its window; not verified (ED WWII)
---@field refractory? boolean likely fire-resistant (false only on Bf-109K-4 engine nose cells); not verified

---@class AircraftDamageCell
---@field critical_damage? number destruction threshold in damage points (no physical unit): each hit adds its weapon's damage to the cell; a droppable cell breaks when the sum reaches it
---@field args? integer[] external-model damage argument numbers
---@field damage_boundary? number first damage arg reaches its pre-destruction ceiling (0.9 for droppable cells) at damage = damage_boundary * critical_damage, rising linearly from 0; default about 0.55
---@field droppable? boolean default true (an unset cell is destroyed, breaks off, and lights its fire slot); false holds the cell at argument 0.9 so it is never destroyed and nothing breaks off
---@field droppable_shape? string shape detached by this cell
---@field deps_cells? integer[] dependent damage-cell indices (cell names in verbose_to_dmg_properties input); their fires go out when this cell is destroyed
---@field children? integer[] child damage-cell indices
---@field construction? AircraftDamageConstruction X-ray model only (XRayShape)
---@field detachable? table # {shape = "<debris shape>"}: same as droppable = true plus droppable_shape
---@field innards? table[] X-ray model only: internal parts {id, skin, wall, plenum, count, durability, lining}; each id names a shell in the XRayShape model
---@field failures? table[] failures associated with this structural cell, not top-level Failures

---@class AircraftDamageMap: table<integer, AircraftDamageCell>
---@field cell_indices? table<string, integer> name-to-index map emitted by verbose_to_dmg_properties(...): all named cells when any custom cell was assigned, plus every alias_table entry
