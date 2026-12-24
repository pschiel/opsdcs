"""Send Lua to ../examples/gui-state-relay.lua running in a client's gui state; print the JSON result.
Works on a connected multiplayer client. Profile = Saved Games folder name (DCS, or the -w name).
usage: gui_relay_cmd.py <profile> <lua file or code>"""
import os, sys, time
profile, src = sys.argv[1], sys.argv[2]
code = open(src, encoding='utf-8').read() if os.path.isfile(src) else src
d = os.path.expandvars(rf'%USERPROFILE%/Saved Games/{profile}/Temp/')
res = d + 'opsdcs-gui-res.json'
if os.path.exists(res): os.remove(res)
tmp = d + 'opsdcs-gui-cmd.tmp'
open(tmp, 'w', encoding='utf-8').write(code)
os.replace(tmp, d + 'opsdcs-gui-cmd.lua')
for _ in range(100):
    time.sleep(0.1)
    if os.path.exists(res):
        time.sleep(0.05)
        print(open(res, encoding='utf-8').read())
        sys.exit(0)
print('no result within 10 s (relay not installed, or gui state not updating)')
sys.exit(1)
