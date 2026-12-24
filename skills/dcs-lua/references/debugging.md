# EmmyLua debugger (secondary; logging to `dcs.log` is the default workflow)

Works only in environments that have `package` and `require`, e.g. GUI hooks, cockpit device scripts, and SSE when `package`/`require` are desanitized; the environment's stub states whether it has them.

```lua
package.cpath = package.cpath .. ';$USERPROFILE/.vscode/extensions/tangzx.emmylua-<version>-win32-x64/debugger/emmy/windows/x64/?.dll'
local dbg = require('emmy_core')
dbg.tcpConnect('localhost', 9966)
```

- `emmy_core.dll` ships with the EmmyLua VS Code extension (`tangzx.emmylua`); `<version>` is the installed extension folder version. Port `9966`.
- Start the VS Code EmmyLua debugger configuration, then run the DCS script path that executes the snippet. Hook scripts load at startup, so a hook snippet needs a DCS restart.
- The EmmyLua extension starts its own language server; keep one Lua language server active (LuaLS `sumneko.lua` reads the stubs; the repo `.luarc.json` sets Lua 5.1 and disables `lowercase-global`, because device, indicator and hook scripts define lowercase globals by design).
