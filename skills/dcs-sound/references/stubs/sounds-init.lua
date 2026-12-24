---@meta
---------------------------------------------------------------------------
--- Environment: cockpit `sounds_init.lua`; loaded when device_init.lua defines MainPanel.
--- Shares _G with device_init.lua and clickabledata.lua; not with mainpanel_init.lua.
--- Clickable sound assets and playback: `SKILL.md`.
---------------------------------------------------------------------------

---@class CockpitClickableSound
---@field [1] string sdef_key: VFS path under `Sounds/sdef/`, without the `.sdef` extension.

---@type table<integer, CockpitClickableSound> sounds[sound_id] maps the ID used by clickabledata.lua to its sound.
sounds = {}
