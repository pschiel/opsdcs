-- Development hook loader for opsdcs-api
dofile("E:/src/opsdcs/Scripts/Hooks/opsdcs-api/opsdcs-api.lua")

-- Development hook loader for opsdcs-crew-hook
-- make sure basedir has a trailing slash
_G.OpsdcsCrewBasedir = "E:/src/opsdcs/Scripts/Mission/opsdcs-crew/"
dofile(OpsdcsCrewBasedir .. "opsdcs-crew-hook.lua")

-- Development hook loader for goldeneye
-- make sure basedir has a trailing slash
_G.GoldeneyeBasedir = "E:/src/opsdcs/Scripts/Mission/goldeneye/"
dofile(GoldeneyeBasedir .. "goldeneye-hook.lua")
