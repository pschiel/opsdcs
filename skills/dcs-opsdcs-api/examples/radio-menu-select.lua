-- Read and drive the player's radio menu (F-key comm menu) by item name from the `server` Lua state.
-- The state is named `server`/`scripting` and exists in single player; `RadioCommandDialogsPanel` lives there.
-- Stub: ../dcs-flyable/references/stubs/comm.lua.
--
-- Use: dcs_control.py lua --env server --code "RM = dofile('<path>/radio-menu-select.lua')", then
-- --env server calls such as "return RM.page()" or "return RM.go({'Ground Crew', 'Request Repair'})".
-- Open the menu first (mission env: a_set_command(179), iCommandToggleCommandMenu); RM.go asserts it is open.
-- After an ATC request the ATC dialog page stays current and 179 reopens it; RM.go starts from the main page.
-- Each transmitted request and reply arrives as one GUI `onRadioMessage` callback.

local P = RadioCommandDialogsPanel
local RM = {}

-- Current page: caption and item names by F-key number.
function RM.page()
  local e = P.curDialogIt.element_
  local items = {}
  for n, item in pairs(e.menu.items) do
    if type(item) == "table" then items[n] = item.name end
  end
  return { visible = P.isVisible() and true or false, caption = e.menuCaption:getText(), items = items }
end

-- Main page, then select each named item (substring match) in turn. Returns the last page.
function RM.go(path)
  assert(P.isVisible(), "radio menu not open")
  P.switchToMainMenu()
  for _, name in ipairs(path) do
    local hit
    for n, item in pairs(RM.page().items) do
      if string.find(string.lower(item), string.lower(name), 1, true) then hit = n end
    end
    assert(hit, "menu item '" .. name .. "' not on page '" .. RM.page().caption .. "'")
    P.selectMenuItem(hit)
  end
  return RM.page()
end

return RM
