-- GP bombs with a delay on grass (100 m off the runway)
---@diagnostic disable-next-line: undefined-global -- defined by Scripts/strike_test.lua in the SSE
local S = StrikeTest
S.results = {}
S.lanes(10, 200, 100)
local runs = {}
local function add(host, clsid, d)
  runs[#runs + 1] = {host = host, inside = {}, offset = 100, clsid = clsid, settings = S.fuze(clsid, d),
    fuze_label = string.format("FMU-152 %d ms, grass", d * 1000)}
end
add("StaticsTest-Bunker", "{GBU-31}", 0.025)
add("StaticsTest-Bunker", "{GBU-38}", 0.025)
add(".Command Center", "{GBU-31}", 0.025)
add("Shelter", "{GBU-31}", 0.025)
return S.series(#runs, {runs = runs})
