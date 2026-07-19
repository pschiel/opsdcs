------------------------------------------------------------------------------
--- dxgui
------------------------------------------------------------------------------

--- @class dxgui
--- @type dxgui
dxgui = {}

--- Adds font search directories used by the GUI system.
--- @param paths string[] Search path list.
function dxgui.AddFontSearchPathes(paths) end

--- Registers an application-level update callback.
--- @param callback fun() Update callback.
function dxgui.AddUpdateCallback(callback) end

--- Removes an application-level update callback.
--- @param callback fun() Update callback.
function dxgui.RemoveUpdateCallback(callback) end

--- Initializes the application update callback dispatcher.
function dxgui.SetupApplicationUpdateCallback() end

--- Enables or disables high-speed GUI updates.
--- @param enabled boolean Enabled state.
function dxgui.EnableHighSpeedUpdate(enabled) end

--- Returns whether high-speed GUI updates are enabled.
--- @return boolean|nil enabled Enabled state.
function dxgui.IsHighSpeedUpdateEnabled() end

--- Registers a global mouse callback.
--- @param callbackType string Callback type such as `"down"`.
--- @param callback fun(x:number, y:number, button:number) Mouse callback.
function dxgui.AddMouseCallback(callbackType, callback) end

--- Removes a global mouse callback.
--- @param callbackType string Callback type such as `"down"`.
--- @param callback fun(x:number, y:number, button:number) Mouse callback.
function dxgui.RemoveMouseCallback(callbackType, callback) end

--- Copies text to the system clipboard.
--- @param text string Clipboard text.
function dxgui.CopyTextToClipboard(text) end

--- Returns text from the system clipboard.
--- @return string|nil text Clipboard text.
function dxgui.GetTextFromClipboard() end

--- Returns the application window size.
--- @return number width Window width in pixels.
--- @return number height Window height in pixels.
function dxgui.GetWindowSize() end

--- Returns the application window size.
--- @return number width Window width in pixels.
--- @return number height Window height in pixels.
function dxgui.GetAppWindowSize() end

--- Returns the screen size.
--- @return number width Screen width in pixels.
--- @return number height Screen height in pixels.
function dxgui.GetScreenSize() end

--- Returns the virtual desktop size.
--- @return number width Virtual screen width in pixels.
--- @return number height Virtual screen height in pixels.
function dxgui.GetVirtualScreenSize() end

--- Returns the primary monitor size.
--- @return number width Monitor width in pixels.
--- @return number height Monitor height in pixels.
function dxgui.GetPrimaryMonitorSize() end

--- Returns the virtual monitor list.
--- @return table|nil monitors Monitor records.
function dxgui.GetVirtualMonitors() end

--- Returns available video modes.
--- @return table|nil videoModes Video mode records.
function dxgui.GetVideoModes() end

--- Returns whether a texture exists.
--- @param filename string Texture path.
--- @return boolean exists True when the texture exists.
function dxgui.GetTextureExists(filename) end

--- Returns texture dimensions.
--- @param filename string Texture path.
--- @return number width Texture width in pixels.
--- @return number height Texture height in pixels.
function dxgui.GetTextureSize(filename) end

--- Forces a GUI redraw.
function dxgui.Redraw() end

--- Sets the wait cursor state.
--- @param enabled boolean Enabled state.
function dxgui.SetWaitCursor(enabled) end

--- Sets the taskbar progress state.
--- @param state number Taskbar state code.
--- @param value number Progress value.
function dxgui.SetTaskbarProgressState(state, value) end

--- Sets the taskbar overlay icon.
--- @param iconPath string|nil Icon path. Nil clears the icon.
function dxgui.SetTaskbarOverlayIcon(iconPath) end

--- Shows a native message box.
--- @param text string Message text.
--- @param caption string Window title.
--- @param ... string Button captions.
--- @return any result Dialog result.
function dxgui.MessageBox(text, caption, ...) end

--- Returns whether MT is available.
--- @return boolean|nil available Availability flag.
function dxgui.InMTAvailable() end

--- Returns whether DLSS is available.
--- @return boolean|nil available Availability flag.
function dxgui.IsDLSSAvailable() end
