-- GUI window (DialogLoader EditBox, toggled with toggleHotkey) that writes the entered number to
-- the Export parameter parameterName.
-- Copy this hook into Saved Games/DCS/Scripts/Hooks/ or load it with dofile().
-- The EditBox runs in GUI, writes a client-local parameter in Export, and uses
-- the internal mission state only for optional on-screen feedback.

local parameterName = "INPUT_FIELD_VALUE"
local showMissionFeedback = true
local logTag = "export-parameter-input"
local toggleHotkey = "Ctrl+Shift+F9"

local DialogLoader = require("DialogLoader")
local Skin = require("Skin")
local dialog = {
    type = "Window",
    params = {
        bounds = { { x = 100, y = 100, w = 300, h = 100 } },
        draggable = true,
        hasCursor = true,
        text = "Enter number (Ctrl+Shift+F9)",
    },
    children = {
        Input = {
            type = "EditBox",
            params = {
                bounds = { x = 10, y = 20, w = 280, h = 25 },
                hintText = "Enter a numeric value",
                multiline = false,
                readOnly = false,
                text = "",
            },
            skin = { params = { name = "editBoxNew" } },
        },
    },
}
local window
local hidden = false

log.write(logTag, log.INFO, "Hook loaded; dialog is inline")

if _G.ExportParameterInputWindow then
    _G.ExportParameterInputWindow:kill()
    _G.ExportParameterInputWindow = nil
end

local function createWindow()
    log.write(logTag, log.INFO, "Creating window")
    -- File equivalent: DialogLoader.spawnDialogFromFile("path/to/window.dlg")
    window = DialogLoader.spawnWidget("dialog", dialog)
    if not window then
        log.write(logTag, log.ERROR, "Could not create inline dialog")
        return
    end
    _G.ExportParameterInputWindow = window
    window:setBounds(100, 100, 300, 100)
    window:setVisible(true)
    window:setHasCursor(true)
    log.write(logTag, log.INFO, "Window created")

    local defaultSkin = window:getSkin()
    local hiddenSkin = Skin.windowSkinChatMin()

    local function show()
        window:setSkin(defaultSkin)
        window.Input:setVisible(true)
        window:setHasCursor(true)
        window:setText("Enter number (" .. toggleHotkey .. ")")
        hidden = false
    end

    local function hide()
        window:setSkin(hiddenSkin)
        window.Input:setVisible(false)
        window:setHasCursor(false)
        hidden = true
    end

    local function toggle()
        if hidden then show() else hide() end
    end

    function window:onClose()
        hide()
    end

    window:addHotKeyCallback(toggleHotkey, toggle)

    function window.Input:onChange()
        local text = self:getText()
        local value = tonumber(text)
        log.write(logTag, log.INFO, "Input changed: " .. tostring(text))
        if not value then
            log.write(logTag, log.WARNING, "Input is not numeric")
            return
        end

        local code = ("get_param_handle(%q):set(%.17g)"):format(parameterName, value)
        local result, ok = net.dostring_in("export", code)
        log.write(logTag, log.INFO, "Export bridge: ok=" .. tostring(ok) .. " result=" .. tostring(result))
        if not ok then
            log.write(logTag, log.ERROR, "Export bridge failed: " .. tostring(result))
            return
        end

        if showMissionFeedback then
            local message = string.format("Setting %s to: %s", parameterName, value)
            local feedbackResult, feedbackOk = net.dostring_in(
                "mission",
                ("a_out_text_delay(%q, 10, false, 0)"):format(message)
            )
            log.write(
                logTag,
                log.INFO,
                "Mission feedback: ok=" .. tostring(feedbackOk) .. " result=" .. tostring(feedbackResult)
            )
        end
    end

    show()
end

createWindow()
