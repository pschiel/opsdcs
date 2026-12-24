---@meta
------------------------------------------------------------------------------
--- Global: `db`
--- Environments: `gui`, `server`, `scripting`
------------------------------------------------------------------------------

---@class db
---@field Callnames table
---@field Countermeasures table
---@field Countries table
---@field CountriesByName table
---@field DefaultCountry table
---@field FormationID table
---@field Formations table
---@field Pods table
---@field Seasons table
---@field Sensors table
---@field Targets table
---@field Units table
---@field Weapons table
---@field callnamesRussia table
---@field localization table
---@field objectIconByType table
---@field rates table
---@field roles table
---@field typesNavPoints table
db = {}

function db.aircraftCallnames() end

function db.declare_service_life_unit() end

function db.doesCallsignHasNumericPart() end

function db.getCallnames() end

function db.getCallnamesRefPoints() end

function db.getCountryOfOrigin() end

function db.getHistoricalCountres() end

function db.getUnitCallnames() end

function db.getUnitCallnames2() end

function db.getYearsLauncher() end

function db.getYearsLocal() end

function db.isWesternCallnames() end
