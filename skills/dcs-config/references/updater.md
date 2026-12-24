# DCS updater, versions and module IDs

## Commands

`$DCS_GAME_ROOT/bin/DCS_updater.exe` (dedicated server: `$DCS_SERVER_ROOT/bin/DCS_updater.exe`, run while the server is stopped):

```text
DCS_updater.exe                       # launcher/updater UI
DCS_updater.exe update                # install the latest version
DCS_updater.exe repair                # restore missing or changed files of installed modules
DCS_updater.exe cleanup               # delete obsolete files
DCS_updater.exe install <MODULE_ID>   # add a module; terrains: <TERRAIN_NAME>_terrain
```

- Install root files: `autoupdate.cfg` (installed version and module IDs), `autoupdate_log.txt` (updater actions and status).
- Updater arguments in detail: `https://forum.dcs.world/topic/94816-guide-info-dcs-updater-usage-version-numbers-module-ids/`.

## Restoring deleted files

| Situation | Command |
| --- | --- |
| Module removed from the install set (missing from `autoupdate.cfg` `modules`) | `install <MODULE_ID>` (terrain: `<MAP>_terrain`) |
| Files deleted by hand, module still listed in `autoupdate.cfg` | `repair` |
| Leftover files to remove as well | `cleanup`, then `repair` |

`update` is for version updates; a removed module comes back through `install`.

## Version check

Local installed version (`autoupdate.cfg` `version`):

```text
python -c "import json; print(json.load(open('autoupdate.cfg', encoding='utf-8'))['version'])"
```

Latest stable version, from `https://updates.digitalcombatsimulator.com/`:

```text
python -c "import re, urllib.request as u; html = u.urlopen('https://updates.digitalcombatsimulator.com/', timeout=20).read().decode('utf-8', 'replace'); m = re.search(r'Latest stable version is .*?>([0-9.]+)<', html, re.I | re.S); print(m.group(1) if m else 'not found')"
```

These two are the sources for a local-vs-online comparison.

## Module and terrain IDs

- Installed updater module IDs:

```text
python -c "import json; print(*json.load(open('autoupdate.cfg', encoding='utf-8')).get('modules', []), sep='\n')"
```

- Other live sources: folder names under install `Mods/` and `CoreMods/`, and with DCS running opsdcs-api `GET /db-plugins`, `/db-units`, `/db-terrains`.
