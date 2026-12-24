-- Class: avLuaDevice
-- Music player: plays the audio files of its playlists (mp3, wav, wma; each folder sorted by name) one after the other.
-- The EFM plays them through Windows (EFM/src/cockpit/music.cpp: DCS's audio engine cannot read mp3 or files added
-- after its start), so new files only need a mission restart. Only with power.
-- Playlists: Saved Games/DCS/Config/kitt_music.lua (SETTINGS), read at the mission start; without it, no songs.
--   playlists = {
--       { name = "80s Superhits", folder = "D:/MP3/Various Artists/80s Superhits" },
--       "D:/MP3/Some Other Album", -- only the folder: the name is the folder's name
--   }
--   volume = 0.8 -- optional, 0..1 at the start
-- Commands (device_commands.MUSIC_PLAYER):
--   RUN, STOP, FWD and REW on the roof console (Roof_Console.lua): PLAY plays the current song (at first the first one
--   of the shown playlist), STOP stops it, NEXT and PREVIOUS play the next or previous song of the playing playlist
--   On the music page (Center_Console.lua): SELECT moves the selection (arrows), PLAY_SELECTED plays it (OK), VOLUME
--   steps the volume (+ and -), PLAYLIST shows the previous or next playlist (N, E); the song that plays goes on
-- At the end of a song the next one of its playlist plays; after the last one, the first again.
-- Parameters for the EFM: KITT_MUSIC_REQUEST, _ACTION, _FILE, _VOLUME (music.cpp). From it: KITT_MUSIC_STATE,
-- _POSITION, _LENGTH.
-- For the page (Displays/TV/Pages/music.lua): KITT_MUSIC_HEADER (playlist name, its number / count),
-- KITT_MUSIC_LINE_1 .. _<LINES> (the shown playlist around the selection; it scrolls), KITT_MUSIC_CURSOR (line of the
-- selection), KITT_MUSIC_STATUS.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")

local SETTINGS = lfs.writedir() .. "Config/kitt_music.lua"
local EXTENSIONS = { mp3 = true, wav = true, wma = true }
local VOLUME, VOLUME_STEP = 0.8, 0.1 -- 0..1: start (unless the settings have one), step of + and -
local LINES = 9                      -- lines of the list on the page (Pages/music.lua)
local TITLE_LENGTH = 28              -- characters of a title or playlist name on the page
local PLAY, STOP = 1, 2              -- KITT_MUSIC_ACTION
local STATE = { STOPPED = 0, PLAYING = 1, ENDED = 2, FAILED = 3 } -- KITT_MUSIC_STATE
local SETTLE = 1.0                   -- s after a request until the EFM's state counts

local commands = device_commands.MUSIC_PLAYER
local request = get_param_handle("KITT_MUSIC_REQUEST")
local action = get_param_handle("KITT_MUSIC_ACTION")
local file = get_param_handle("KITT_MUSIC_FILE")
local volume_param = get_param_handle("KITT_MUSIC_VOLUME")
local state = get_param_handle("KITT_MUSIC_STATE")
local position = get_param_handle("KITT_MUSIC_POSITION")
local length = get_param_handle("KITT_MUSIC_LENGTH")
local header_param = get_param_handle("KITT_MUSIC_HEADER")
local cursor_param = get_param_handle("KITT_MUSIC_CURSOR")
local status_param = get_param_handle("KITT_MUSIC_STATUS")
local line_params = {}
for line = 1, LINES do line_params[line] = get_param_handle("KITT_MUSIC_LINE_" .. line) end
request:set(0)

local lists = {}      -- { name, songs = { { path, name, title } } }, in the order of the settings
local shown = 1       -- the playlist on the page ...
local selected = 1    -- ... its selected song ...
local top = 1         -- ... and the song on the first line
local list = 1        -- the playlist that plays (or played last) ...
local current = 1     -- ... and its song
local volume = VOLUME
local playing = false -- we asked the EFM to play (until STOP)
local played = false  -- something played since the mission start: PLAY goes on with it
local sent_at = 0     -- model time of the last request
local failures = 0    -- songs in a row that could not be played
local power = false

-- Text for the page: upper case, only the characters of the TV font, at most TITLE_LENGTH
local function page_text(text)
    -- One ? per UTF-8 letter outside the font, then for any other byte outside it
    return text:upper():gsub("[\192-\253][\128-\191]*", "?"):gsub("[^\32-\126]", "?"):sub(1, TITLE_LENGTH)
end

-- The songs of a folder, sorted by file name
local function scan(folder)
    local songs = {}
    local ok, iterator, dir = pcall(lfs.dir, folder)
    if not ok then
        log.write("KITT.Music", log.WARNING, "cannot read " .. folder)
        return songs
    end
    for name in iterator, dir do
        local extension = name:match("%.([^.]+)$")
        if extension and EXTENSIONS[extension:lower()] then
            songs[#songs + 1] = { path = folder .. "/" .. name, name = name }
        end
    end
    table.sort(songs, function(a, b) return a.name:lower() < b.name:lower() end)
    for _, song in ipairs(songs) do
        song.title = page_text((song.name:gsub("%.[^.]+$", ""):gsub("^%d+[-_ .]*", ""):gsub("_", " ")))
    end
    return songs
end

-- The playlists of SETTINGS, run in an environment of their own
local function load_settings()
    lists = {}
    local chunk, err = loadfile(SETTINGS)
    if not chunk then
        log.write("KITT.Music", log.INFO, "no playlists: " .. tostring(err))
        return
    end
    local settings = {}
    setfenv(chunk, settings)
    local ok, run_err = pcall(chunk)
    if not ok then
        log.write("KITT.Music", log.WARNING, SETTINGS .. ": " .. tostring(run_err))
        return
    end
    if type(settings.volume) == "number" then volume = math.max(0, math.min(1, settings.volume)) end
    for _, entry in ipairs(type(settings.playlists) == "table" and settings.playlists or {}) do
        local folder = type(entry) == "table" and entry.folder or entry
        if type(folder) == "string" then
            folder = folder:gsub("\\", "/"):gsub("/+$", "")
            local name = type(entry) == "table" and entry.name or folder:match("([^/]+)$") or folder
            local songs = scan(folder)
            lists[#lists + 1] = { name = page_text(name), songs = songs }
            log.write("KITT.Music", log.INFO, string.format("%d songs in %s", #songs, folder))
        end
    end
end

local function songs_of(index) return lists[index] and lists[index].songs or {} end

-- The page: the window of LINES songs follows the selection (scrolling)
local function show_list()
    local songs = songs_of(shown)
    if selected < top then top = selected end
    if selected > top + LINES - 1 then top = selected - LINES + 1 end
    header_param:set(lists[shown] and string.format("%s  %d/%d", lists[shown].name, shown, #lists) or "NO PLAYLISTS")
    for line = 1, LINES do
        local index = top + line - 1
        local song = songs[index]
        local mark = (playing and shown == list and index == current) and ">" or " "
        line_params[line]:set(song and string.format("%s%2d %s", mark, index, song.title) or " ")
    end
    cursor_param:set(#songs > 0 and selected - top + 1 or 0)
end

local function clock(seconds)
    seconds = math.max(0, math.floor(seconds + 0.5))
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function show_status()
    local now = math.floor(state:get() + 0.5)
    local word = #songs_of(shown) == 0 and not playing and "NO SONGS" or playing and now == STATE.PLAYING and "PLAY" or
        playing and "WAIT" or "STOP"
    status_param:set(string.format("%s %s/%s  VOL %d", word, clock(playing and position:get() or 0),
        clock(playing and length:get() or 0), math.floor(volume * 100 + 0.5)))
end

local function send(what)
    action:set(what)
    if what == PLAY then file:set(songs_of(list)[current].path) end
    request:set(request:get() + 1)
    sent_at = get_model_time()
end

local function play(list_index, index)
    if not songs_of(list_index)[index] then return end
    list, current, playing, played = list_index, index, true, true
    send(PLAY)
    show_list()
end

local function stop()
    if playing then send(STOP) end
    playing = false
    show_list()
end

-- The next or previous song of the playing playlist, at once; the page follows it
local function step(by)
    local count = #songs_of(list)
    if count == 0 then return end
    local index = (current - 1 + by) % count + 1
    shown, selected = list, index
    play(list, index)
end

function post_initialize()
    load_settings()
    volume_param:set(volume)
    show_list()
    show_status()
end

function SetCommand(command, value)
    if command == device_commands.POWER then
        power = value > 0
        if not power then stop() end
        return
    end
    if not power then return end
    if command == commands.SELECT then
        selected = math.max(1, math.min(math.max(1, #songs_of(shown)), selected + (value > 0 and 1 or -1)))
        show_list()
    elseif command == commands.VOLUME then
        volume = math.max(0, math.min(1, volume + (value > 0 and VOLUME_STEP or -VOLUME_STEP)))
        volume_param:set(volume)
        show_status()
    elseif command == commands.PLAYLIST then
        if #lists > 0 then
            shown = (shown - 1 + (value > 0 and 1 or -1)) % #lists + 1
            selected, top = shown == list and current or 1, 1
            show_list()
        end
    elseif value <= 0 then
        return
    elseif command == commands.PLAY_SELECTED then
        play(shown, selected)
    elseif command == commands.PLAY then
        if played then play(list, current) else play(shown, selected) end
    elseif command == commands.STOP then
        stop()
    elseif command == commands.NEXT then
        step(1)
    elseif command == commands.PREVIOUS then
        step(-1)
    end
end

make_default_activity(0.2)

function update()
    show_list() -- also again after the page has set its texts at the mission start
    show_status()
    -- A song ended (or could not be played): the next one
    if not playing or get_model_time() - sent_at < SETTLE then return end
    local now = math.floor(state:get() + 0.5)
    if now == STATE.PLAYING then failures = 0 end
    if now == STATE.FAILED then
        failures = failures + 1
        if failures >= #songs_of(list) then -- none plays: stop
            stop()
            return
        end
    end
    if now == STATE.ENDED or now == STATE.FAILED then step(1) end
end
