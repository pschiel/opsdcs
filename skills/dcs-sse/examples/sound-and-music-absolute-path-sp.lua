-- SP only: mission radio commands bridge to the local GUI sound module.
local musicPlaylist = { "D:/Sounds/dangerzone.ogg" }
local soundFile = "D:/Sounds/test.ogg"

missionCommands.addCommand("Play music", nil, function()
    local code = string.format(
        "local s=require('sound');s.setMusicGain(0.9);s.playMusic({%q})",
        musicPlaylist[1]
    )
    net.dostring_in("gui", code)
end)

missionCommands.addCommand("Stop music", nil, function()
    net.dostring_in("gui", "require('sound').stopMusic()")
end)

missionCommands.addCommand("Play sound", nil, function()
    local code = string.format(
        "local s=require('sound');s.setEffectsGain(0.95);s.playSound(%q)",
        soundFile
    )
    net.dostring_in("gui", code)
end)
