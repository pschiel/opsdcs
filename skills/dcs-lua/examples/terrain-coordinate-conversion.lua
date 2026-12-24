-- Convert between latitude/longitude and DCS local x/z for a terrain from its Terrain.GetTerrainConfig UTM data (GUI environment).
-- local coordinates = dofile("terrain-coordinate-conversion.lua")
-- local x, y = coordinates.latLonToLocal("Syria", 33.5, 36.3)
-- Mission tables call the second horizontal axis y; runtime Vec3 calls it z.
--
-- Open the terrain in the Mission Editor, then read utmzone, fnorthing,
-- dcs_origin_x/y, and SW/NE_bound with Terrain.GetTerrainConfig(key).
-- northp is fnorthing ~= 10000000; SW/NE bounds are converted from km to meters.
local M = {}

-- Exact values read from initialized terrains through Terrain.GetTerrainConfig.
M.maps = {
    Afghanistan = {
        utmZone = 41,
        northp = true,
        dcsOriginEasting = 800150,
        dcsOriginNorthing = 3759657,
        localBounds = {
            minX = -1180000,
            minZ = -534000,
            maxX = 532000,
            maxZ = 757000,
        },
    },
    Caucasus = {
        utmZone = 36,
        northp = true,
        dcsOriginEasting = 599517,
        dcsOriginNorthing = 4998115,
        localBounds = {
            minX = -600000,
            minZ = -560000,
            maxX = 380000,
            maxZ = 1130000,
        },
    },
    GermanyCW = {
        utmZone = 34,
        northp = true,
        dcsOriginEasting = 464572.38,
        dcsOriginNorthing = 6061633.128,
        localBounds = {
            minX = -600000,
            minZ = -1100000,
            maxX = 200000,
            maxZ = -300000,
        },
    },
    Iraq = {
        utmZone = 38,
        northp = true,
        dcsOriginEasting = 427710,
        dcsOriginNorthing = 3680057,
        localBounds = {
            minX = -950000,
            minZ = -500000,
            maxX = 440000,
            maxZ = 850000,
        },
    },
    Kola = {
        utmZone = 34,
        northp = true,
        dcsOriginEasting = 562702,
        dcsOriginNorthing = 7543625,
        localBounds = {
            minX = -315000,
            minZ = -900000,
            maxX = 900000,
            maxZ = 856000,
        },
    },
    MarianaIslands = {
        utmZone = 55,
        northp = true,
        dcsOriginEasting = 261582,
        dcsOriginNorthing = 1491840,
        localBounds = {
            minX = -300000,
            minZ = -800000,
            maxX = 1000000,
            maxZ = 800000,
        },
    },
    MarianaIslandsWWII = {
        utmZone = 55,
        northp = true,
        dcsOriginEasting = 261582,
        dcsOriginNorthing = 1491840,
        localBounds = {
            minX = -300000,
            minZ = -500000,
            maxX = 1000000,
            maxZ = 500000,
        },
    },
    Nevada = {
        utmZone = 11,
        northp = true,
        dcsOriginEasting = 693996.81,
        dcsOriginNorthing = 4410028.064,
        localBounds = {
            minX = -600000,
            minZ = -450000,
            maxX = 0,
            maxZ = 225000,
        },
    },
    Normandy = {
        utmZone = 30,
        northp = true,
        dcsOriginEasting = 695526,
        dcsOriginNorthing = 5484813,
        localBounds = {
            minX = -130000,
            minZ = -230000,
            maxX = 260000,
            maxZ = 260000,
        },
    },
    PersianGulf = {
        utmZone = 40,
        northp = true,
        dcsOriginEasting = 424244,
        dcsOriginNorthing = 2894933,
        localBounds = {
            minX = -460000,
            minZ = -900000,
            maxX = 800000,
            maxZ = 800000,
        },
    },
    SinaiMap = {
        utmZone = 36,
        northp = true,
        dcsOriginEasting = 330778,
        dcsOriginNorthing = 3325313,
        localBounds = {
            minX = -500000,
            minZ = -280000,
            maxX = 500000,
            maxZ = 560000,
        },
    },
    Syria = {
        utmZone = 37,
        northp = true,
        dcsOriginEasting = 217199,
        dcsOriginNorthing = 3879866,
        localBounds = {
            minX = -460000,
            minZ = -400000,
            maxX = 380000,
            maxZ = 500000,
        },
    },
}

-- DCS normal-mode conversion matches GeographicLib UTMUPS using WGS-84.
local a = 6378137
local f = 1 / 298.257223563
local k0 = 0.9996
local falseEasting = 500000
local falseNorthing = 10000000
local radiansPerDegree = math.pi / 180
local degreesPerRadian = 180 / math.pi

local n = f / (2 - f)
local n2, n3 = n * n, n * n * n
local n4, n5, n6 = n2 * n2, n2 * n3, n3 * n3
local A = a / (1 + n) * (1 + n2 / 4 + n4 / 64 + n6 / 256)
local e2 = f * (2 - f)
local e = math.sqrt(e2)
local e2m = 1 - e2

-- GeographicLib's order-6 Krueger forward and inverse series coefficients.
local alpha = {
    n / 2 - 2 * n2 / 3 + 5 * n3 / 16 + 41 * n4 / 180 - 127 * n5 / 288 + 7891 * n6 / 37800,
    13 * n2 / 48 - 3 * n3 / 5 + 557 * n4 / 1440 + 281 * n5 / 630 - 1983433 * n6 / 1935360,
    61 * n3 / 240 - 103 * n4 / 140 + 15061 * n5 / 26880 + 167603 * n6 / 181440,
    49561 * n4 / 161280 - 179 * n5 / 168 + 6601661 * n6 / 7257600,
    34729 * n5 / 80640 - 3418889 * n6 / 1995840,
    212378941 * n6 / 319334400,
}

local beta = {
    n / 2 - 2 * n2 / 3 + 37 * n3 / 96 - n4 / 360 - 81 * n5 / 512 + 96199 * n6 / 604800,
    n2 / 48 + n3 / 15 - 437 * n4 / 1440 + 46 * n5 / 105 - 1118711 * n6 / 3870720,
    17 * n3 / 480 - 37 * n4 / 840 - 209 * n5 / 4480 + 5569 * n6 / 90720,
    4397 * n4 / 161280 - 11 * n5 / 504 - 830251 * n6 / 7257600,
    4583 * n5 / 161280 - 108847 * n6 / 3991680,
    20648693 * n6 / 638668800,
}

local function sinh(value)
    return (math.exp(value) - math.exp(-value)) / 2
end

local function cosh(value)
    return (math.exp(value) + math.exp(-value)) / 2
end

local function asinh(value)
    return math.log(value + math.sqrt(value * value + 1))
end

local function atanh(value)
    return 0.5 * math.log((1 + value) / (1 - value))
end

local function hypot(x, y)
    return math.sqrt(x * x + y * y)
end

local function mapInfo(mapName)
    return assert(M.maps[mapName], "unknown terrain: " .. tostring(mapName))
end

local function normalizeLongitude(value)
    return (value + 180) % 360 - 180
end

local function taupf(tau)
    -- Geographic latitude tangent to conformal latitude tangent.
    local tau1 = hypot(1, tau)
    local sigma = sinh(e * atanh(e * tau / tau1))
    return hypot(1, sigma) * tau - sigma * tau1
end

local function tauf(taup)
    -- GeographicLib's Newton iteration for the inverse conformal transform.
    local tau = taup / e2m
    for _ = 1, 5 do
        local tau1 = hypot(1, tau)
        local sigma = sinh(e * atanh(e * tau / tau1))
        local current = hypot(1, sigma) * tau - sigma * tau1
        local delta = (taup - current) * (1 + e2m * tau * tau)
            / (e2m * tau1 * hypot(1, current))
        tau = tau + delta
        if math.abs(delta) < 1e-14 then break end
    end
    return tau
end

local function latLonToUtm(info, latitude, longitude)
    -- DCS forces one UTM zone across each terrain instead of selecting per point.
    local longitude0 = info.utmZone * 6 - 183
    local phi = latitude * radiansPerDegree
    local lambda = normalizeLongitude(longitude - longitude0) * radiansPerDegree
    local tau = math.tan(phi)
    local taup = taupf(tau)
    local cosLambda = math.cos(lambda)
    local xiPrime = math.atan2(taup, cosLambda)
    local etaPrime = asinh(math.sin(lambda) / hypot(taup, cosLambda))
    local xi, eta = xiPrime, etaPrime

    for index = 1, 6 do
        local angle = 2 * index
        xi = xi + alpha[index] * math.sin(angle * xiPrime) * cosh(angle * etaPrime)
        eta = eta + alpha[index] * math.cos(angle * xiPrime) * sinh(angle * etaPrime)
    end

    local easting = falseEasting + k0 * A * eta
    local northing = k0 * A * xi + (info.northp and 0 or falseNorthing)
    return easting, northing
end

local function utmToLatLon(info, easting, northing)
    local xi = (northing - (info.northp and 0 or falseNorthing)) / (k0 * A)
    local eta = (easting - falseEasting) / (k0 * A)
    local xiPrime, etaPrime = xi, eta

    for index = 1, 6 do
        local angle = 2 * index
        xiPrime = xiPrime - beta[index] * math.sin(angle * xi) * cosh(angle * eta)
        etaPrime = etaPrime - beta[index] * math.cos(angle * xi) * sinh(angle * eta)
    end

    local sinhEta = sinh(etaPrime)
    local taup = math.sin(xiPrime) / hypot(sinhEta, math.cos(xiPrime))
    local latitude = math.atan(tauf(taup)) * degreesPerRadian
    local longitude = info.utmZone * 6 - 183
        + math.atan2(sinhEta, math.cos(xiPrime)) * degreesPerRadian
    return latitude, normalizeLongitude(longitude)
end

function M.latLonToLocal(mapName, latitude, longitude)
    local info = mapInfo(mapName)
    local easting, northing = latLonToUtm(info, latitude, longitude)
    -- DCS local x is UTM northing; local z is UTM easting.
    return northing - info.dcsOriginNorthing, easting - info.dcsOriginEasting
end

function M.localToLatLon(mapName, x, z)
    local info = mapInfo(mapName)
    return utmToLatLon(
        info,
        z + info.dcsOriginEasting,
        x + info.dcsOriginNorthing
    )
end

return M
