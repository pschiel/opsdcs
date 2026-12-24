---@meta
------------------------------------------------------------------------------
--- net
--- Global: `net`
--- Availability: environment-dependent; see owning environment stub.
------------------------------------------------------------------------------

---@class net
---@field CHAT_ALL number
---@field CHAT_TEAM number
---@field ERR_BAD_CALLSIGN number
---@field ERR_BANNED number
---@field ERR_CONNECT_FAILED number
---@field ERR_DENIED_TRIAL_ONLY number
---@field ERR_INVALID_ADDRESS number
---@field ERR_INVALID_PASSWORD number
---@field ERR_KICKED number
---@field ERR_NOT_ALLOWED number
---@field ERR_PROTOCOL_ERROR number
---@field ERR_REFUSED number
---@field ERR_SERVER_FULL number
---@field ERR_TAINTED_CLIENT number
---@field ERR_THATS_OKAY number
---@field ERR_TIMEOUT number
---@field ERR_WRONG_VERSION number
---@field GAME_MODE_CONQUEST number
---@field GAME_MODE_LAST_MAN_STANDING number
---@field GAME_MODE_MISSION number
---@field GAME_MODE_TEAM_DEATH_MATCH number
---@field PS_CAR number
---@field PS_CRASH number
---@field PS_EJECT number
---@field PS_EXTRA_ALLY_AAA number
---@field PS_EXTRA_ALLY_FIGHTERS number
---@field PS_EXTRA_ALLY_SAM number
---@field PS_EXTRA_ALLY_TRANSPORTS number
---@field PS_EXTRA_ALLY_TROOPS number
---@field PS_EXTRA_ENEMY_AAA number
---@field PS_EXTRA_ENEMY_FIGHTERS number
---@field PS_EXTRA_ENEMY_SAM number
---@field PS_EXTRA_ENEMY_TRANSPORTS number
---@field PS_EXTRA_ENEMY_TROOPS number
---@field PS_LAND number
---@field PS_PING number
---@field PS_PLANE number
---@field PS_SCORE number
---@field PS_SHIP number
---@field RESUME_MANUAL number
---@field RESUME_ON_LOAD number
---@field RESUME_WITH_CLIENTS number
net = {}

--- Adds a ban record and kicks the player.
---@param id number Player ID.
---@param period number Ban duration in seconds.
---@param reason string Ban reason text.
---@return boolean|nil ok True on success.
function net.banlist_add(id, period, reason) end

--- Adds a ban record by UCID.
---@param ucid string Unique client identifier.
---@param period number Ban duration in seconds.
---@param reason string Ban reason text.
---@return boolean|nil ok True on success.
function net.banlist_add_by_ucid(ucid, period, reason) end

--- Returns the active ban list.
---@return table|nil bans Ban records array.
function net.banlist_get() end

--- Removes a ban record by UCID.
---@param ucid string Unique client identifier.
---@return boolean|nil ok True on success.
function net.banlist_remove(ucid) end

--- Checks integrity requirements for a server entry.
---@param server table|nil Server list entry.
---@return boolean|nil ok True when requirements pass.
function net.check_ic_requirements(server) end

--- Compares plain text password against stored hash.
---@param password string Plain text password.
---@param hash string Stored hash.
---@return boolean|nil ok True when password matches.
function net.check_password(password, hash) end

--- Executes Lua code in another internal state.
--- Does not cross the network: an MP client cannot access server-owned Lua states.
--- SP can bridge host/client states because they run in the same process.
---@param environment "mission"|"gui"|"export"|"server"|"config"|"scripting" Target state.
---@param code string Lua source.
---@return string|nil result Result string or error string.
---@return boolean|string|nil ok Success flag or secondary return value.
function net.dostring_in(environment, code) end

--- Forces a player into a slot.
---@param playerID number Player ID.
---@param sideId number Coalition side: 0 spectator, 1 red, 2 blue.
---@param slotId string Slot ID. Empty string moves player to spectators.
---@return boolean|nil ok True on success.
function net.force_player_slot(playerID, sideId, slotId) end

--- Returns chat messages from an index.
---@param from number Start index.
---@return table|nil history Chat records array.
---@return number|nil last_index Last chat index.
function net.get_chat_history(from) end

--- Returns default server settings.
---@return table|nil settings Default settings table.
function net.get_default_server_settings() end

--- Returns local runtime player ID.
--- SP host=0, MP host=1, MP client=2, dedicated=1.
---@return number playerID Local player ID.
function net.get_my_player_id() end

--- Returns a player's coalition side in the GUI state.
---@param playerID number Player ID.
---@return number sideID Coalition side: 0 spectator, 1 red, 2 blue.
function net.get_coalition(playerID) end

--- Returns player name.
---@param playerID number Player ID.
---@return string|nil name Player name.
function net.get_name(playerID) end

--- Returns player info table or one player attribute.
---@param playerID number Player ID.
---@param attribute string|nil Attribute name.
---@return net.playerinfo|string|number|boolean|nil value Player info table or attribute value.
function net.get_player_info(playerID, attribute) end

--- Returns connected player IDs.
---@return number[]|nil playerIDs Connected player ID list.
function net.get_player_list() end

--- Returns server host address used by UI.
---@return string|nil host Host address.
function net.get_server_host() end

--- Returns server player ID.
--- SP host=0, MP host=1, MP client=1, dedicated=1.
---@return number playerID Server player ID.
function net.get_server_id() end

--- Returns effective server settings.
---@return table|nil settings Server settings table.
function net.get_server_settings() end

--- Returns server uptime in seconds.
---@return number|nil seconds Uptime seconds.
function net.get_server_uptime() end

--- Returns session history rows.
---@param rowid number|nil Start row id.
---@param min_date number|nil Minimum unix timestamp.
---@param max_date number|nil Maximum unix timestamp.
---@return table|nil history Session rows.
---@return number|nil last_rowid Last row id.
function net.get_session_history(rowid, min_date, max_date) end

--- Returns side ID and slot ID for a player.
--- Commander seat slot format is `"1"`.
--- Additional multicrew seat slot format is `"1_2"`, `"1_3"`.
---@param playerID number Player ID.
---@return number|nil sideID Coalition side.
---@return string|nil slotID Slot ID.
function net.get_slot(playerID) end

--- Returns player statistics.
--- `net.get_stat(playerID)` returns a stats table.
--- `net.get_stat(playerID, statID)` returns one stat value.
---@param playerID number Player ID.
---@param statID number|string|nil Statistic selector.
---@return number|table|nil stat Statistic value or stats table.
function net.get_stat(playerID, statID) end

--- Returns password hash string.
---@param password string Plain text password.
---@return string|nil hash Password hash.
function net.hash_password(password) end

--- Checks whether address is loopback.
---@param address string IP address.
---@return boolean|nil ok True when loopback.
function net.is_loopback_address(address) end

--- Checks whether address is private.
---@param address string IP address.
---@return boolean|nil ok True when private range.
function net.is_private_address(address) end

--- Decodes JSON text to Lua value.
---@param json string JSON text.
---@return any value Lua value.
function net.json2lua(json) end

--- Kicks a player.
---@param playerId number Player ID.
---@param message string Kick message.
---@return boolean|nil ok True on success.
function net.kick(playerId, message) end

--- Loads one mission file.
---@param miz_filename string Mission path.
---@return any result Runtime-specific result.
function net.load_mission(miz_filename) end

--- Loads next mission from mission list.
---@return boolean|nil ok True on success.
function net.load_next_mission() end

--- Writes info message into LuaNET logger.
---@param message string Log message.
function net.log(message) end

--- Encodes Lua value to JSON string. A table with a numeric field `n` is encoded as an array of length `n`
--- and loses its other keys: `{n = 2, a = 1}` gives `[null,null]`; a string `n` is encoded normally.
---@param lua any Lua value.
---@return string json JSON text.
function net.lua2json(lua) end

--- Appends a mission to mission list.
---@param mission string Mission path.
---@return boolean|nil ok True on success.
function net.missionlist_append(mission) end

--- Clears mission list.
---@return boolean|nil ok True on success.
function net.missionlist_clear() end

--- Deletes one mission from mission list.
---@param mission_id number Mission index.
---@return boolean|nil ok True on success.
function net.missionlist_delete(mission_id) end

---@class net.MissionListState
---@field missionList string[] Mission file paths.
---@field listLoop boolean
---@field listShuffle boolean
---@field listStartIndex integer Current runtime start index.
---@field missionTheatres string[] Theatre names parallel to missionList.

--- Returns mission list state. Server only.
---@return net.MissionListState|nil missionlist Mission list table.
function net.missionlist_get() end

---@class net.InstalledTheatres
---@field theatres string[] Installed theatre identifiers.

--- Returns installed theatres table.
---@return net.InstalledTheatres|nil theatres Theatre list table.
function net.missionlist_get_installed_theatres() end

--- Moves mission position in mission list.
---@param old_id number Source index.
---@param new_id number Target index.
---@return boolean|nil ok True on success.
function net.missionlist_move(old_id, new_id) end

--- Runs mission by index.
---@param mission_id number Mission index.
---@return boolean|nil ok True on success.
function net.missionlist_run(mission_id) end

--- Sets mission list loop mode.
---@param loop boolean Loop enabled.
---@return any result Runtime-specific result.
function net.missionlist_set_loop(loop) end

--- Sets mission list shuffle mode.
---@param shuffle boolean Shuffle enabled.
---@return any result Runtime-specific result.
function net.missionlist_set_shuffle(shuffle) end

--- Injects a local chat message.
---@param message string Chat message.
---@param from number|nil Sender ID, 0 means system.
function net.recv_chat(message, from) end

--- Resets join-cooldown state for all players (GUI/WebGUI).
function net.resetJoinCooldownEndForAll() end

--- Resets join-cooldown state for one player (GUI/WebGUI).
---@param playerID number Player ID.
function net.resetJoinCooldownEndForPlayer(playerID) end

--- Restarts network session.
--- UI usage passes mission filename.
---@param mission_filename string|nil Mission path.
function net.restart(mission_filename) end

--- Deletes one screenshot entry.
---@param player_id number Player ID.
---@param key string|number Screenshot key.
---@return any result Runtime-specific result.
function net.screenshot_del(player_id, key) end

--- Requests screenshot capture for one player.
---@param player_id number Player ID.
---@return any result Runtime-specific result.
function net.screenshot_request(player_id) end

--- Sends chat message to all players or team only.
---@param message string Chat message.
---@param all boolean True for all, false for team.
---@return any result Runtime-specific result.
function net.send_chat(message, all) end

--- Sends direct chat message.
---@param message string Chat message.
---@param playerId number Target player ID. `net.CHAT_ALL` and `net.CHAT_TEAM` are valid targets.
---@param fromId number|nil Sender player ID override.
---@return any result Runtime-specific result.
function net.send_chat_to(message, playerId, fromId) end

--- Sends RPC error reply.
---@param sender_id number Sender player ID.
---@param request_id number Request ID.
---@param error_code number Error code.
---@param error_msg string Error message.
function net.send_rpc_error(sender_id, request_id, error_code, error_msg) end

--- Sends RPC request.
---@param dest_id number Destination player ID.
---@param method string RPC method name.
---@param params_json string JSON params payload.
---@param request_id number|nil Request ID.
---@return number|nil request_id Request ID.
function net.send_rpc_request(dest_id, method, params_json, request_id) end

--- Sends RPC result reply.
---@param sender_id number Sender player ID.
---@param request_id number Request ID.
---@param result_json string JSON result payload.
function net.send_rpc_result(sender_id, request_id, result_json) end

--- Returns server info request result.
---@param request_id any Request handle.
---@return table|nil info Server info table.
function net.serverinfo_get(request_id) end

--- Starts server info request.
---@param address string Server address.
---@return any request_id Request handle.
function net.serverinfo_request(address) end

--- Returns server list update and search handle.
---@param search_id any Search handle.
---@return table|nil server_list Server list delta.
---@return any search_id Search handle.
function net.serverlist_get(search_id) end

--- Resets server list search state.
function net.serverlist_reset() end

--- Starts server list search.
---@return any search_id Search handle.
function net.serverlist_search() end

--- Sets local player name.
---@param name string Player name.
---@param playerID number|nil Local player ID.
function net.set_name(name, playerID) end

--- Requests a local coalition change in the GUI state.
---@param sideID number Coalition side: 0 spectator, 1 red, 2 blue.
---@param coalition_password string|nil Coalition password.
function net.set_coalition(sideID, coalition_password) end

--- Requests local player slot change.
---@param sideID number Coalition side: 0 spectator, 1 red, 2 blue.
---@param slotID string Slot ID.
---@param coalition_password string|nil Coalition password.
---@param slot_password string|nil Slot password.
function net.set_slot(sideID, slotID, coalition_password, slot_password) end

--- Spawns local player from role or briefing UI.
---@param playerID number|nil Player ID.
function net.spawn_player(playerID) end

--- Starts client connection.
---@param address string Server address.
---@param password string|nil Server password.
---@return number|nil result 0 means success.
function net.start_client(address, password) end

--- Starts server with settings table.
---@param settings table Server settings.
---@return number|nil result 0 means success.
function net.start_server(settings) end

--- Stops active game session.
---@return any result Runtime-specific result.
function net.stop_game() end

--- Stops network subsystem.
---@return any result Runtime-specific result.
function net.stop_network() end

--- Writes trace message into LuaNET logger.
---@param message string Log message.
function net.trace(message) end

---@class net.playerinfo
---@field id number
---@field ipaddr string|nil ip:port. Server-side only.
---@field lang string|nil language code. Server-side only.
---@field name string playername, "Server" for dedicated server player id 1
---@field ping number
---@field side number coalition.side
---@field slot string slot id. Commander seat uses unitID ("1"). Additional multicrew seats use unitID_seatID ("1_2", "1_3"). Empty for dedicated server self entry.
---@field started boolean
---@field ucid string|nil unique client id. Server-side only.
