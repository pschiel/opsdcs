---@meta
---@diagnostic disable: missing-fields
---------------------------------------------------------------------------
--- Environment: radio command script
--- Used by: `comm.lua`; see `$DCS_GAME_ROOT/Scripts/UI/RadioCommandDialogPanel/RadioCommandDialogsPanel.lua`
---
--- Direct globals are selected by RadioCommandDialogsPanel.initialize (e.g. utils,
--- world, coalition); data.base is the dialog's broader base _G, not the SSE state.
--- In SP, data.base.net is nil. data.base.env.mission and data.base.env.warehouses are tables;
--- their presence does not imply that editing them changes live simulation state or the saved .miz.
---------------------------------------------------------------------------

--- Options passed to Scripts/UI/RadioCommandDialogPanel/Config/LockOnAirplane.lua.
---@class LockOnAirplaneMenuOptions
---@field fighter? boolean Enables the Go Pincher menu.
---@field radar? boolean Enables the Radar menu and AWACS radar option.
---@field ECM? boolean Enables the ECM menu.
---@field refueling? boolean Enables Fly to Tanker and loads the Tanker menu.
---@field naval? boolean Includes ships in ATC airbase categories.

---@class data
---@field base data.base Dialog base _G, separate from the comm.lua script's selected globals.
---@field pUnit table Player unit
---@field pComm table data.pComm:sendRawMessage(command, messageParameters)
---@field initialized boolean
---@field worldEventHandlers table World event handles handle world events and passes them into RadioCommandDialogsPanel.onEvent()
---@field msgHandlers table Message handlers converts messages into internal events and passes them into RadioCommandDialogsPanel.onEvent()
---@field menus table menu
---@field menuOther table Misson command menu (contains name, submenu.name, submenu.items)
---@field menuEmbarkToTransport table Misson command menu (contains name, submenu.name, submenu.items)
---@field curCommunicatorId number Device ID of the current (transmitting) communicator; set natively when a communicator becomes current.
---@field intercomId? number Set by initialize or setIntercom; absent when nil.
---@field communicators table<integer, avRadioGUI> By cockpit device ID: every radio whose device script defines `GUI` (../dcs-device/references/stubs/devices/avRadios.lua), plus plain `avIntercom` as interphone "INTERCOM".
---@field VoIP boolean
---@field showingOnlyPresentRecepients boolean Easy Comms. False lists every recipient, also Ground Crew in the air (no reply there).
---@field highlighting boolean
---@field radioAutoTune boolean
---@field recepientInfo boolean
---@field rootItem table rootItem.builders?
---@field customUnitProperties table # 'AddPropAircraft' in the module entry description (lua) -> wsInitData.AddPropList (cpp) -> RadioCommandDialogsPanel.data.customUnitProperties (lua). table["PropertyName"] = {value = 0, str_value = ""}

---Dialog base _G; exposes some APIs also documented in `../dcs-sse/references/stubs/sse.lua` (e.g. world, coalition, missionCommands, trigger, timer, env), but is a distinct runtime with different availability. In SP, world.searchObjects from comm.lua finds units near the player.
---@class data.base
---@field ["package"] table Package environment.
---@field require fun(module: string): any
---@field DCS DCS
---@field Export ExportApi
---@field db db
---@field lfs lfs
---@field io iolib
---@field os oslib
---@field GetDevice fun(deviceId: number): avDevice
---@field GetIndicator fun(indicatorId: number): ccIndicator
---@field [string] any Other base _G globals.

---------------------------------------------------------------------------
--- comm.lua globals (env table built in RadioCommandDialogsPanel.initialize)
---------------------------------------------------------------------------

---Radio dialog state shared with RadioCommandDialogsPanel.
---@type data
data = {}

---Native radio message IDs (`Message.wMsg*`), e.g. Message.wMsgLeaderGroundToggleWheelChocks.
---@type table<string, integer>
Message = {}

---Menu command that sends a radio message: `command = sendMessage.new(Message.wMsgX, ...)`.
---perform() sends `data.pComm:sendRawMessage(command, parameters)`.
---@class sendMessage
---@field command integer
---@field parameters any[]
sendMessage = {}

---@param command integer Message.wMsg* ID.
---@param ... any Message parameters.
---@return sendMessage
function sendMessage.new(command, ...) end

---@param parameters table
function sendMessage:perform(parameters) end

---@return table receiver Receiver of the current dialog.
function getSelectedReceiver() end

--- Player radio menu (F-key comm menu) of the local player unit. Reachable from outside the menu
--- through `net.dostring_in("server", ...)`: the state is named `server`/`scripting` and exists in single player.
---@class RadioCommandDialogsPanel
---@field curDialogIt table Current page: `curDialogIt.element_.menu.items[n].name` is the item on F<n>; `curDialogIt.element_.menuCaption:getText()` is the page caption.
RadioCommandDialogsPanel = {}

---@return boolean # menu visible
function RadioCommandDialogsPanel.isVisible() end

---@param on boolean
function RadioCommandDialogsPanel.setShowMenu(on) end

--- Makes the main page ("Main": Flight, Wingman, ATC, Ground Crew, ...) current. After an ATC request the ATC dialog page stays current and iCommandToggleCommandMenu reopens it.
function RadioCommandDialogsPanel.switchToMainMenu() end

--- Selects item F<n> of the current page, as pressing F<n> does: opens a submenu or sends the command; the menu closes after a command.
---@param n integer
function RadioCommandDialogsPanel.selectMenuItem(n) end
