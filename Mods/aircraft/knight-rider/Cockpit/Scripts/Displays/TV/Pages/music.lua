-- Music player (Systems/Music_Player.lua; DATA on the roof console): a header, the playlist and a status line
-- (tv.list). The list shows LINES songs around the selection and scrolls with it; the selected line is red, the playing
-- song has a ">". Texts: KITT_MUSIC_HEADER, KITT_MUSIC_LINE_<n>, KITT_MUSIC_STATUS; the selection: KITT_MUSIC_CURSOR.
local LINES = 9 -- as in Music_Player.lua

return function(page, tv)
    tv.list(page, "KITT_MUSIC", LINES)
end
