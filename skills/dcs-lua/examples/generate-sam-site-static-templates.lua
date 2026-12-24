-- Run in the DCS GUI environment to convert a SAM-site GeoJSON file into one
-- static-template Lua file per supported terrain. Override the global
-- SamSiteGeoJsonPath and SamSiteOutputDirectory values before loading if needed.

local geoJsonPath = rawget(_G, "SamSiteGeoJsonPath") or assert(os.getenv("USERPROFILE"), "USERPROFILE is not set"):gsub("\\", "/") .. "/Downloads/Surface-to-Air-Missile-Sites-Worldwide-ClimateViewer-3D.geojson"
local templatePrefix = rawget(_G, "SamSiteTemplatePrefix") or "sam-template-"
local opsdcsRoot = assert(os.getenv("OPSDCS_ROOT"), "OPSDCS_ROOT is not set"):gsub("\\", "/")
local skillsPath = opsdcsRoot .. "/skills"
local coordinateScriptPath = rawget(_G, "SamSiteCoordinateScriptPath")
    or skillsPath .. "/dcs-lua/examples/terrain-coordinate-conversion.lua"
local outputDirectory = rawget(_G, "SamSiteOutputDirectory") or lfs.writedir() .. "StaticTemplate/"

local coordinateConverter = dofile(coordinateScriptPath)

local function launcherRing(typeName, count, radius)
    local units = {}
    for index = 1, count do
        local angle = (index - 1) * 2 * math.pi / count
        units[#units + 1] = {
            type = typeName,
            x = math.cos(angle) * radius,
            y = math.sin(angle) * radius,
            heading = angle + math.pi,
        }
    end
    return units
end

local function append(target, source)
    for _, value in ipairs(source) do target[#target + 1] = value end
    return target
end

local layouts = {
    ["SA-2"] = append({
        { type = "SNR_75V", x = 0, y = 0 },
        { type = "p-19 s-125 sr", x = -120, y = 0 },
    }, launcherRing("S_75M_Volhov", 6, 250)),
    ["SA-3"] = append({
        { type = "snr s-125 tr", x = 0, y = 0 },
        { type = "p-19 s-125 sr", x = -120, y = 0 },
    }, launcherRing("5p73 s-125 ln", 4, 180)),
    ["SA-5"] = append({
        { type = "RPC_5N62V", x = 0, y = 0 },
        { type = "RLS_19J6", x = -300, y = 0 },
    }, launcherRing("S-200_Launcher", 6, 500)),
    ["SA-6"] = append({
        { type = "Kub 1S91 str", x = 0, y = 0 },
    }, launcherRing("Kub 2P25 ln", 4, 100)),
    ["HAWK"] = append({
        { type = "Hawk pcp", x = 0, y = 0 },
        { type = "Hawk sr", x = -120, y = 0 },
        { type = "Hawk tr", x = 120, y = 0 },
        { type = "Hawk cwar", x = 0, y = 120 },
    }, launcherRing("Hawk ln", 6, 220)),
}

local function readFile(path)
    local file, err = io.open(path, "rb")
    assert(file, err)
    local content = file:read("*a")
    file:close()
    return content
end

local function writeFile(path, content)
    local file, err = io.open(path, "wb")
    assert(file, err)
    file:write(content)
    file:close()
end

local function serialize(value, indent)
    local valueType = type(value)
    if valueType == "string" then return string.format("%q", value) end
    if valueType ~= "table" then return tostring(value) end

    indent = indent or ""
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)

    local lines = { "{" }
    for _, key in ipairs(keys) do
        lines[#lines + 1] = string.format(
            "%s    [%s] = %s,",
            indent,
            serialize(key),
            serialize(value[key], indent .. "    ")
        )
    end
    lines[#lines + 1] = indent .. "}"
    return table.concat(lines, "\n")
end

local nextId = 1000
local function newId()
    nextId = nextId + 1
    return nextId
end

local function makeGroup(siteIndex, featureType, x, y, layout)
    local groupName = string.format("%s-%03d", featureType, siteIndex)
    local units = {}
    for unitIndex, entry in ipairs(layout) do
        units[#units + 1] = {
            unitId = newId(),
            name = string.format("%s-%02d", groupName, unitIndex),
            type = entry.type,
            skill = "Average",
            x = x + entry.x,
            y = y + entry.y,
            heading = entry.heading or 0,
            playerCanDrive = true,
        }
    end

    return {
        groupId = newId(),
        name = groupName,
        task = "Ground Nothing",
        hidden = false,
        visible = false,
        units = units,
        route = {
            points = {
                {
                    x = x,
                    y = y,
                    alt = 0,
                    type = "Turning Point",
                    action = "Off Road",
                    speed = 0,
                    ETA = 0,
                    ETA_locked = true,
                    speed_locked = true,
                    task = { id = "ComboTask", params = { tasks = {} } },
                },
            },
        },
        start_time = 0,
    }
end

local geoJson = assert(net.json2lua(readFile(geoJsonPath)), "invalid GeoJSON")
local theatres = {}
for theatre in pairs(coordinateConverter.maps) do theatres[#theatres + 1] = theatre end
table.sort(theatres)

if outputDirectory:sub(-1) ~= "/" and outputDirectory:sub(-1) ~= "\\" then
    outputDirectory = outputDirectory .. "/"
end
lfs.mkdir(outputDirectory)

local results = {}
for _, theatre in ipairs(theatres) do
    local bounds = coordinateConverter.maps[theatre].localBounds
    local groups = {}
    local siteIndex = 0
    nextId = 1000

    for _, feature in ipairs(geoJson.features or {}) do
        local location = feature.geometry and feature.geometry.coordinates
        local featureType = feature.properties and feature.properties.name
        local layout = layouts[featureType]
        if layout and type(location) == "table"
            and type(location[1]) == "number" and type(location[2]) == "number" then
            local longitude, latitude = location[1], location[2]
            local x, y = coordinateConverter.latLonToLocal(theatre, latitude, longitude)
            if x >= bounds.minX and x <= bounds.maxX
                and y >= bounds.minZ and y <= bounds.maxZ then
                siteIndex = siteIndex + 1
                groups[#groups + 1] = makeGroup(siteIndex, featureType, x, y, layout)
            end
        end
    end

    local templateName = templatePrefix .. theatre
    local staticTemplate = {
        name = templateName,
        theatre = theatre,
        desc = "",
        requiredModules = {},
        localization = { DEFAULT = {} },
        coalition = {
            neutrals = { name = "neutrals", country = {} },
            red = { name = "red", country = {} },
            blue = {
                name = "blue",
                country = {
                    {
                        id = 80,
                        name = "CJTF_BLUE",
                        vehicle = { group = groups },
                    },
                },
            },
        },
    }

    local outputPath = outputDirectory .. templateName .. ".stm"
    writeFile(outputPath, "staticTemplate = " .. serialize(staticTemplate) .. "\n")
    results[#results + 1] = string.format("%s=%d", theatre, #groups)
    log.write("sam-template", log.INFO, string.format("wrote %d sites to %s", #groups, outputPath))
end

return table.concat(results, ", ")
