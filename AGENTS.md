# DCS Skill Repo Guide

## Skill Content

**Before you change skills, stubs, references, examples or mod/script READMEs, load `dcs-learn` and follow it.** It defines what to write, where it belongs, and how edits are approved and reviewed. If you cannot load skills, read `skills/dcs-learn/SKILL.md`.

## Layout

```text
├── Missions/   # Test and example missions
├── Mods/       # First-party DCS mods, organized by install category
├── Scripts/    # First-party script projects
├── skills/     # One folder per skill
└── README.md   # Human-facing overview, install, and skill list
```

## Skills

Each skill lives under `skills/<skill-name>/` with a `SKILL.md`.

Subfolders: `examples/`, `references/`, `assets/` (installable payloads), `scripts/`.

Reference a skill's own resources relative to its folder (`references/...`) and another skill's as `../<skill-name>/references/...`. Use `$OPSDCS_ROOT/...` for repository content outside `skills/`, such as `Mods/` and `Missions/`, and for skill paths that DCS Lua loads, that build output depends on, or that a command uses from another working directory.

Installed skills under `~/.agents/skills` and `~/.claude/skills` are copies that the refresh replaces. Edit only `skills/` in this repository, even when a loaded skill reports the installed folder as its base directory.

Use these environment variables for local roots:

- `$OPSDCS_ROOT`: local path to this repository.
- `$DCS_GAME_ROOT`: local DCS install root.
- `$DCS_SERVER_ROOT`: local DCS dedicated server install root (optional, if installed).

Do not hard-code local absolute paths; use these variables.

## Install / Setup

When the user asks to install, set up, update or check these skills, follow
`skills/dcs/references/setup-dcs-skills.md` interactively:

- First run only read-only checks. Reply with the report and the questions for the first step; change nothing in that reply.
- Change something (install, upgrade, pull, copy, set a variable or file) only after the user answered the question for that step.
- An existing install does not skip the questions: ask about each update too.

## Mod Iteration

- The installed mods under `$USERPROFILE/Saved Games/DCS/Mods/` are 1:1 copies of `Mods/`, including `bin/` DLLs and `Data/`; only build output (`EFM/build/`, `__pycache__`) stays out. After changing a mod, sync the whole mod so the user can test immediately: copy new and changed files, delete installed files that the repo no longer has.
- Native DLL and plugin-registration changes require a DCS restart.

## Cockpit Scripts

- Layout like `Mods/aircraft/flying-carpet/Cockpit/Scripts/`: lists in root `devices.lua` and `<thing>_defs.lua` with explicit IDs (never renumber); a device with its own indicator in `<Category>/<Thing>/device/` + `indicator/`.
- Display with several pages like `Mods/aircraft/knight-rider/Cockpit/Scripts/Displays/TV/`.

## EFM Sources

- Layout like `Mods/aircraft/knight-rider/EFM/src/` (small FM: `Mods/aircraft/spacex/EFM/src/`); `exports.cpp` has no logic, `dcs/dcs.h` is byte-identical in every mod.

## After Editing Skills

After changing anything under `skills/dcs*`, refresh the installed copies for OpenCode (`~/.agents/skills`) and Claude Code (`~/.claude/skills`):

```text
python skills/dcs/scripts/setup_dcs.py skills all
```

Run from the repository root. The refresh updates installed files in place; deleting watched skill folders crashes the OpenCode server, which ends every process started from its shells.

## Lua Check

After changing Lua in this repository, run from the repository root:

    lua-language-server --check=. --configpath=.luarc.json --checklevel=Information --check_format=json --check_out_path=$env:TEMP/luals.json


Do not commit unless explicitly requested.
