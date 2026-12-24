-- big recorded run: 3 stock targets x 18 configs = 54 rounds, all 800 m
---@diagnostic disable-next-line: undefined-global -- defined by Scripts/strike_test.lua in the SSE
local S = StrikeTest
S.results = {}
S.lanes(10, 200, 0)
local targets = {{host = "Shelter"}, {host = ".Ammunition depot", inside = {}}, {host = ".Command Center", inside = {}}}
local runs = {}
local function add(t, r)
  r.host, r.inside = t.host, t.inside
  runs[#runs + 1] = r
end
local function fz(t, clsid, d)
  add(t, {clsid = clsid, settings = S.fuze(clsid, d), fuze_label = string.format("FMU-152 %d ms", d * 1000)})
end
for _, t in ipairs(targets) do
  for _, d in ipairs({0, 0.005, 0.025, 0.06, 0.18}) do fz(t, "{GBU-31V3B}", d) end
  add(t, {clsid = "{GBU-31V3B}", fuze_label = "FMU-143 default 30 ms"})
  for _, d in ipairs({0, 0.005, 0.025, 0.06}) do fz(t, "{GBU-31}", d) end
  for _, d in ipairs({0, 0.005, 0.025, 0.06}) do fz(t, "{GBU-38}", d) end
  add(t, {clsid = "{AB8B8299-F1CC-4359-89B5-2172E0CF4A5A}", weaponType = 240, dist = 3300, fuze_label = "default"})
  add(t, {clsid = "{BCE4E030-38E9-423E-98ED-24BE3DA87C32}", weaponType = 240, dist = 3300, fuze_label = "default"})
  add(t, {clsid = "LAU_117_AGM_65G", weaponType = 4161536, fuze_label = "default"})
  add(t, {clsid = "{444BA8AE-82A7-4345-842E-76154EFCCA46}", weaponType = 4161536, fuze_label = "default"})
end
return S.series(#runs, {runs = runs})
