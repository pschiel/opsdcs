-- Live control of the DCS UI from the `gui` Lua state: main menu, multiplayer server list and role
-- screens, briefing, Debriefing, and the Mission Editor (open, create, author, save, run).
-- Loading this file opens no screen and changes no mission.
-- Stub: ../dcs-hooks/references/stubs/gui.lua; editor model: dcs-mission.
--
-- Use: dcs_control.py lua --env gui --code "UI = dofile('<path>/gui-live-control.lua')", then
-- further --env gui calls such as "return UI.getState()". Each function asserts its preconditions.
-- Actions returning { queued = true } complete on later frames: poll UI.getState() for the result.
--
-- Editor document: me_mission.mission; its path is me_mission.mission.path (nil until first save),
-- me_mission.originalMission is the baseline of isMissionModified(), me_mission.getTempMissionPath()
-- the temp copy. The running mission's path is GET /mission (the path given to /mission/start);
-- DCS.getMissionFilename() can report a temp copy instead.
-- Editor modules for calls not wrapped here: me_mission, me_toolbar, me_map_window, me_db_api, Mission.*.
--
-- Edit-run loop (DCS started once without a mission): saveMission(path) -> openBriefing() ->
-- startMission() -> stopMission() -> returnFromDebriefing(); the editor is back when getState()
-- shows mapVisible = true and the expected missionPath. End missions with stopMission() (player-facing
-- End Mission); after DCS.stopMission() the old Debriefing stays behind the next Briefing. To switch
-- to another mission file use `dcs_control.py mission start`, which first walks back to the main menu.

local M = {}
local waitScreen = require("me_wait_screen")

local function callOrNil(fn)
    local ok, value = pcall(fn)
    if ok then return value end
    return nil
end

-- Read-only UI and editor state. Visibility flags can overlap.
function M.getState()
    local missionModule = type(me_mission) == "table" and me_mission or nil
    local mission = missionModule and type(missionModule.mission) == "table" and missionModule.mission or nil
    local coalitionController = type(package) == "table" and package.loaded
        and package.loaded["Mission.CoalitionController"] or nil
    local coalitionPanel = type(package) == "table" and package.loaded
        and package.loaded["Mission.CoalitionPanel"] or nil
    local mpCoalitionDialog = type(package) == "table" and package.loaded
        and package.loaded["MultiplayerSelectCoalitionDialog"] or nil
    local mpRole = type(package) == "table" and package.loaded
        and package.loaded["MultiplayerSelectRole"] or nil
    local pathSaved
    local modified
    local theatre = mission and mission.theatre or nil
    local message = type(MsgWindow) == "table" and MsgWindow.handlerLastMsg or nil

    if mission and theatre == nil and type(coalitionController) == "table"
        and type(coalitionController.getSelectedTheatreOfWarName) == "function"
    then
        theatre = coalitionController.getSelectedTheatreOfWarName()
    end

    if mission and missionModule and type(missionModule.getMissionPathIsSaved) == "function" then
        pathSaved = callOrNil(missionModule.getMissionPathIsSaved)
    end
    if mission and missionModule and type(missionModule.isMissionModified) == "function" then
        modified = callOrNil(missionModule.isMissionModified)
    end

    return {
        -- Shared UI layers.
        mainMenuOpen = openMainMenu == true,
        waitVisible = callOrNil(waitScreen.getVisible) or false,
        messageVisible = message ~= nil and callOrNil(function() return message.window:getVisible() end) or false,
        briefingVisible = type(BriefingDialog) == "table" and type(BriefingDialog.getVisible) == "function"
            and callOrNil(BriefingDialog.getVisible) or false,
        pauseMenuVisible = type(GameMenu) == "table" and type(GameMenu.getVisible) == "function"
            and callOrNil(GameMenu.getVisible) or false,
        debriefingVisible = type(panel_debriefing) == "table"
            and type(panel_debriefing.b_refly) == "table"
            and panel_debriefing.b_refly:getVisible(true) == true,
        -- returnScreen is the destination after Debriefing, not a visibility flag.
        debriefingReturnScreen = type(panel_debriefing) == "table" and panel_debriefing.returnScreen or nil,
        -- Multiplayer role and server screens.
        mpCoalitionSelectVisible = type(mpCoalitionDialog) == "table"
            and type(mpCoalitionDialog.window) == "table"
            and mpCoalitionDialog.window:getVisible(true) == true,
        mpRoleVisible = type(mpRole) == "table" and type(mpRole.isVisible) == "function"
            and mpRole.isVisible() == true,
        mpServerListVisible = type(panel_server_list) == "table" and type(panel_server_list.window) == "table"
            and panel_server_list.window:getVisible(true) == true,
        -- Mission Editor document and panels.
        preflightBriefingVisible = type(panel_autobriefing) == "table"
            and type(panel_autobriefing.flyBtn) == "table"
            and panel_autobriefing.flyBtn:getVisible(true) == true,
        newMissionSettingsVisible = type(coalitionPanel) == "table" and type(coalitionPanel.isVisible) == "function"
            and coalitionPanel.isVisible() == true,
        mapVisible = type(me_map_window) == "table" and type(me_map_window.getVisible) == "function"
            and callOrNil(me_map_window.getVisible) or false,
        editorModulesAvailable = type(MainMenu) == "table"
            and type(me_toolbar) == "table"
            and type(me_map_window) == "table"
            and missionModule ~= nil,
        missionAvailable = mission ~= nil,
        theatre = theatre,
        missionPath = mission and mission.path or nil,
        pathSaved = pathSaved,
        modified = modified,
    }
end

-- Main menu and multiplayer: call the registered UI callbacks, not net.stop_game.
function M.openMultiplayerServerList()
    assert(openMainMenu == true, "main menu is not visible")
    assert(type(MainMenu) == "table" and type(MainMenu.tblCallbacks) == "table"
        and type(MainMenu.tblCallbacks.onMultiplayer) == "function", "Multiplayer menu callback is unavailable")
    MainMenu.tblCallbacks.onMultiplayer()
    return { queued = true }
end

-- In Choose Coalition, buttonRed/Blue:onChange() select a side; btnSpectate:onChange()
-- means SPECTATE before selection and JOIN afterward. JOIN opens the slots view.
-- The Disconnect handler is bound to the MP role screen's bottom-bar button.
-- It opens a confirmation; confirm before exiting the server list.
function M.requestMultiplayerDisconnect()
    local role = type(package) == "table" and package.loaded
        and package.loaded["MultiplayerSelectRole"] or nil
    assert(type(role) == "table" and type(role.isVisible) == "function" and role.isVisible() == true,
        "multiplayer role screen is not visible")
    assert(type(role.onChange_btnDisconnect) == "function", "Disconnect button handler is unavailable")
    role.onChange_btnDisconnect()
    return { queued = true, confirmationRequired = true }
end

-- The MP server browser Exit button clears its update loop and returns to the main menu.
function M.exitMultiplayerServerList()
    assert(type(panel_server_list) == "table" and type(panel_server_list.window) == "table"
        and panel_server_list.window:getVisible(true) == true, "multiplayer server list is not visible")
    assert(type(panel_server_list.btnExit) == "table" and panel_server_list.btnExit:getVisible(true) == true
        and panel_server_list.btnExit:getEnabled() == true and type(panel_server_list.btnExit.onChange) == "function",
        "multiplayer server list Exit button is unavailable")
    panel_server_list.btnExit:onChange()
    return { queued = true }
end

-- Mission Editor lifecycle and authoring.
function M.openEditor()
    assert(type(MainMenu) == "table" and type(MainMenu.onShowMissionEditor) == "function", "Mission Editor entry point is unavailable")
    if openMainMenu == true then
        MainMenu.onShowMissionEditor()
    end
    return M.getState()
end

function M.loadMission(path)
    assert(type(path) == "string" and path ~= "", "mission path is required")
    assert(openMainMenu ~= true, "open Mission Editor before loading a mission")
    assert(type(me_toolbar) == "table" and type(me_toolbar.loadMission) == "function", "Mission Editor toolbar is unavailable")

    me_toolbar.loadMission(path)
    -- Loading runs through the editor progress/update loop. Poll getState() for completion.
    return { queued = true, path = path }
end

-- New mission from the main menu; this path skips the confirmation that replacing a modified mission shows.
function M.openNewMissionDialog()
    assert(openMainMenu == true, "new-mission entry is only available from the main menu")
    assert(type(MainMenu) == "table" and type(MainMenu.showMissionEditorEmpty) == "function", "Mission Editor entry point is unavailable")
    assert(type(me_startEditor) == "table" and type(me_startEditor.onChange_New) == "function", "new-mission action is unavailable")

    MainMenu.showMissionEditorEmpty()
    me_startEditor.onChange_New()
    return true
end

-- Confirms New Mission Settings after selecting theatre and coalitions.
function M.confirmNewMission()
    local coalitionPanel = require("Mission.CoalitionPanel")
    assert(coalitionPanel.isVisible(), "New Mission Settings is not open")
    assert(type(onChange_Ok) == "function", "New Mission Settings confirmation is unavailable")

    onChange_Ok()
    return { queued = true }
end

local function requireEditor()
    assert(type(me_mission) == "table" and type(me_mission.mission) == "table", "Mission Editor is not open")
    assert(type(me_map_window) == "table", "Mission Editor map is unavailable")
    assert(type(Terrain) == "table", "Mission Editor terrain API is unavailable")
end

function M.saveMission(path)
    requireEditor()
    assert(type(path) == "string" and path ~= "", "mission path is required")
    assert(type(me_mission.save_mission_safe) == "function", "Mission Editor save function is unavailable")

    me_map_window.updateMissionMapCenter()
    local saved = me_mission.save_mission_safe(path, true)
    local state = M.getState()
    state.ok = saved
    return state
end

function M.openBriefing()
    requireEditor()
    assert(type(me_menubar) == "table" and type(me_menubar.onFly) == "function", "Fly Mission action is unavailable")

    me_menubar.onFly()
    return true
end

function M.startMission()
    assert(type(panel_autobriefing) == "table" and type(panel_autobriefing.flyBtnOnChange) == "function", "briefing Start action is unavailable")

    panel_autobriefing.flyBtnOnChange()
    return { queued = true }
end

-- Player-facing SP End Mission; unlike DCS.stopMission(), this performs UI cleanup.
function M.stopMission()
    assert(type(GameMenu) == "table" and type(GameMenu.Quit_onChange) == "function", "player End Mission action is unavailable")
    GameMenu.Quit_onChange()
    return { queued = true }
end

-- Post-mission return paths can lead to the menu, the editor, or Mission selection.
function M.returnFromDebriefing()
    assert(type(panel_debriefing) == "table" and type(panel_debriefing.onExit) == "function", "debriefing is unavailable")
    assert(type(panel_debriefing.b_refly) == "table" and panel_debriefing.b_refly:getVisible(true) == true,
        "debriefing is not visible")
    local destination = panel_debriefing.returnScreen
    assert(destination == "editor" or destination == "mainmenu" or destination == "openmission",
        "debriefing return destination is unsupported")
    assert(waitScreen.getVisible() ~= true, "return screen is still loading")
    panel_debriefing.onExit()
    return { queued = true, returnScreen = destination }
end

-- Call only when the Mission selection dialog is open; its window is local to me_openfile.
function M.cancelMissionSelection()
    assert(type(panel_openfile) == "table" and type(panel_openfile.onButtonCancel) == "function",
        "Mission selection Cancel action is unavailable")
    panel_openfile.onButtonCancel()
    return { queued = true }
end

function M.exitEditor(choice)
    requireEditor()
    assert(me_map_window.getVisible() == true, "Mission Editor map is not visible")
    assert(type(me_menubar) == "table" and type(me_menubar.onExit) == "function", "Mission Editor exit action is unavailable")
    assert(choice == nil or choice == "save" or choice == "discard" or choice == "cancel", "choice must be save, discard, or cancel")

    if choice == "cancel" then return { queued = false, choice = choice } end
    if me_mission.isMissionModified() then
        assert(choice == "save" or choice == "discard", "unsaved changes: choose save, discard, or cancel")
        if choice == "save" then
            assert(me_mission.mission.path, "save requires an existing mission path")
            assert(M.saveMission(me_mission.mission.path).ok, "Mission Editor save failed")
        end
        -- Exit performs the normal editor cleanup without opening the blocking save prompt.
        me_menubar.Exit()
    else
        me_menubar.onExit()
    end
    return { queued = true, choice = choice }
end

-- Mission Editor map and group authoring.
-- setCamera updates mission.map.centerX/Y; this also writes the zoom into mission.map.zoom, so a save keeps it.
function M.focusLatLon(latitude, longitude, scale)
    requireEditor()
    assert(type(latitude) == "number" and type(longitude) == "number", "latitude and longitude must be numbers")
    assert(type(scale) == "number" and scale > 0, "scale must be a positive number")

    local x, y = Terrain.convertLatLonToMeters(latitude, longitude)
    me_map_window.setCamera(x, y)
    me_map_window.setScale(scale)
    me_mission.mission.map.zoom = me_map_window.getScale()
    return x, y
end

-- Uses the editor's own sequence (create_group, insert_unit, insert_waypoint, update_group_map_objects)
-- and removes the partially created group when a step fails.
function M.addVehicleGroup(spec)
    requireEditor()
    assert(type(spec) == "table", "spec must be a table")
    assert(type(spec.country) == "string" and me_mission.missionCountry[spec.country], "country is unavailable in this mission")
    assert(type(spec.name) == "string" and spec.name ~= "", "group name is required")
    assert(type(spec.units) == "table" and #spec.units > 0, "at least one unit is required")

    local x, y = spec.x, spec.y
    if x == nil or y == nil then
        assert(type(spec.latitude) == "number" and type(spec.longitude) == "number", "x/y or latitude/longitude is required")
        x, y = Terrain.convertLatLonToMeters(spec.latitude, spec.longitude)
    end

    for index, unitSpec in ipairs(spec.units) do
        assert(type(unitSpec.type) == "string" and me_db_api.unit_by_type[unitSpec.type], "unknown unit type at index " .. index)
    end

    local group
    local ok, result = pcall(function()
        group = assert(me_mission.create_group(
            spec.country,
            "vehicle",
            spec.name,
            nil,
            nil,
            nil,
            me_mission.mission.start_time,
            x,
            y
        ), "group creation failed")
        group.task = spec.task or panel_vehicle.cdata.new_group_task

        local spacing = spec.spacing or 40
        for index, unitSpec in ipairs(spec.units) do
            local unitX = unitSpec.x or (x - spacing * (index - 1))
            local unitY = unitSpec.y or (y + spacing * (index - 1))
            me_mission.insert_unit(
                group,
                unitSpec.type,
                unitSpec.skill or "Average",
                index,
                unitSpec.name or (spec.name .. " " .. index),
                unitX,
                unitY,
                unitSpec.heading or spec.heading or 0
            )
        end

        local waypoint = me_mission.insert_waypoint(group, 1, panel_route.actions.offRoad, x, y, 0, 0)
        for _, unit in ipairs(group.units) do
            unit.alt = waypoint.alt
        end
        me_mission.update_group_map_objects(group)
        return group
    end)

    if not ok then
        if group then
            pcall(me_mission.remove_group, group)
        end
        error(result)
    end
    return result
end

return M
