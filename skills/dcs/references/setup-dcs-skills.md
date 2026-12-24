# Setup DCS Skills

**Interactive: your first reply is the inspection report plus questions. Change nothing until the user answers.**

Setup commands use Python through `skills/dcs/scripts/setup_dcs.py`, which behaves the same in PowerShell 7, CMD, Git Bash, and Linux shells. `$OPSDCS_ROOT` and `$USERPROFILE` in this guide stand for those paths; write them in the active shell's syntax, such as `$env:OPSDCS_ROOT` in PowerShell. Until step 3 sets `OPSDCS_ROOT`, use the repository path directly.

Before each major step, ask the user for a short confirmation. Explain what will change and why.

Suggested confirmation gates:

- Check/install missing tools: "OK to install missing setup tools with winget if needed?"
- Copy/update skills: "OK to replace repo-owned DCS skills in the selected agent skill folder? Independently managed skills will be preserved."
- Set user environment variables: "OK to write DCS skill path variables to Windows user environment?"
- Enable plugin debug logging: "OK to add DEBUG/FULL DCS log output to Saved Games `Config/autoexec.cfg`? Reason: plugin `entry.lua` `print(...)` output is DEBUG-level and otherwise hidden."
- Download community mods/reference repos: offer each resource separately with its source, destination, and examples it provides; ask which the user wants before downloading.
- Install `opsdcs-api` hook: "OK to install the opsdcs-api hook? It runs a local service on 127.0.0.1 while DCS runs that executes Lua sent from this PC; agents need it to control and inspect DCS."
- Build or overlay F-22 EFM binaries: "OK to build or download the F-22 EFM binary reference?"
- Update existing items: list each available update with its current and new version, then ask which to run.

Before step 1, run `python skills/dcs/scripts/setup_dcs.py status --fetch` (read-only; `--fetch` checks the git checkouts for updates) and report its output: commands, Python packages, installed skills, environment variables, hook, `autoexec.cfg` logging, manual index, and each resource in step 6. Treat this as an update when items exist:

- Skip items that are current. Do not reinstall them.
- Tools: on Windows, list updates with `winget upgrade`, and run `winget upgrade --id <id> -e` for approved packages. Afterward, check that PATH did not change unexpectedly and verify the installed version, because winget can report a failure or a stale version after replacing the program.
- Git checkouts: run `git -C <folder> fetch`, then report commits behind (`git -C <folder> rev-list --count "HEAD..@{u}"`) and local changes (`git -C <folder> status --short`). Update approved checkouts with `git -C <folder> pull --ff-only`. Stop and report if the pull fails; do not stash, reset, or overwrite local changes.
- Installed skills: compare with the repository, and refresh only with approval.
- opsdcs-api hook: run `setup_dcs.py hook`; if it reports `outdated`, ask, then run it again with `--update`. Restart DCS afterward.
- A-4E-C has no `.git` folder after normalization. Lancaster, Currenthill, and VWV are manual downloads. Update these only when the user supplies or approves a new release, and warn that replacing a folder discards local edits.

1. Check required commands.

Explain what each tool is for when asking to install it:

| Command | Required | Purpose |
| --- | --- | --- |
| `pwsh` | Yes (Windows) | PowerShell 7, the agent and terminal shell. Windows PowerShell 5.1 strips inner double quotes from native-program arguments, writes `>` redirects as UTF-16, and lacks `&&`; set the agent's shell to `pwsh` (OpenCode: `"shell": "pwsh"` in `opencode.json`). |
| `python` | Yes | Runs the repository's scripts. |
| `rg` | Yes | Searches DCS files, skill references, and mod sources quickly. |
| `git` | For checkouts | Downloads and updates community mods and framework sources. |
| `7z` | Optional | Extracts manually downloaded packs that are not `.zip` files. `setup_dcs.py` extracts `.zip` files itself. |
| `jq` | Yes | Filters JSON output from `opsdcs-api`, internal DB dumps, and other tools. |
| `lua-language-server` | Optional | Checks Lua against the stubs and the repo `.luarc.json`: `lua-language-server --check=<path> --configpath=$OPSDCS_ROOT/.luarc.json --checklevel=Information --check_format=json --check_out_path=<file>.json`. |

If any are missing, ask the user before installing them. On Windows, prefer `winget` after approval.

Known Windows package IDs:

```powershell
winget install --id Microsoft.PowerShell -e
winget install --id Python.Python.3.12 -e
winget install --id BurntSushi.ripgrep.MSVC -e
winget install --id Git.Git -e
winget install --id 7zip.7zip -e
winget install --id jqlang.jq -e
winget install --id LuaLS.lua-language-server -e
```

Python packages, installed with `python -m pip install <package>`:

- `psutil`: required by `dcs_control.py`, which controls the DCS process and mission loading (cross-platform process and listening-port checks).
- `pypdfium2`: required to build the manual search index with `pdf_index.py`. After installing it and setting the environment variables in step 3, offer to run `python "$OPSDCS_ROOT/skills/dcs/scripts/pdf_index.py" index` (under a minute); it lets agents search installed manuals by page.

Optional for texture and EDM damage work (`dcs-edm` mask scripts, Debug Mod texture fixtures):

- `texconv`: download `texconv.exe` from the DirectXTex releases (`https://github.com/microsoft/DirectXTex/releases`) into a directory on `PATH`. On Linux use `nvcompress` (NVIDIA Texture Tools) or AMD `compressonatorcli` for manual encoding; the repo scripts call `texconv`.
- Pillow: `python -m pip install Pillow`.

2. Copy skills for the target agent.

OpenCode, Grok, Codex, and most agents:

```text
python "$OPSDCS_ROOT/skills/dcs/scripts/setup_dcs.py" skills agents
```

Claude:

```text
python "$OPSDCS_ROOT/skills/dcs/scripts/setup_dcs.py" skills claude
```

Use `skills all` for both folders. These commands replace only skills present in this repo and preserve other installed skills. Pass `--dest <folder>` for a different skill folder.

3. Set environment variables.

Ask the user for these local paths before setting them:

- opsdcs repository root, for `OPSDCS_ROOT`.
- DCS install root, for `DCS_GAME_ROOT`.
- DCS dedicated server install root, for `DCS_SERVER_ROOT`, only if the dedicated server is installed.

Set required user environment variables:

```powershell
[Environment]::SetEnvironmentVariable("OPSDCS_ROOT", "<repo-path>", "User")
[Environment]::SetEnvironmentVariable("DCS_GAME_ROOT", "<dcs-install-path>", "User")
[Environment]::SetEnvironmentVariable("PYTHONUTF8", "1", "User")
```

`PYTHONUTF8=1` makes Python read and write UTF-8 on pipes and files in every shell; without it, captured non-ASCII output is garbled.

Set optional user environment variable only if the dedicated server is installed:

```powershell
[Environment]::SetEnvironmentVariable("DCS_SERVER_ROOT", "<dcs-server-install-path>", "User")
```

These commands write Windows user environment variables. On Linux, add the same names with `export NAME="<path>"` to the shell profile. Restart the agent/session after changing them so new processes inherit the values.

4. Install the opsdcs-api hook.

Core: `dcs_control.py` (`lua`, `api`, `mission`) and the `dcs-opsdcs-api` skill need it. The hook is a service: while DCS runs, it listens on `127.0.0.1:31491` and executes Lua it receives, without authentication, from any program on this PC; it is not reachable from the network. Tell the user this when asking. To remove it, delete `Saved Games/DCS/Scripts/Hooks/opsdcs-api.lua`.

```text
python "$OPSDCS_ROOT/skills/dcs/scripts/setup_dcs.py" hook
```

If `Scripts/Hooks/opsdcs-api.lua` exists, the command reports `up to date` or `outdated`; `--update` replaces an outdated copy. A different hook that loads `opsdcs-api` itself is reported and left alone.

Restart DCS after copying hook scripts. No mission desanitization is required for the hook itself.

5. Optional: enable DEBUG/FULL DCS logging for plugin debugging.

Plugin `entry.lua` can use `print(...)`, but that output is DEBUG-level and is hidden by the normal `dcs.log` configuration. For plugin debugging and plugin `_G` enumeration, check `$USERPROFILE/Saved Games/DCS/Config/autoexec.cfg` and ask before adding this line if it is absent:

```lua
log.set_output("dcs", "", log.ALL, log.FULL)
```

Use this for trusted local debugging only. It can make `dcs.log` much larger. Restart DCS after changing `autoexec.cfg`.

6. Install active DCS reference resources into Saved Games.

These are working copies under `Saved Games/DCS`, so DCS can load them directly.

Offer these resources individually. Before downloading or installing each one, explain what it provides and ask for confirmation; skip resources the user declines:

| Resource | What it provides |
| --- | --- |
| [A-4E-C](https://github.com/Community-A-4E/community-a4e-c) | Complete, older-style flyable aircraft mod with an analog cockpit, conventional weapons, devices, and EFM source. |
| [F-22A](https://github.com/grinnellidesigns/f-22a) | Flyable aircraft mod with working indicator/MFD scripts and EFM source; its native binaries require a build or release overlay. |
| [AI Lancaster](https://www.tallboy-sims.com/latest/AI_Lancaster_RC16.zip) | Non-flyable aircraft with detailed damage-cell and aircraft-descriptor examples. |
| [DCS OpenSource Modding Guide](https://github.com/DCS-OpenSource/dcs-opensource-modding-guide) | Local searchable modding documentation and EDM examples. |
| [MIST](https://github.com/mrSkortch/MissionScriptingTools), [MOOSE](https://github.com/FlightControl-Master/MOOSE), [MOOSE_INCLUDE](https://github.com/FlightControl-Master/MOOSE_INCLUDE) | Mission-scripting framework sources and included/runtime variants; offer each separately. |
| [Currenthill Military Asset Packs](https://www.currenthill.com/currenthill-milsim) | Surface-unit descriptors, ground weapons, sensors, and multi-unit SAM radar/launcher examples; ask which country packs to install. |
| [Vietnam War Vessels (VWV)](https://github.com/tspindler-cms/tetet-vwv/releases) | Small boats and river craft, naval weapons/sensors, ship damage/decks, static buildings and armed fortifications; ask whether to install the complete release or only selected standalone folders. |

If a target folder already exists, skip that clone/download step unless the user asks to refresh it.
Run only the commands for resources the user approved. Each command skips a resource whose folder already exists. The F-22 build step 7 applies only if F-22 was selected.

```text
python "$OPSDCS_ROOT/skills/dcs/scripts/setup_dcs.py" resource <name> [<name> ...]
```

| Resource | Name |
| --- | --- |
| A-4E-C | `a4e` |
| F-22A | `f22` |
| AI Lancaster (about 1.6 GB) | `lancaster` |
| Modding guide | `modding-guide` |
| MIST | `mist` |
| MOOSE | `moose` |
| MOOSE_INCLUDE | `moose-include` |

Pass `--saved-games <folder>` if Saved Games is not at `$USERPROFILE/Saved Games/DCS`, including on Linux/Wine.

### Currenthill military asset packs (primary surface-unit/SAM references)

- After the user selects country packs, ask for their downloaded archives or permission to fetch them from [Currenthill MilSim](https://www.currenthill.com/currenthill-milsim); consult the [asset list](https://www.currenthill.com/assetlist). Use the author's current links, not an unverified third-party mirror; these packs are downloads, not Git checkouts.
- Extract each pack under `$USERPROFILE/Saved Games/DCS/Mods/tech/CH Military Asset Pack <Country> <Version>/`. Ensure `entry.lua` is directly inside that folder; an extra same-named folder layer prevents DCS from loading the pack. Do not overwrite an existing pack during setup without approval. Changes to `entry.lua` or unit descriptors require a DCS restart.
- For source-only use, place the country folders under `Mods/tech_disabled/` instead of active `Mods/tech/`.
- For the affected locally tested releases, installation order, archive nesting, and the reproducible Lua-only patch are documented in `$OPSDCS_ROOT/skills/dcs/assets/patches/CH-Military-Asset-Packs-README.md`.

### Vietnam War Vessels (boat and fortification references)

- Request approval before downloading from the [VWV releases](https://github.com/tspindler-cms/tetet-vwv/releases). Offer either the complete pack or selected standalone modules.
- The archive places installable `[VWV] ...` folders under `TeTeT VWV/mods/tech/` and `TeTeT VWV/mods/aircraft/`. Place selected folders directly under the matching `$USERPROFILE/Saved Games/DCS/Mods/{tech,aircraft}/`, with `entry.lua` immediately inside each module folder; do not put the outer `TeTeT VWV/` folder under `Mods/`. Skip existing folders unless the user approves replacement. Restart DCS after adding modules or changing their registration.
- Check `dcs.log` after installing active modules.

7. If the user selected F-22, ask before building or overlaying its EFM binary. Build with Visual Studio CMake if available (general build setup: `dcs-cpp`):

```text
python "$OPSDCS_ROOT/skills/dcs/scripts/setup_dcs.py" f22-build
```

The command uses the `VS_CMAKE` environment variable if set, then Visual Studio 2022 Community's CMake, then `cmake` on `PATH`. It builds `Saved Games/DCS/Mods/aircraft/f-22a/bin/f22.dll`. The same by hand, from a normal shell:

```text
cmake -S "$USERPROFILE/Saved Games/DCS/Mods/aircraft/f-22a" -B "$USERPROFILE/Saved Games/DCS/Mods/aircraft/f-22a/out/build/vs2022-x64-release" -G "Visual Studio 17 2022" -A x64
cmake --build "$USERPROFILE/Saved Games/DCS/Mods/aircraft/f-22a/out/build/vs2022-x64-release" --config Release
```

If CMake is not found or the build cannot run because MSVC is missing, use the F-22 release zip fallback and report this in the final summary:

```text
python "$OPSDCS_ROOT/skills/dcs/scripts/setup_dcs.py" f22-zip
```

Notes:

- The A-4E GitHub repo has the DCS mod nested under `A-4E-C/A-4E-C`. The `a4e` resource requires the `requests` and `setuptools` packages (`python -m pip install requests setuptools`), runs the repo's `get_binaries.py`, moves that nested mod folder so `entry.lua` is directly under `Saved Games/DCS/Mods/aircraft/A-4E-C/`, and removes the checkout.
- The Lancaster zip contains `AI_Lancaster/` directly. The `lancaster` resource extracts it into `Saved Games/DCS/Mods/aircraft/` and removes the zip.
- The F-22 GitHub checkout includes source/assets, but does not include built `bin/f22.dll` / `bin/f22.pdb`; build the EFM when Visual Studio/MSVC C++ tooling is available, otherwise overlay the release zip.

8. Final report.

At the end, report:

- Commands found before setup.
- Commands installed during setup.
- Skills copy destination used.
- Environment variables set, including whether `DCS_SERVER_ROOT` was skipped.
- Mods/docs installed under `Saved Games/DCS`.
- Whether `opsdcs-api` hook was copied or skipped.
- Whether F-22 used source build or release zip fallback.
- Reminder to restart the shell/agent so environment variables and installed skills are refreshed.
