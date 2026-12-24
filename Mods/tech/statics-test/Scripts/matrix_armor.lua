-- armour run: 5 stock ground targets x 11 weapons = 55 rounds, grass lanes, 800 m
---@diagnostic disable-next-line: undefined-global -- defined by Scripts/strike_test.lua in the SSE
local S = StrikeTest
S.results = {}
S.lanes(10, 200, 100)
local targets = {
  {host = "T-72B", vehicles = 1},
  {host = "T-72B", vehicles = 3},
  {host = "M-1 Abrams", vehicles = 1},
  {host = "BMP-2", vehicles = 1},
  -- SA-11 site: aim at the radar, launcher 30 m to the side
  {host = "SA-11 Buk SR 9S18M1", vehicles = 2, vehicleSpacing = 30,
   vehicleTypes = {"SA-11 Buk LN 9A310M1", "SA-11 Buk SR 9S18M1"}},
}
local MK82, MK84 = "{BCE4E030-38E9-423E-98ED-24BE3DA87C32}", "{AB8B8299-F1CC-4359-89B5-2172E0CF4A5A}"
local weapons = {
  {clsid = MK82, weaponType = 240, dist = 3300, fuze_label = "default"},
  {clsid = MK84, weaponType = 240, dist = 3300, fuze_label = "default"},
  {clsid = "{GBU-38}", settings = S.fuze("{GBU-38}", 0), fuze_label = "FMU-152 0 ms"},
  {clsid = "{GBU-38}", settings = S.fuze("{GBU-38}", 0.025), fuze_label = "FMU-152 25 ms"},
  {clsid = "{GBU-31}", settings = S.fuze("{GBU-31}", 0), fuze_label = "FMU-152 0 ms"},
  {clsid = "{GBU-31}", settings = S.fuze("{GBU-31}", 0.025), fuze_label = "FMU-152 25 ms"},
  {clsid = "{GBU-31V3B}", settings = S.fuze("{GBU-31V3B}", 0), fuze_label = "FMU-152 0 ms"},
  {clsid = "{444BA8AE-82A7-4345-842E-76154EFCCA46}", weaponType = 4161536, fuze_label = "default"},
  {clsid = "{69DC8AE7-8F77-427B-B8AA-B19D3F478B66}", weaponType = 4161536, fuze_label = "default"},
  {clsid = "{CBU_105}", weaponType = 2147485694, settle = 30, fuze_label = "default"},
  {clsid = "{CBU_103}", weaponType = 2147485694, settle = 30, fuze_label = "default"},
}
local runs = {}
for _, t in ipairs(targets) do
  for _, w in ipairs(weapons) do
    ---@type table<string, any>
    local r = {offset = 100, inside = {}}
    for k, v in pairs(t) do r[k] = v end
    for k, v in pairs(w) do r[k] = v end
    runs[#runs + 1] = r
  end
end
return S.series(#runs, {runs = runs})

