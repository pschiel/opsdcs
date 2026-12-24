---@meta
------------------------------------------------------------------------------
--- Module: `require("sound")`
------------------------------------------------------------------------------

---@class sound
sound = {}

function sound.exit() end

--- Returns audio devices as `{ deviceId, displayName }` pairs.
---@return string[][] devices
function sound.getDevices() end

--- Returns speaker layouts as `{ layoutId, displayName }` pairs.
---@return string[][] layouts
function sound.getLayouts() end

---@class sound.WaveInfo
---@field length number Duration in seconds.

--- Reads metadata for a filesystem audio file or a mounted VFS wave path such as "Effects/Aircrafts/Engines/Distant_Jet_Flyby_S" (no extension); returns nil when the wave does not resolve.
---@param filename string
---@return sound.WaveInfo|nil info
function sound.getWaveInfo(filename) end

--- Initializes sound resources.
---@param wavePath string
---@param sdefPath string
function sound.init(wavePath, sdefPath) end

--- Pauses the current music.
function sound.pauseMusic() end

--- Plays a playlist (table of filenames).
---@param playlist table<string>
function sound.playMusic(playlist) end

--- Plays preview of a sound file.
---@param filename string
function sound.playPreview(filename) end

--- Plays a filesystem sound file (ogg or wav) or a mounted VFS wave path (no extension).
--- In GUI Lua, use the `wave:` path from Doc/Sounds/sdef_and_wave_list.txt, not the `.sdef` path; e.g. "Effects/Aircrafts/Engines/Distant_Jet_Flyby_S".
---@param filename string
function sound.playSound(filename) end

--- Resumes the current music.
function sound.resumeMusic() end

--- Sets effects gain.
---@param gain number
function sound.setEffectsGain(gain) end

--- Sets music gain.
---@param gain number
function sound.setMusicGain(gain) end

--- Stops the current music.
function sound.stopMusic() end

--- Stops the preview.
function sound.stopPreview() end

function sound.update() end

function sound.updateSettings() end
