---@meta
-------------------------------------------------------------------------------
--- Schema: aircraft descriptor (add_aircraft), sensors, radios, navigation panels, datalinks, data cartridge, countermeasures.
--- AircraftData fields of this topic; the other topics: aircraft.lua header.
-------------------------------------------------------------------------------

---@class AircraftData
--- Data cartridge
---@field dataCartridge? any no effect; CH packs only
--- Sensors, radios and countermeasures
---@field radar_can_see_ground? boolean broad AI radar/ground-target sensing capability flag
---@field detection_range_max? number maximum descriptor/AI detection range in kilometres
---@field Sensors? AircraftSensors AI/database sensor names; not full-fidelity sensor configuration
---@field TACAN? boolean generic TACAN equipment/capability flag; receiver/transmitter detail is not encoded here
---@field TACAN_AA? boolean ME offers the Activate TACAN waypoint action for the group (air-to-air TACAN); the action summary omits the bearing when the beacon unit is set
---@field Navpoint_Panel? boolean ME shows the Navigation Target Points section (nav/fix point tab) for player/client units
---@field Fixpoint_Panel? boolean ME shows the INU Fix Point section (nav/fix point tab) for player/client units
---@field Waypoint_Panel? boolean ME shows the stock waypoint properties tab for the type; A-10 only
---@field Waypoint_Custom_Panel? boolean ME shows a waypoint properties tab for player/client units with a per-waypoint name/value list, saved as wpt.properties.addopt = {{key=, value=}, ...}
---@field DTC? boolean ME shows the DTC tab (cartridge list, default, pre-load on mission start) for player/client units; editor loaded from <plugin dir>/DTC/<TypeName>_DTC.lua and _DTC.dlg
---@field datalinks? table<string,string> datalink name (IDM, Link16, Link4, SADL) -> ME panel script path relative to the descriptor folder; panel data saved as unit.datalinks[name]
---@field connectDatalinks? string[] datalink names whose ME panels receive unit-removed and country-changed callbacks
---@field HumanRadio? AircraftHumanRadio aggregate/default human radio tuning capability
---@field panelRadio? table<integer, AircraftPanelRadio> individual onboard radios and preset channels
---@field passivCounterm? AircraftPassiveCountermeasures Mission Editor chaff/flare allocation; without it the chaff and flare spinners are disabled
---@field ChaffDefault? integer no effect; legacy flat form, use passivCounterm.chaff.default
---@field FlareDefault? integer no effect; legacy flat form, use passivCounterm.flare.default
---@field ChaffChargeSize? integer no effect; legacy flat form, use passivCounterm.chaff.chargeSz
---@field FlareChargeSize? integer no effect; legacy flat form, use passivCounterm.flare.chargeSz
---@field CMDS_Incrementation? integer no effect; legacy flat form, use passivCounterm.chaff/flare.increment
---@field SingleChargeTotal? integer no effect at top level; use passivCounterm.SingleChargeTotal
---@field CMDS_Edit? boolean no effect at top level; use passivCounterm.CMDS_Edit
---@field Countermeasures? AircraftCountermeasureSystems installed ECM/dispenser/IRCM equipment names
---@field chaff_flare_dispenser? AircraftCountermeasureDispenser[] physical countermeasure ejection points

---@class AircraftSensors
---@field RADAR? string AI sensor-database name
---@field IRST? string AI sensor-database name
---@field OPTIC? string|string[] AI optical sensor-database name(s)
---@field RWR? string AI sensor-database name

---@class AircraftRadioBand
---@field min number MHz
---@field max number MHz
---@field modulation? integer MODULATION_AM, MODULATION_FM, or MODULATION_AM_AND_FM (2): Mission Editor modulation selector per channel; a single mode greys it out. Omitted: channels follow the group modulation
---@field modulationDef? integer AM_AND_FM bands: modulation set when a frequency in this band is typed into a channel or the group frequency; new channels still start on the group modulation

---@class AircraftHumanRadio
---@field frequency number initial/default frequency in MHz
---@field editable? boolean Mission Editor allows editing the frequency
---@field minFrequency? number MHz
---@field maxFrequency? number MHz
---@field rangeFrequency? AircraftRadioBand[] supported frequency bands
---@field modulation? integer MODULATION_AM or MODULATION_FM

---@class AircraftRadioChannel
---@field name string localized preset label
---@field default number preset frequency in MHz
---@field modulation? string label only, shown where the band has no modulation selector; does not set the channel's initial modulation
---@field connect? boolean Mission Editor ties this channel to the group frequency: editing either sets the other and every other `connect` channel (all radios); set it on one channel only
---@field editableName? boolean whether the preset name can be edited

---@class AircraftPanelRadio
---@field ID? string radio identifier used in installed panelRadio definitions
---@field name string localized radio name
---@field displayUnits? string Mission Editor display units, such as "MHz" or "kHz"; range and channel frequencies remain in MHz
---@field range AircraftRadioBand|AircraftRadioBand[] supported frequency range(s)
---@field channels table<integer, AircraftRadioChannel> preset channels

---@class AircraftCountermeasureAllocation
---@field default integer default cartridge count
---@field increment integer Mission Editor spinner step; allocations are rounded down to a multiple
---@field chargeSz integer capacity units per cartridge; spinner maximum = SingleChargeTotal / chargeSz
---@field maxCharges? integer caps the spinner maximum below SingleChargeTotal / chargeSz

---@class AircraftPassiveCountermeasures
---@field CMDS_Edit boolean true enables the Mission Editor chaff/flare spinners; nil or false disables them
---@field ChaffNoEdit? boolean true disables only the chaff spinner
---@field SingleChargeTotal integer shared dispenser capacity in charge units; the Mission Editor reduces the other type when chaff + flare exceed it
---@field CMDS_Incrementation? integer no effect; per-type increment is used
---@field chaff AircraftCountermeasureAllocation chaff cartridge allocation
---@field flare AircraftCountermeasureAllocation flare cartridge allocation
---@field preferred_flare_kind? integer unknown; 2 on F-16C, FA-18C, A-6E

---@class AircraftCountermeasureSystems
---@field ECM? string|string[] installed ECM equipment name(s)
---@field DISPENSER? string installed countermeasure dispenser name
---@field IRCM? string installed infrared-countermeasure equipment name

---@class AircraftCountermeasureDispenser
---@field dir AircraftVec3 ejection direction in aircraft/model space
---@field pos AircraftVec3 ejection position in aircraft/model space
