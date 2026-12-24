---@meta
------------------------------------------------------------------------------
--- Global/module: `lfs`
--- Availability: environment-dependent; see owning environment stub.
------------------------------------------------------------------------------

---@class lfs
lfs = {}

function lfs.add_location() end

--- Returns a table of file attributes (mode = file/directory, modification, size).
---@param path string
---@param attribute string
---@return table
function lfs.attributes(path, attribute) end

--- Changes the current directory.
---@param path string
function lfs.chdir(path) end

function lfs.create_lockfile() end

--- Returns install directory.
---@return string
function lfs.currentdir() end

function lfs.del_location() end

--- Returns a table of files and directories in the specified path.
---@param path string
---@return table
function lfs.dir(path) end

--- Returns drives.
---@return table
function lfs.locations() end

--- Returns the MD5 hash of a file.
---@param path string
---@return string
function lfs.md5sum(path) end

--- Creates a directory.
---@param path string
function lfs.mkdir(path) end

--- Returns the normalized path.
---@param path string
---@return string
function lfs.normpath(path) end

--- Returns the absolute path of a file.
---@param path string
---@return string
function lfs.realpath(path) end

--- Removes a directory.
---@param path string
function lfs.rmdir(path) end

--- Returns the temporary directory (`AppData\Local\Temp\DCS`).
---@return string
function lfs.tempdir() end

--- Returns the path to the Saved Games directory.
---@return string
function lfs.writedir() end
