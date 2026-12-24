---@meta
---@diagnostic disable: missing-fields
---------------------------------------------------------------------------
--- Environment: internal mission state
--- Used by: internal mission engine and `net.dostring_in("mission", ...)`
---
--- Globals/modules: mission, warehouses, options, db, math, table, string
--- Missing globals: net
---------------------------------------------------------------------------

---@type env.mission
mission = {}

---@type env.warehouses
warehouses = {}

--- Mission options loaded from the `.miz` options chunk in the internal
--- mission state. SSE does not expose this global. Unlike the GUI result from
--- `DCS.getMissionOptions()`, the live internal table omits `playerName`.
---@class missionStateOptions
---@field difficulty table
---@field miscellaneous table
---@field graphics table
---@field sound table
---@field VR table
---@field views table
---@field plugins table
---@field format number
options = {}

---@type db
db = {}

---------------------------------------------------------------------------
--- Actions
---------------------------------------------------------------------------

--- Activates a mission group.
---@param group number Mission group ID.
function a_activate_group(group) end

--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_add_match_zone() end

--- Adds a mission radio menu item that sets a flag value when selected.
---@param name string Menu item text resolved through the mission dictionary.
---@param flag string Flag name or number represented as text.
---@param value number Value assigned to the flag.
function a_add_radio_item(name, flag, value) end

--- Adds a coalition radio menu item that sets a flag value when selected.
---@param coalition string Coalition name.
---@param name string Menu item text resolved through the mission dictionary.
---@param flag string Flag name or number represented as text.
---@param value number Value assigned to the flag.
function a_add_radio_item_for_coalition(coalition, name, flag, value) end

--- Adds a group radio menu item that sets a flag value when selected.
---@param group number Mission group ID.
---@param name string Menu item text resolved through the mission dictionary.
---@param flag string Flag name or number represented as text.
---@param value number Value assigned to the flag.
function a_add_radio_item_for_group(group, name, flag, value) end
--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_add_safety_zone() end

--- Pushes a Mission Editor triggered action onto an AI group's task stack.
---@param group number Mission group ID.
---@param task number Triggered-action task index in that group.
function a_ai_task(group, task) end

--- Sets or removes an aircraft's capture-the-flag color tag.
---@param unit number Mission unit ID.
---@param color string Color selector ID.
function a_aircraft_ctf_color_tag(unit, color) end

--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_circle_to_all() end

--- Clears a mission flag.
---@param flag string Flag name or number represented as text.
function a_clear_flag(flag) end

--- Highlights a named cockpit element.
---@param id number Highlight ID.
---@param element string Cockpit element name.
---@param size number Highlight box size.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
function a_cockpit_highlight(id, element, size, plugin) end

--- Highlights a named element on a cockpit indicator.
---@param id number Highlight ID.
---@param indicator number Indicator ID.
---@param element string Indicator element name.
---@param size number Highlight box size.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
function a_cockpit_highlight_indication(id, indicator, element, size, plugin) end

--- Highlights a box at a cockpit-relative position.
---@param id number Highlight ID.
---@param x number Forward/aft position.
---@param y number Up/down position.
---@param z number Right/left position.
---@param sizeX number Box size on the X axis.
---@param sizeY number Box size on the Y axis.
---@param sizeZ number Box size on the Z axis.
function a_cockpit_highlight_position(id, x, y, z, sizeX, sizeY, sizeZ) end

--- Locks the player into a multicrew seat.
---@param number number Seat number.
function a_cockpit_lock_player_seat(number) end

--- Saves one cockpit parameter under another name.
---@param source string Source cockpit parameter name.
---@param destination string Destination parameter name.
function a_cockpit_param_save_as(source, destination) end

--- Performs a clickable cockpit action.
---@param device number Cockpit device ID.
---@param command number Clickable command ID.
---@param value number Command value.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
function a_cockpit_perform_clickable_action(device, command, value, plugin) end

--- Stops playing the current cockpit actor.
function a_cockpit_pop_actor() end

--- Begins playing a cockpit actor.
---@param number number Actor number.
function a_cockpit_push_actor(number) end

--- Removes a cockpit highlight.
---@param id number Highlight ID.
function a_cockpit_remove_highlight(id) end

--- Unlocks the player's multicrew seat.
function a_cockpit_unlock_player_seat() end

--- Deactivates a mission group.
---@param group number Mission group ID.
function a_deactivate_group(group) end

--- Decreases a mission flag by a numeric value.
---@param flag string Flag name or number represented as text.
---@param value number Amount to subtract.
function a_dec_flag(flag, value) end

--- Executes user mission scripting code from the internal mission state.
--- Returned values shift right by one and the final value is dropped. Append a trailing
--- `nil` in the executed chunk and ignore the leading placeholder when preserving returns.
--- Example: `local _, a, b, c = a_do_script([[return a, b, c, nil]])`
--- An uncaught error in the executed chunk is not returned through this function. DCS logs
--- a `Mission script error` and displays a blocking in-game error dialog. Wrap remotely
--- injected code in `pcall` inside the SSE chunk when the caller must receive the error.
---@param text string Lua code to execute in user mission scripting/SSE context.
---@return any ... Shifted return values from the executed chunk; see bug note above.
function a_do_script(text) end

--- Executes a mission script file from the internal mission state.
---@param file string path relative to the .miz root, e.g. "aircraft/F-5E-3.lua" for a file copied into the .miz at that path; DO SCRIPT FILE resources are stored as "l10n/DEFAULT/<name>"
function a_do_script_file(file) end

--- Starts a named smoke effect in a trigger zone.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param preset number Smoke preset ID.
---@param density number Smoke density.
---@param name string Effect name.
function a_effect_smoke(zone, preset, density, name) end

--- Stops the named Mission Editor smoke effect.
---@param name string Effect name.
function a_effect_smoke_stop(name) end

--- Ends the mission for a winning coalition after an optional delay.
---@param winner string Winning coalition name.
---@param text string End-mission text resolved through the mission dictionary.
---@param start_delay number Delay before ending the mission.
function a_end_mission(winner, text, start_delay) end

--- Creates an explosion at a trigger zone and altitude.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param altitude number Explosion altitude.
---@param volume number Explosion power.
function a_explosion(zone, altitude, volume) end

--- Explodes a named waypoint marker at a trigger zone.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param altitude number Explosion altitude.
---@param color string Smoke color ID.
---@param name string Waypoint marker name.
function a_explosion_marker(zone, altitude, color, name) end

--- Explodes a named waypoint marker on a unit.
---@param unit number Mission unit ID.
---@param color string Smoke color ID.
---@param name string Waypoint marker name.
function a_explosion_marker_unit(unit, color, name) end

--- Explodes a mission unit.
---@param unit number Mission unit ID.
---@param volume number Explosion power.
function a_explosion_unit(unit, volume) end

--- Orders a vehicle group to assume a named formation template.
---@param group number Mission group ID.
---@param template string Formation template name.
function a_fall_in_template(group, template) end

--- Restricts a vehicle or ship group to game-master control.
---@param group number Mission group ID.
function a_group_controllable_off(group) end

--- Restores default control of a vehicle or ship group.
---@param group number Mission group ID.
function a_group_controllable_on(group) end

--- Turns a vehicle or ship group's AI off.
---@param group number Mission group ID.
function a_group_off(group) end

--- Turns a vehicle or ship group's AI on.
---@param group number Mission group ID.
function a_group_on(group) end

--- Resumes a stopped vehicle group.
---@param group number Mission group ID.
function a_group_resume(group) end

--- Stops a vehicle group.
---@param group number Mission group ID.
function a_group_stop(group) end

--- Creates an illumination bomb over a trigger zone.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param altitude number Burst altitude.
function a_illumination_bomb(zone, altitude) end

--- Increases a mission flag by a numeric value.
---@param flag string Flag name or number represented as text.
---@param value number Amount to add.
function a_inc_flag(flag, value) end
--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_line_to_all() end
--- Loads a mission file.
---@param file string Mission file path selected by the Mission Editor.
function a_load_mission(file) end

--- Adds a map mark visible to all players.
---@param value number Mark ID.
---@param text string Mark text resolved through the mission dictionary.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param readonly boolean Whether players may edit the mark.
---@param comment string Mark name resolved through the mission dictionary.
function a_mark_to_all(value, text, zone, readonly, comment) end

--- Adds a map mark visible to a coalition.
---@param value number Mark ID.
---@param text string Mark text resolved through the mission dictionary.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param coalition string Coalition name.
---@param readonly boolean Whether players may edit the mark.
---@param comment string Mark name resolved through the mission dictionary.
function a_mark_to_coalition(value, text, zone, coalition, readonly, comment) end

--- Adds a map mark visible to an aircraft or helicopter group.
---@param value number Mark ID.
---@param text string Mark text resolved through the mission dictionary.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param group number Mission group ID.
---@param readonly boolean Whether players may edit the mark.
---@param comment string Mark name resolved through the mission dictionary.
function a_mark_to_group(value, text, zone, group, readonly, comment) end

--- Pauses the mission.
function a_mission_pause() end

--- Restarts the mission.
function a_mission_restart() end

--- Resumes the mission.
function a_mission_resume() end

--- Displays a picture to all players using the Mission Editor layout and effect settings.
---@param file string Mission resource path.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
---@param horzAlignment string Horizontal alignment ID.
---@param vertAlignment string Vertical alignment ID.
---@param size number Picture size.
---@param size_units string Size-unit ID.
---@param picture_effect number Picture-effect ID.
function a_out_picture(file, seconds, clearview, start_delay, horzAlignment, vertAlignment, size, size_units, picture_effect) end

--- Displays a picture to a country using the Mission Editor layout and effect settings.
---@param country number Country ID.
---@param file string Mission resource path.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
---@param horzAlignment string Horizontal alignment ID.
---@param vertAlignment string Vertical alignment ID.
---@param size number Picture size.
---@param size_units string Size-unit ID.
---@param picture_effect number Picture-effect ID.
function a_out_picture_c(country, file, seconds, clearview, start_delay, horzAlignment, vertAlignment, size, size_units, picture_effect) end

--- Displays a picture to a group using the Mission Editor layout and effect settings.
---@param group number Mission group ID.
---@param file string Mission resource path.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
---@param horzAlignment string Horizontal alignment ID.
---@param vertAlignment string Vertical alignment ID.
---@param size number Picture size.
---@param size_units string Size-unit ID.
---@param picture_effect number Picture-effect ID.
function a_out_picture_g(group, file, seconds, clearview, start_delay, horzAlignment, vertAlignment, size, size_units, picture_effect) end

--- Displays a picture to a coalition using the Mission Editor layout and effect settings.
---@param coalition string Coalition name.
---@param file string Mission resource path.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
---@param horzAlignment string Horizontal alignment ID.
---@param vertAlignment string Vertical alignment ID.
---@param size number Picture size.
---@param size_units string Size-unit ID.
---@param picture_effect number Picture-effect ID.
function a_out_picture_s(coalition, file, seconds, clearview, start_delay, horzAlignment, vertAlignment, size, size_units, picture_effect) end

--- Clears pictures currently displayed by Mission Editor actions.
function a_out_picture_stop() end

--- Displays a picture to a unit using the Mission Editor layout and effect settings.
---@param unit number Mission unit ID.
---@param file string Mission resource path.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
---@param horzAlignment string Horizontal alignment ID.
---@param vertAlignment string Vertical alignment ID.
---@param size number Picture size.
---@param size_units string Size-unit ID.
---@param picture_effect number Picture-effect ID.
function a_out_picture_u(unit, file, seconds, clearview, start_delay, horzAlignment, vertAlignment, size, size_units, picture_effect) end

--- Plays a sound to all players after an optional delay.
---@param file string Mission sound resource path.
---@param start_delay number Delay before playback.
function a_out_sound(file, start_delay) end

--- Plays a sound to a country after an optional delay.
---@param country number Country ID.
---@param file string Mission sound resource path.
---@param start_delay number Delay before playback.
function a_out_sound_c(country, file, start_delay) end

--- Plays a sound to an aircraft or helicopter group after an optional delay.
---@param group number Mission group ID.
---@param file string Mission sound resource path.
---@param start_delay number Delay before playback.
function a_out_sound_g(group, file, start_delay) end

--- Plays a sound to a coalition after an optional delay.
---@param coalition string Coalition name.
---@param file string Mission sound resource path.
---@param start_delay number Delay before playback.
function a_out_sound_s(coalition, file, start_delay) end

--- Stops sounds started by Mission Editor sound actions.
function a_out_sound_stop() end

--- Plays a sound to a unit after an optional delay.
---@param unit number Mission unit ID.
---@param file string Mission sound resource path.
---@param start_delay number Delay before playback.
function a_out_sound_u(unit, file, start_delay) end

--- Outputs mission text.
---@param text string Message text.
function a_out_text(text) end

--- Displays timed text to all players.
---@param text string Message text resolved through the mission dictionary.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
function a_out_text_delay(text, seconds, clearview, start_delay) end

--- Displays timed text to a country.
---@param country number Country ID.
---@param text string Message text resolved through the mission dictionary.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
function a_out_text_delay_c(country, text, seconds, clearview, start_delay) end

--- Displays timed text to an aircraft or helicopter group.
---@param group number Mission group ID.
---@param text string Message text resolved through the mission dictionary.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
function a_out_text_delay_g(group, text, seconds, clearview, start_delay) end

--- Displays timed text to a coalition.
---@param coalition string Coalition name.
---@param text string Message text resolved through the mission dictionary.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
function a_out_text_delay_s(coalition, text, seconds, clearview, start_delay) end

--- Displays timed text to a unit.
---@param unit number Mission unit ID.
---@param text string Message text resolved through the mission dictionary.
---@param seconds number Display duration.
---@param clearview boolean Whether to clear the existing view.
---@param start_delay number Delay before display.
function a_out_text_delay_u(unit, text, seconds, clearview, start_delay) end

--- Animates an argument on a static-object group.
---@param group string Mission static group name; this selector serializes its display value.
---@param argument number Animation argument number.
---@param start number Starting argument value.
---@param stop number Ending argument value.
---@param speed number Animation speed.
function a_play_argument(group, argument, start, stop, speed) end

--- Enables or disables prevention of cockpit-control synchronization.
---@param value boolean Prevention state.
function a_prevent_controls_synchronization(value) end

--- Ends a quick mission generator mission.
---@param winner string Winning coalition name, for example `"blue"`.
---@param start_delay number Delay before ending the mission.
function a_qmg_end_mission(winner, start_delay) end

--- Starts a named radio transmission with the current Mission Editor audio and subtitle settings.
---@param file string Mission resource path.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param modulation boolean `false` for AM or `true` for FM.
---@param loop boolean Whether to loop the transmission.
---@param frequency number Frequency serialized in Hz.
---@param power number Transmitter power.
---@param name string Transmission name.
---@param start_delay number Delay before transmission.
---@param mic_effects boolean Whether to apply microphone effects.
---@param squelch_effects boolean Whether to apply squelch effects.
---@param text string Subtitle text resolved through the mission dictionary.
---@param subtitles_duration number Subtitle duration in seconds.
function a_radio_transmission(file, zone, modulation, loop, frequency, power, name, start_delay, mic_effects, squelch_effects, text, subtitles_duration) end

--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_rect_to_all() end

--- Removes a map mark by ID.
---@param value number Mark ID.
function a_remove_mark(value) end
--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_remove_match_zone() end

--- Removes a mission radio menu item.
---@param name string Menu item text resolved through the mission dictionary.
function a_remove_radio_item(name) end

--- Removes a coalition radio menu item.
---@param coalition string Coalition name.
---@param name string Menu item text resolved through the mission dictionary.
function a_remove_radio_item_for_coalition(coalition, name) end

--- Removes a group radio menu item.
---@param group number Mission group ID.
---@param name string Menu item text resolved through the mission dictionary.
function a_remove_radio_item_for_group(group, name) end
--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_remove_safety_zone() end

--- Removes scenery objects selected by a mask within a trigger zone.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param mask number Object-mask ID.
function a_remove_scene_objects(zone, mask) end

--- Sets the active helper gate to a route point for a unit.
---@param unit number Mission unit ID.
---@param number number Route-point number.
function a_route_gates_set_current_point(unit, number) end

--- Sets the scenery destruction percentage within a trigger zone.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param level number Destruction percentage.
function a_scenery_destruction_zone(zone, level) end

--- Sets ATC silent mode for an airdrome or helipad selector.
---@param object table Selector serialized as `{airdromeId=id}` or `{helipadId=id}`.
---@param silent boolean Silent-mode state.
function a_set_ATC_silent_mode(object, silent) end

--- Replaces an AI group's current task with a Mission Editor triggered action.
---@param group number Mission group ID.
---@param task number Triggered-action task index in that group.
function a_set_ai_task(group, task) end

--- Sets a static object's altitude; this action is disabled in the Mission Editor.
---@param object string Mission static group name; this disabled selector serializes its display value.
---@param altitude number Target altitude.
function a_set_altitude(object, altitude) end

--- Replaces briefing text and image for a coalition.
---@param coalition string Coalition name.
---@param file string Mission image resource path.
---@param text string Briefing text resolved through the mission dictionary.
function a_set_briefing(coalition, file, text) end

--- Sets an aircraft carrier's lighting mode.
---@param unit number Mission unit ID.
---@param mode number Lighting mode ID.
function a_set_carrier_illumination_mode(unit, mode) end

--- Issues a cockpit command.
---@param command number Command ID.
function a_set_command(command) end

--- Issues a cockpit command with a value.
---@param command number Command ID.
---@param value number Command value.
function a_set_command_with_value(command, value) end

--- Schedules a cockpit failure with probability and timing controls.
---@param failure any Failure selector ID; the descriptor does not establish its scalar type.
---@param probability number Failure probability percentage.
---@param within number Random delay window in minutes.
function a_set_failure(failure, probability, within) end

--- Sets a mission flag.
---@param flag string Flag name or number represented as text.
function a_set_flag(flag) end

--- Sets a mission flag to a random value between the configured bounds.
---@param flag string Flag name or number represented as text.
---@param min number Minimum configured value.
---@param max number Maximum configured value.
function a_set_flag_random(flag, min, max) end

--- Sets a mission flag to a numeric value.
---@param flag string Flag name or number represented as text.
---@param value number New flag value.
function a_set_flag_value(flag, value) end

--- Sets internal cargo mass for the player aircraft.
---@param mass number Cargo mass in kilograms.
function a_set_internal_cargo(mass) end

--- Sets internal cargo mass for a mission unit.
---@param unit number Mission unit ID.
---@param mass number Cargo mass in kilograms.
function a_set_internal_cargo_unit(unit, mass) end

--- Sets the mission result score.
---@param score number Mission result score.
function a_set_mission_result(score) end

--- Sets whether a draw object is visible.
---@param drawObject string Mission drawing object name.
---@param value boolean Visibility value.
function a_set_visible_draw(drawObject, value) end

--- Shells a trigger zone with configured explosive yield and shell count.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param tnt number TNT equivalent per shell.
---@param count number Number of shells.
function a_shelling_zone(zone, tnt, count) end

--- Shows a helper gate at mission coordinates.
---@param x any Mission X coordinate; the descriptor's edit field does not establish a scalar type.
---@param z any Mission Z coordinate; the descriptor's edit field does not establish a scalar type.
---@param y any Mission Y coordinate; the descriptor's edit field does not establish a scalar type.
---@param course any Gate course; the descriptor's edit field does not establish a scalar type.
function a_show_helper_gate(x, z, y, course) end

--- Shows route helper gates for a unit while a flag controls visibility.
---@param unit number Mission unit ID.
---@param flag string Flag name or number represented as text.
function a_show_route_gates_for_unit(unit, flag) end

--- Fires a signal flare over a trigger zone.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param altitude number Flare altitude.
---@param color string Flare color ID.
---@param bearing number Flare bearing.
function a_signal_flare(zone, altitude, color, bearing) end

--- Fires a signal flare from a mission unit.
---@param unit number Mission unit ID.
---@param color string Flare color ID.
---@param bearing number Flare bearing.
function a_signal_flare_unit(unit, color, bearing) end

--- Starts listening for a cockpit command and records matching input in a flag.
---@param command number Command ID.
---@param flag string Flag name or number represented as text.
---@param count number Required hit count.
---@param min number Minimum command value.
---@param max number Maximum command value.
---@param device number Cockpit device ID.
function a_start_listen_command(command, flag, count, min, max, device) end

--- Starts listening for a cockpit device event and sets a flag when it occurs.
---@param event string Device event name.
---@param flag string Flag name or number represented as text.
function a_start_listen_event(event, flag) end

--- Undocumented native mission action. Present at runtime, but no plaintext call site or active Mission Editor descriptor was found.
function a_start_world_game_pattern() end

--- Stops a named radio transmission.
---@param name string Transmission name.
function a_stop_radio_transmission(name) end

--- Disables emissions for a vehicle or ship unit.
---@param unit number Mission unit ID.
function a_unit_emission_off(unit) end

--- Enables emissions for a vehicle or ship unit.
---@param unit number Mission unit ID.
function a_unit_emission_on(unit) end

--- Sets a unit's highlight state.
---@param unit number Mission unit ID to highlight.
---@param value boolean Highlight value.
function a_unit_highlight(unit, value) end

--- Turns AI off for a vehicle or ship unit.
---@param unit number Mission unit ID.
function a_unit_off(unit) end

--- Turns AI on for a vehicle or ship unit.
---@param unit number Mission unit ID.
function a_unit_on(unit) end

--- Sets a unit's life percentage.
---@param unit number Mission unit ID.
---@param percent number Life percentage.
function a_unit_set_life_percentage(unit, percent) end

--- Hides user drawings from a coalition role.
---@param coalition string Coalition name.
---@param role string Mission Editor role ID.
function a_user_draw_hide(coalition, role) end

--- Shows user drawings to a coalition role.
---@param coalition string Coalition name.
---@param role string Mission Editor role ID.
function a_user_draw_show(coalition, role) end

--- Raises a user event.
function a_user_event() end

--- Changes a trigger zone's radius by a signed number of meters.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param meters number Signed radius change in meters.
function a_zone_increment_resize(zone, meters) end
--- Undocumented internal mission-state registration helper. Mission scripts should spawn groups with SSE `coalition.addGroup(...)` instead.
function add_dynamic_group() end

--- Undocumented internal mission-state registration helper. Mission scripts should spawn groups with SSE `coalition.addGroup(...)` instead.
function add_group() end

--- Undocumented internal player registration helper; not the public mission-script spawning path.
function add_player() end

---------------------------------------------------------------------------
--- Conditions
---------------------------------------------------------------------------

--- Tests an absolute mission time condition.
function c_absolute_time() end

--- Tests whether absolute mission time is after a threshold.
---@param seconds number Absolute mission time threshold.
---@return boolean
function c_absolute_time_after(seconds) end

--- Tests whether absolute mission time is before a threshold.
---@param seconds number Absolute mission time threshold.
---@return boolean
function c_absolute_time_before(seconds) end

--- Tests whether all matching coalition units are inside a trigger zone.
---@param coalition string Coalition name.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param unitType string Unit-category ID.
---@return boolean
function c_all_of_coalition_in_zone(coalition, zone, unitType) end

--- Tests whether all matching coalition units are outside a trigger zone.
---@param coalition string Coalition name.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param unitType string Unit-category ID.
---@return boolean
function c_all_of_coalition_out_zone(coalition, zone, unitType) end

--- Tests whether every unit in a group is inside a trigger zone.
---@param group number Mission group ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_all_of_group_in_zone(group, zone) end

--- Tests whether every unit in a group is outside a trigger zone.
---@param group number Mission group ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_all_of_group_out_zone(group, zone) end

--- Tests whether a player cockpit argument is within an inclusive range.
---@param argument number Cockpit argument number.
---@param min number Minimum argument value.
---@param max number Maximum argument value.
---@param plugin string Overlay name (add_plugin_systems); "" = host cockpit.
---@return boolean
function c_argument_in_range(argument, min, max, plugin) end

--- Tests whether the configured quantity of a bomb type is inside a trigger zone.
---@param type table Weapon type tuple serialized by `wsTypeToString`.
---@param quantity number Required bomb quantity.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_bomb_in_zone(type, quantity, zone) end

--- Tests whether selected cargo is inside a trigger zone in an unhooked state; shown as CARGO IN ZONE in Mission Editor.
---@param cargo number|string Mission cargo unit ID or an `ANY_*` coalition selector.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_cargo_unhooked_in_zone(cargo, zone) end

--- Tests whether a coalition owns an airdrome.
---@param coalition number Coalition ID.
---@param airdrome number Airdrome ID.
---@return boolean
function c_coalition_has_airdrome(coalition, airdrome) end

--- Tests whether a coalition owns a helipad or FARP.
---@param coalition number Coalition ID.
---@param helipad number Helipad unit ID.
---@return boolean
function c_coalition_has_helipad(coalition, helipad) end

--- Tests whether a cockpit highlight is visible.
---@param id number Highlight ID.
---@return boolean
function c_cockpit_highlight_visible(id) end

--- Tests whether a cockpit parameter equals text.
---@param param string Cockpit parameter name.
---@param value string Expected text value.
---@return boolean
function c_cockpit_param_equal_to(param, value) end

--- Tests whether a cockpit parameter is within a numeric range.
---@param param string Cockpit parameter name.
---@param min number Minimum value.
---@param max number Maximum value.
---@return boolean
function c_cockpit_param_in_range(param, min, max) end

--- Tests whether two cockpit parameters are equal.
---@param param1 string First cockpit parameter name.
---@param param2 string Second cockpit parameter name.
---@return boolean
function c_cockpit_param_is_equal_to_another(param1, param2) end

--- Tests whether the map object associated with a trigger zone is dead.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_dead_zone(zone) end

--- Compatibility-only expression condition; it has no active plaintext Mission Editor descriptor.
function c_expression() end

--- Tests whether a mission flag equals a numeric value.
---@param flag string Flag name or number represented as text.
---@param value number Value to compare.
---@return boolean
function c_flag_equals(flag, value) end

--- Tests whether two mission flags have equal values.
---@param flag1 string First flag name or number represented as text.
---@param flag2 string Second flag name or number represented as text.
---@return boolean
function c_flag_equals_flag(flag1, flag2) end

--- Tests whether a mission flag is false.
---@param flag string Flag name or number represented as text.
---@return boolean
function c_flag_is_false(flag) end

--- Tests whether a mission flag is true.
---@param flag string Flag name or number represented as text.
---@return boolean
function c_flag_is_true(flag) end

--- Tests whether a mission flag is less than a numeric value.
---@param flag string Flag name or number represented as text.
---@param value number Value to compare.
---@return boolean
function c_flag_less(flag, value) end

--- Tests whether one mission flag is less than another.
---@param flag1 string First flag name or number represented as text.
---@param flag2 string Second flag name or number represented as text.
---@return boolean
function c_flag_less_flag(flag1, flag2) end

--- Tests whether a mission flag is greater than a numeric value.
---@param flag string Flag name or number represented as text.
---@param value number Value to compare.
---@return boolean
function c_flag_more(flag, value) end

--- Tests whether a mission group is alive.
---@param group number Mission group ID.
---@return boolean
function c_group_alive(group) end

--- Tests whether a mission group is dead.
---@param group number Mission group ID.
---@return boolean
function c_group_dead(group) end

--- Tests whether a group's remaining life is below a percentage.
---@param group number Mission group ID.
---@param percent number Life percentage threshold.
---@return boolean
function c_group_life_less(group, percent) end

--- Tests whether the configured number of group members have fuel above a percentage.
---@param group number Mission group ID.
---@param percent number Fuel percentage threshold.
---@param members number Required member count.
---@return boolean
function c_group_member_fuel_higher(group, percent, members) end

--- Tests whether the configured number of group members have fuel below a percentage.
---@param group number Mission group ID.
---@param percent number Fuel percentage threshold.
---@param members number Required member count.
---@return boolean
function c_group_member_fuel_less(group, percent, members) end

--- Tests whether a cockpit indication element contains the expected text.
---@param id number Indicator ID.
---@param name string Indicator element name.
---@param value string Expected element text.
---@return boolean
function c_indication_txt_equal_to(id, name, value) end

--- Tests whether the configured quantity of a missile type is inside a trigger zone.
---@param type table Weapon type tuple serialized by `wsTypeToString`.
---@param quantity number Required missile quantity.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_missile_in_zone(type, quantity, zone) end

--- Tests whether a coalition's mission score is above a threshold.
---@param coalition string Coalition name, including the offline selector where available.
---@param score number Score threshold.
---@return boolean
function c_mission_score_higher(coalition, score) end

--- Tests whether a coalition's mission score is below a threshold.
---@param coalition string Coalition name, including the offline selector where available.
---@param score number Score threshold.
---@return boolean
function c_mission_score_lower(coalition, score) end

--- Tests whether the configured quantity of an MLRS rocket type is inside a trigger zone.
---@param type table Weapon type tuple serialized by `wsTypeToString`.
---@param quantity number Required rocket quantity.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_mlrs_in_zone(type, quantity, zone) end

--- Tests whether any matching coalition unit is inside a trigger zone.
---@param coalition string Coalition name.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param unitType string Unit-category ID.
---@return boolean
function c_part_of_coalition_in_zone(coalition, zone, unitType) end

--- Tests whether any matching coalition unit is outside a trigger zone.
---@param coalition string Coalition name.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param unitType string Unit-category ID.
---@return boolean
function c_part_of_coalition_out_zone(coalition, zone, unitType) end

--- Tests whether any unit in a group is inside a trigger zone.
---@param group number Mission group ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_part_of_group_in_zone(group, zone) end

--- Tests whether any unit in a group is outside a trigger zone.
---@param group number Mission group ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_part_of_group_out_zone(group, zone) end

--- Tests the player's coalition.
function c_player_coalition() end

--- Tests whether the player's score is below a threshold.
---@param scores number Score threshold.
---@return boolean
function c_player_score_less(scores) end

--- Tests whether the player's score is above a threshold.
---@param scores number Score threshold.
---@return boolean
function c_player_score_more(scores) end

--- Tests whether an argument on the player's unit is within an inclusive range.
---@param argument number Animation argument number.
---@param min number Minimum argument value.
---@param max number Maximum argument value.
---@return boolean
function c_player_unit_argument_in_range(argument, min, max) end

--- Evaluates Lua predicate text as a trigger condition.
---@param text string Lua predicate code.
---@return boolean
function c_predicate(text) end

--- Evaluates a random percentage condition.
---@param percent number Configured probability percentage.
---@return boolean
function c_random_less(percent) end

--- Tests whether the configured number of signal flares is inside a trigger zone.
---@param color string Flare color ID.
---@param quantity number Required flare quantity.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_signal_flare_in_zone(color, quantity, zone) end

--- Starts a user-response wait controlled by continue and back flags.
---@param flag string Continue flag name or number represented as text.
---@param flagBack string Back flag name or number represented as text.
function c_start_wait_for_user(flag, flagBack) end

--- Stops the current user-response wait.
function c_stop_wait_for_user() end

--- Tests a mission time condition.
function c_time() end

--- Tests whether elapsed mission time is greater than a threshold.
---@param seconds number Seconds since mission start.
---@return boolean
function c_time_after(seconds) end

--- Tests whether elapsed mission time is less than a threshold.
---@param seconds number Seconds since mission start.
---@return boolean
function c_time_before(seconds) end

--- Tests whether the configured time has elapsed since a flag was set.
---@param flag string Flag name or number represented as text.
---@param seconds number Elapsed-time threshold in seconds.
---@return boolean
function c_time_since_flag(flag, seconds) end

--- Tests whether a mission unit is alive.
---@param unit number Mission unit ID.
---@return boolean
function c_unit_alive(unit) end

--- Tests whether a unit's altitude is above a threshold.
---@param unit number Mission unit ID.
---@param altitude number Altitude threshold.
---@return boolean
function c_unit_altitude_higher(unit, altitude) end

--- Tests whether a unit's altitude above ground level is above a threshold.
---@param unit number Mission unit ID.
---@param altitude number AGL altitude threshold.
---@return boolean
function c_unit_altitude_higher_AGL(unit, altitude) end

--- Tests whether a unit's altitude is below a threshold.
---@param unit number Mission unit ID.
---@param altitude number Altitude threshold.
---@return boolean
function c_unit_altitude_lower(unit, altitude) end

--- Tests whether a unit's altitude above ground level is below a threshold.
---@param unit number Mission unit ID.
---@param altitude number AGL altitude threshold.
---@return boolean
function c_unit_altitude_lower_AGL(unit, altitude) end

--- Tests whether a unit's animation argument is within an inclusive range.
---@param unit number Mission unit ID.
---@param argument number Animation argument number.
---@param min number Minimum argument value.
---@param max number Maximum argument value.
---@return boolean
function c_unit_argument_in_range(unit, argument, min, max) end

--- Tests whether a unit's bank angle is within a range.
---@param unit number Mission unit ID.
---@param min number Minimum bank angle.
---@param max number Maximum bank angle.
---@return boolean
function c_unit_bank(unit, min, max) end

--- Tests whether a unit is broken.
function c_unit_broken() end

--- Tests whether a mission unit is damaged.
---@param unit number Mission unit ID.
---@return boolean
function c_unit_damaged(unit) end

--- Tests whether a mission unit is dead.
---@param unit number Mission unit ID.
---@return boolean
function c_unit_dead(unit) end

--- Tests whether a unit's fuel is above a percentage.
---@param unit number Mission unit ID.
---@param percent number Fuel percentage threshold.
---@return boolean
function c_unit_fuel_higher(unit, percent) end

--- Tests whether a unit's fuel is below a percentage.
---@param unit number Mission unit ID.
---@param percent number Fuel percentage threshold.
---@return boolean
function c_unit_fuel_less(unit, percent) end

--- Tests whether a unit's heading is within a range.
---@param unit number Mission unit ID.
---@param min number Minimum heading.
---@param max number Maximum heading.
---@return boolean
function c_unit_heading(unit, min, max) end

--- Tests whether a unit has received the configured number of hits.
---@param unit number Mission unit ID.
---@param hits number Required hit count.
---@return boolean
function c_unit_hit(unit, hits) end

--- Tests whether a unit is inside a trigger zone.
---@param unit number Mission unit ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_unit_in_zone(unit, zone) end

--- Tests whether a unit is inside a trigger zone moving with another unit.
---@param unit number Mission unit ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param zoneUnit number Mission unit ID carrying the moving zone.
---@return boolean
function c_unit_in_zone_unit(unit, zone, zoneUnit) end

--- Tests whether a unit's remaining life is below a percentage.
---@param unit number Mission unit ID.
---@param percent number Life percentage threshold.
---@return boolean
function c_unit_life_less(unit, percent) end

--- Tests whether a unit is outside a trigger zone.
---@param unit number Mission unit ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@return boolean
function c_unit_out_zone(unit, zone) end

--- Tests whether a unit is outside a trigger zone moving with another unit.
---@param unit number Mission unit ID.
---@param zone any Trigger-zone selector value; the Mission Editor serializes it unchanged.
---@param zoneUnit number Mission unit ID carrying the moving zone.
---@return boolean
function c_unit_out_zone_unit(unit, zone, zoneUnit) end

--- Tests whether a unit's pitch angle is within a range.
---@param unit number Mission unit ID.
---@param min number Minimum pitch angle.
---@param max number Maximum pitch angle.
---@return boolean
function c_unit_pitch(unit, min, max) end

--- Tests whether a unit's speed is above a threshold.
---@param unit number Mission unit ID.
---@param speed number Speed threshold in the Mission Editor's serialized units.
---@return boolean
function c_unit_speed_higher(unit, speed) end

--- Tests whether a unit's speed is below a threshold.
---@param unit number Mission unit ID.
---@param speed number Speed threshold in the Mission Editor's serialized units.
---@return boolean
function c_unit_speed_lower(unit, speed) end

--- Tests whether a unit's vertical speed is within a range.
---@param unit number Mission unit ID.
---@param min number Minimum vertical speed.
---@param max number Maximum vertical speed.
---@return boolean
function c_unit_vertical_speed(unit, min, max) end

---------------------------------------------------------------------------
--- Stuff
---------------------------------------------------------------------------

--- Undocumented internal player-registration mutator; do not call from normal mission scripting.
function del_player() end

--- Undocumented internal mission archive helper; no plaintext contract or call site is available.
function doZipFile() end
--- Internal helper whose required backing state and contract remain unknown; calls in the current SP mission fail while iterating unavailable data.
function getAlliesString() end

--- Returns threat and ally type-count maps for an aircraft/unit type name.
---@param typeName string Unit type name.
---@return table<string, number> threats
---@return table<string, number> allies
function getThreatsAllies(typeName) end
--- Resolves a mission localization dictionary key. Returns the input unchanged when the key is absent.
---@param key string Dictionary key, usually prefixed with `DictKey_`.
---@return string
function getValueDictByKey(key) end

--- Resolves a mission map-resource key to its packaged resource value. Returns the input unchanged when the key is absent.
---@param key string Resource key, usually prefixed with `ResKey_`.
---@return string
function getValueResourceByKey(key) end

--- Gets or creates a shared cockpit parameter handle.
---@param param string Parameter name.
---@return ParamHandle
function get_param_handle(param) end
--- Internal server-information helper. It errors in a current SP mission because no server data table is available; its successful return contract remains unverified.
function get_server_info() end

--- Returns possible player role names for a mission unit ID, unit name, or unit type name.
---@param unit number|string Mission unit identifier or type name.
---@return string[]|nil
function get_unit_possible_player_roles(unit) end

--- Returns the current welcome/slot-selection payload, including coalition description keys, available slots, and server options.
---@return table
function get_welcome_info() end
--- Returns local cockpit parameters, including `BASE_SENSOR_*` base-sensor values, as newline-delimited `name:value` text.
---@return string
function list_cockpit_params() end

--- Returns the parsed text for a cockpit indicator, or an empty string when unavailable.
---@param indicator_id number Indicator ID.
---@return string
function list_indication(indicator_id) end
--- Builds the current player's briefing data from mission state, including Situation text, weather, mission time, images, and start-group data.
--- `make_briefing().descText` reads the generated Situation text. To change it at runtime, set `mission.descriptionText = "New situation"` and call `update_briefing()`.
---@return table
function make_briefing() end
--- Undocumented internal mission-state registration helper; not the public SSE spawning path.
function register_unit() end
--- Undocumented internal player-slot mutator; do not call from normal mission scripting.
function release_player_slot() end
--- Undocumented internal mission-state removal helper. Mission scripts should use SSE object/group APIs instead.
function remove_dynamic_group() end
--- Undocumented internal player-state mutator; do not call from normal mission scripting.
function reset_players() end

--- Undocumented internal slot-state mutator; do not call from normal mission scripting.
function reset_slots() end

--- Undocumented internal player/unit-state mutator; do not call from normal mission scripting.
function set_human() end

--- Undocumented internal player-state mutator; do not call from normal mission scripting.
function set_player_name() end
--- Replaces the current welcome/slot-selection payload.
---@param info table Payload in the shape returned by `get_welcome_info()`.
function set_welcome_info(info) end
--- Undocumented internal player/unit-state mutator; do not call from normal mission scripting.
function unset_human() end
--- Republishes briefing data after changing mission briefing fields. An already-open briefing dialog must be closed and reopened to display changes.
function update_briefing() end
