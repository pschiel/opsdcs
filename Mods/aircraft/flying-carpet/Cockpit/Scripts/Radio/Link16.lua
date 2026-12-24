-- Class: avLuaDevice
-- Datalink computer: parses the messages received by the native terminals
-- (EFM/src/cockpit/link16.cpp) and keeps one track per aircraft for the displays (Atari LINK16.BAS).
--
-- Input (native): LINK16_MSG_SEQ and the ring LINK16_MSG_01..MESSAGE_RING, each
-- "<terminal type>,<sender object id>,<message text>"; message seq is in slot
-- ((seq - 1) % MESSAGE_RING) + 1.
--
-- Sources, merged by object id (the sender's, or the tracked aircraft's for J,23):
--   P  J2.2 PPLI (422.75 MHz): the sender's own position
--   T  TADIL J,16 (1092.5 MHz): the sender's own position and track number
--   S  TADIL J,23 (1092.5 MHz): AWACS surveillance track with identity and type
--   J13.2 (422.75 MHz) and TADIL J,60 (1092.5 MHz) add the sender's type.
-- Position, altitude, speed and course come from the newest positional message.
--
-- Output:
--   LINK16_RX_P / _T / _S       messages received per source
--   LINK16_TRACK_nn_{ID,SRC,TN,IDENT,TYPE,LAT,LON,ALT,SPD,CRS} for nn = 01..TRACK_SLOTS,
--   sorted by ID; unused rows have ID 0. SRC is three characters, P/T/S or "-" per source;
--   IDENT is the J,23 identity (3 friend, 6 hostile; -1 unknown); TYPE the type code
--   (see TYPE_NAMES in Systems/Atari.lua); ALT ft, SPD kt, CRS deg.

local MESSAGE_RING = 64 -- must match LINK16_MESSAGE_RING in link16.cpp
local UPDATE_STEP = 0.05
local TRACK_SLOTS = 20

make_default_activity(UPDATE_STEP)

-- Message fields (1-based, the message name first). Course is sent negative.
--   source: P/T/S letter; key: field with the tracked object id (else the sender's)
local FORMATS = {
    -- J2.2,...,alt ft (16),,lat (18),lon (19),course (20),speed kt (21),...
    ["J2.2"] = { source = "P", alt = 16, lat = 18, lon = 19, crs = 20, spd = 21 },
    -- TADIL J,16,flag,alt,lat,lon,course,speed,callsign,?,mission unit id,track number (12),object id
    ["TADIL J,16"] = { source = "T", alt = 4, lat = 5, lon = 6, crs = 7, spd = 8, tn = 12 },
    -- TADIL J,23,track number (3),alt,identity (5),lat,lon,course,speed,?,?,type (12),tracked object id (13)
    ["TADIL J,23"] = { source = "S", tn = 3, alt = 4, ident = 5, lat = 6, lon = 7, crs = 8, spd = 9, type = 12, key = 13 },
    -- J13.2,unit,type (3),...: sender status
    ["J13.2"] = { type = 3 },
    -- TADIL J,60,track number (3),?,fuel?,type (6),...: sender status
    ["TADIL J,60"] = { tn = 3, type = 6 },
}
local SOURCES = { "P", "T", "S" }
-- Seconds without a message before a source is dropped (J2.2 about every 0.4 s, the
-- TADIL messages about every 10 s); a track without sources is removed.
local SOURCE_TIMEOUT = { P = 15, T = 30, S = 30 }

local tracks = {} -- object id -> track
local received = { P = 0, T = 0, S = 0 }
local received_handles = {}
for _, source in ipairs(SOURCES) do received_handles[source] = get_param_handle("LINK16_RX_" .. source) end

local slots = {}
for i = 1, TRACK_SLOTS do
    local base = string.format("LINK16_TRACK_%02d_", i)
    local slot = {}
    for _, field in ipairs({ "ID", "SRC", "TN", "IDENT", "TYPE", "LAT", "LON", "ALT", "SPD", "CRS" }) do
        slot[field] = get_param_handle(base .. field)
    end
    slots[i] = slot
end

local sequence_handle = get_param_handle("LINK16_MSG_SEQ")
local ring = {}
for i = 1, MESSAGE_RING do ring[i] = get_param_handle(string.format("LINK16_MSG_%02d", i)) end
local last_sequence = 0
local lost = 0
local clock = 0

-- Comma-separated fields, empty fields kept.
local function split(text)
    local fields = {}
    for field in (text .. ","):gmatch("([^,]*),") do fields[#fields + 1] = field end
    return fields
end

-- Message name: first field, or the first two for "TADIL J,<n>".
local function message_kind(fields)
    if fields[1] == "TADIL J" or fields[1] == "TADIL C" then return fields[1] .. "," .. (fields[2] or "") end
    return fields[1]
end

local function number(fields, index)
    return index and tonumber(fields[index]) or nil
end

-- Updates the track of one ring entry "<type>,<sender>,<text>".
local function handle_message(entry)
    if type(entry) ~= "string" then return end
    local _, sender, text = entry:match("^(%d+),(%d+),(.*)$")
    if not text then return end
    local fields = split(text)
    local format = FORMATS[message_kind(fields)]
    if not format then return end
    local key = format.key and number(fields, format.key) or tonumber(sender)
    if not key or key <= 0 then return end

    local track = tracks[key]
    if not track then
        -- Status messages only add to known tracks.
        if not format.source then return end
        track = { id = key, heard = {} }
        tracks[key] = track
    end
    local type_code = number(fields, format.type)
    if type_code and type_code > 0 then track.type = type_code end
    local tn = number(fields, format.tn)
    if tn and tn > 0 then track.tn = tn end
    if not format.source then return end

    local lat, lon = number(fields, format.lat), number(fields, format.lon)
    if not lat or not lon then return end
    track.lat, track.lon = lat, lon
    track.alt = number(fields, format.alt) or track.alt
    track.spd = number(fields, format.spd) or track.spd
    local course = number(fields, format.crs)
    if course then track.crs = course % 360 end
    local ident = number(fields, format.ident)
    if ident then track.ident = ident end
    track.heard[format.source] = clock
    received[format.source] = received[format.source] + 1
end

-- Reads the ring entries published since the last update.
local function read_ring()
    local sequence = sequence_handle:get()
    if type(sequence) ~= "number" then return end
    if sequence < last_sequence then last_sequence = 0 end -- terminals rebuilt
    if sequence - last_sequence > MESSAGE_RING then
        lost = lost + (sequence - last_sequence - MESSAGE_RING)
        if log and log.info then
            log.info(string.format("[flying-carpet] LINK16: %d messages lost in total; raise MESSAGE_RING", lost))
        end
        last_sequence = sequence - MESSAGE_RING
    end
    for seq = last_sequence + 1, sequence do
        handle_message(ring[((seq - 1) % MESSAGE_RING) + 1]:get())
    end
    last_sequence = sequence
end

-- Drops timed-out sources and tracks; returns the source letters ("PT-") or nil.
local function sources_of(track)
    local letters, any = "", false
    for _, source in ipairs(SOURCES) do
        local heard = track.heard[source]
        if heard and clock - heard <= SOURCE_TIMEOUT[source] then
            letters, any = letters .. source, true
        else
            track.heard[source] = nil
            letters = letters .. "-"
        end
    end
    return any and letters or nil
end

local function set_slot(slot, track, letters)
    slot.ID:set(track and track.id or 0)
    if not track then return end
    slot.SRC:set(letters)
    slot.TN:set(track.tn or 0)
    slot.IDENT:set(track.ident or -1)
    slot.TYPE:set(track.type or 0)
    slot.LAT:set(track.lat)
    slot.LON:set(track.lon)
    slot.ALT:set(track.alt or 0)
    slot.SPD:set(track.spd or 0)
    slot.CRS:set(track.crs or 0)
end

-- Writes the tracks sorted by ID.
local function publish()
    local sorted, letters = {}, {}
    for key, track in pairs(tracks) do
        local sources = sources_of(track)
        if sources then
            sorted[#sorted + 1] = track
            letters[track] = sources
        else
            tracks[key] = nil
        end
    end
    table.sort(sorted, function(a, b) return a.id < b.id end)
    for _, source in ipairs(SOURCES) do received_handles[source]:set(received[source]) end
    for i = 1, TRACK_SLOTS do set_slot(slots[i], sorted[i], sorted[i] and letters[sorted[i]]) end
end

function update()
    clock = clock + UPDATE_STEP
    read_ring()
    publish()
end

need_to_be_closed = false
