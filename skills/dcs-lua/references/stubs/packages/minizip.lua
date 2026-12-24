---@meta
------------------------------------------------------------------------------
--- Module: `require("minizip")`
------------------------------------------------------------------------------

---MIZ/archive helper module.
---@class minizip
minizip = {}

--- Closes MIZ file.
function minizip.unzClose() end

--- Returns current file name when iterating.
---@return string
function minizip.unzGetCurrentFileName() end

--- Sets iterator to first file in the MIZ.
function minizip.unzGoToFirstFile() end

--- Sets iterator to next file in the MIZ. Returns false when there are no more files.
---@return boolean
function minizip.unzGoToNextFile() end

--- Locates a file in the MIZ and sets iterator to it. Returns false if not found.
---@param filename string
---@return boolean
function minizip.unzLocateFile(filename) end

--- Opens a MIZ. Mode `"rb"`; unclear if `"w"` works too.
---@param filename any
---@param mode any
function minizip.unzOpen(filename, mode) end

--- Returns the content of the current file.
---@return any
function minizip.unzReadAllCurrentFile() end

--- Unpacks the current file to a path. Returns true on success.
---@param path string
---@return boolean
function minizip.unzUnpackCurrentFile(path) end

--- Adds a file from disk to the MIZ. Returns true on success.
---@param fileInMiz string
---@param path string
---@return boolean
function minizip.zipAddFile(fileInMiz, path) end

function minizip.zipAppend() end

--- Closes MIZ file.
function minizip.zipClose() end

--- Creates a MIZ.
---@param filename string
---@return minizip
function minizip.zipCreate(filename) end
