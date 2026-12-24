-- Atari 800 XL text screen (Systems/Atari.lua publishes ATARI_LINE_1..24), with scanlines on this page only.
-- Its device keeps running on every channel.
return function(channel, tv)
    local atari = tv.new_screen({ gate = { "TV_CHANNEL", channel } })
    atari:clear()
    atari:print_rows("ATARI_LINE_", true)
    atari:scanlines()
end
