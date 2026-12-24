-- Run this in the DCS GUI environment. It writes the current numeric Input
-- actions to references/iCommands.lua.
local opsdcsRoot = assert(os.getenv("OPSDCS_ROOT"), "OPSDCS_ROOT is not set"):gsub("\\", "/")
local skillsPath = opsdcsRoot .. "/skills"
local outputPath = rawget(_G, "ICommandsOutputPath") or skillsPath .. "/dcs-lua/references/iCommands.lua"
local actions = assert(require("Input").getEnvTable().Actions, "Input Actions table is unavailable")

local entries = {}
for name, id in pairs(actions) do
    if type(name) == "string" and type(id) == "number" then
        entries[#entries + 1] = { name = name, id = id }
    end
end
table.sort(entries, function(a, b)
    if a.id == b.id then return a.name < b.name end
    return a.id < b.id
end)

local lines = {
    "---@meta",
    "-- Input action IDs: globals in input profiles (`Input/<Unit>/<device>/default.lua`).",
    "-- Generated from the current DCS GUI runtime: require(\"Input\").getEnvTable().Actions",
    "-- Regenerate with examples/generate-icommands-reference.lua in the GUI environment;",
    "-- set ICommandsOutputPath to override the destination.",
    "",
}
for _, entry in ipairs(entries) do
    lines[#lines + 1] = string.format("%s = %d", entry.name, entry.id)
end
lines[#lines + 1] = ""

local file, err = io.open(outputPath, "w")
assert(file, err)
file:write(table.concat(lines, "\n"))
file:close()

return string.format("wrote %d Input actions to %s", #entries, outputPath)
