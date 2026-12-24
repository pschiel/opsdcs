---@meta
------------------------------------------------------------------------------
--- Global/module: `os` (standard Lua 5.1; LuaLS supplies the typed standard declarations)
--- Availability: environment-dependent; see owning environment stub.
--- Members in DCS (GUI, SSE, Export): clock, date, difftime, execute, getenv, getpid, open_uri,
--- remove, rename, time. Absent: exit, setlocale, tmpname.
------------------------------------------------------------------------------

--- Opens a URI with the system's default handler (DCS addition).
---@param uri string
function os.open_uri(uri) end

--- Returns the DCS process ID (DCS addition).
---@return integer
function os.getpid() end
