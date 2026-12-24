---@meta
---------------------------------------------------------------------------
--- Environment: livery `Liveries/<target>/<livery>/description.lua`
--- Channel meanings and the channels without a Lua constant: ../../SKILL.md.
--- Also available: _G, dofile, and _(text), which returns text unchanged.
--- Missing: pairs, type, tostring, string, table, math, print, error, pcall,
--- require, io, os, current_mod_path, get_dcs_plugin_path.
--- An undefined global is nil: a misspelled constant gives no Lua error by itself.
---------------------------------------------------------------------------

---Texture channel constants (`textureChannel` in a livery entry).
DIFFUSE = 0
NORMAL_MAP = 1
SPECULAR = 2
DECAL = 3
DIRT = 4
DAMAGE = 5
PUDDLES = 6
SNOW = 7
SELF_ILLUMINATION = 8
AMBIENT_OCCLUSION = 9
ROUGHNESS_METALLIC = 13
FLIR = 16

---Readable value for `useVfs`: load from the mounted texture paths.
FROM_PATHS = true

---`{ materialName, textureChannel, textureName, useVfs }`
---@class LiveryEntry
---@field [1] string materialName: EDM material/section name.
---@field [2] integer textureChannel: channel constant or number.
---@field [3] string textureName: texture file (extension optional), `../<folder>/name` (useVfs = false), `$LIVERIES/...` or `$GLOBAL/...` (useVfs omitted), `empty`, or runtime name (`mfdN`, `mirrors`, `mirrorsN`).
---@field [4]? boolean useVfs: true or omitted resolves through mounted VFS texture paths; false loads from the livery folder. No fallback between them.

---Displayed livery name; nil: folder name.
---@type string?
name = nil

---Displayed name in one game language: `name_<language>`.
---@type string?
name_en = nil
---@type string?
name_ru = nil
---@type string?
name_cn = nil
---@type string?
name_de = nil

---Texture replacements; `{}` for an argument-only livery.
---@type LiveryEntry[]
livery = {}

---Country short names the livery is listed for, e.g. {"USA", "ISR"}; nil: all.
---@type string[]?
countries = nil

---Placement in the livery list, lowest first.
---@type number?
order = nil

---Fixed model argument values: [argument] = value.
---@type table<integer, number>?
custom_args = nil
