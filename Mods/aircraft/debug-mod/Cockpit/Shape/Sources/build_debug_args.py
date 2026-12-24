"""All argument numbers that the Debug Mod cockpit scripts use. build_debug_cockpit.py takes its cockpit numbers from
here and calls write_lua() after the export; write_lua() writes Cockpit/Scripts/argument_defs.lua.

Runs without Blender too, to rewrite argument_defs.lua only:
    python Mods/aircraft/debug-mod/Cockpit/Shape/Sources/build_debug_args.py

Cockpit arguments (cockpit_debug-mod.edm) and exterior arguments (debug-mod.edm, Shapes/Sources/build_debug_mod.py;
DCS and the EFM write most of them) are separate channels: the same number can mean different things in each.
"""

from pathlib import Path

LUA = Path(__file__).resolve().parents[2] / "Scripts/argument_defs.lua"

# Cockpit: front panel, one block of 15 controls below each MFD (L, C, R). Per block: base + 0..2 switches,
# + 3..11 buttons (row-major, 3 per row), + 12..14 rotaries. Clickable points PNT_<block>_<Kind>_<n>.
FRONT_PANEL_BLOCKS = {"L": 400, "C": 420, "R": 440}
FRONT_PANEL_KINDS = (("Switch", 0, 3), ("Button", 3, 9), ("Rotary", 12, 3))  # kind, offset, count

# Cockpit: wall gauge pointers, five per row (pointer: argument 0..1 = 0..360 deg). First argument of each row.
GAUGE_ROWS = {("Left", "Upper"): 310, ("Left", "Lower"): 320, ("Right", "Upper"): 315, ("Right", "Lower"): 325}
# Pointers that a device drives (its gauge table), by device; the other pointers are spare.
GAUGE_DEVICES = {
    "STANDBY_COMPASS": {"HEADING": 310, "PITCH": 311, "BANK": 312},  # Systems/Standby_Compass.lua
    "ADI": {"SLIPBALL": 320, "PITCH": 321, "BANK": 322},             # Systems/ADI.lua
}

# Cockpit: centre mirror tilt (also gates the centre mirror view), side mirror yaw, rudder bar.
MIRROR_TILT = 340
MIRROR_YAW = 341
RUDDER_PEDALS = 350

# Cockpit, no geometry: VHF frequency dial windows (frequency_dialer in Radio/VHF_Radio.lua), four each.
VHF_DIALS = {"AM": 470, "FM": 474}

# Exterior (debug-mod.edm). Gear: extension 0 folded, 1 down; strut: arg_amortizer; rotation: arg_wheel_rotation.
EXTERIOR = {
    "GEAR": {
        "NOSE": {"EXTENSION": 0, "STRUT": 1, "ROTATION": 101},
        "LEFT": {"EXTENSION": 5, "STRUT": 6, "ROTATION": 102},
        "RIGHT": {"EXTENSION": 3, "STRUT": 4, "ROTATION": 103},
    },
    "NOSE_STEERING": 2,   # -1..1; EFM: DCS writes it from the nose wheel yaw; player SFM: stays 0
    "REFUEL_PROBE": 22,   # iCommandPlaneAirRefuel toggles it (EFM and DebugMod-SFM)
    "HOOK": 25,           # written by the EFM
    "CANOPY": 38,         # stock canopy argument
    "LAUNCH_BAR": 85,     # written by the EFM
    "FAKE_LIGHTS": [190, 191, 192, 193, 200, 208, 209],  # held at 1 by Systems/Front_Panel.lua
    "CANOPY_2": 600,      # second test canopy, no geometry (canopy_args tests)
    # Piston exhaust test values that the EFM writes (DebugMod-Piston); -1 = from the throttle
    "PISTON": {"GAIN": 980, "RPM": 981, "MIXTURE": 982, "RELATED_RPM": 983},
}


def front_panel_controls():
    """Yield (label, kind, argument) for every front-panel control, label e.g. "L_Switch_1"."""
    for block, base in FRONT_PANEL_BLOCKS.items():
        for kind, offset, count in FRONT_PANEL_KINDS:
            for index in range(count):
                yield f"{block}_{kind}_{index + 1}", kind, base + offset + index


def gauge_pointers():
    """Yield (side, row, index 0..4, argument) for every wall gauge pointer."""
    for (side, row), first in GAUGE_ROWS.items():
        for index in range(5):
            yield side, row, index, first + index


def tree():
    """The table of argument_defs.lua."""
    used = {number for group in GAUGE_DEVICES.values() for number in group.values()}
    return {
        "FRONT_PANEL": {label.upper(): argument for label, _, argument in front_panel_controls()},
        **GAUGE_DEVICES,
        "SPARE_GAUGES": sorted(argument for *_, argument in gauge_pointers() if argument not in used),
        "MIRRORS": {"TILT": MIRROR_TILT, "YAW": MIRROR_YAW},
        "RUDDER_PEDALS": RUDDER_PEDALS,
        "VHF_DIALS": {band: list(range(first, first + 4)) for band, first in VHF_DIALS.items()},
        "EXTERIOR": EXTERIOR,
    }


def lua_table(node, indent):
    """Lines of a nested table; Python lists become Lua lists."""
    pad = "    " * indent
    lines = []
    for key, value in node.items():
        if isinstance(value, dict):
            lines += [f"{pad}{key} = {{", *lua_table(value, indent + 1), f"{pad}}},"]
        elif isinstance(value, list):
            lines.append(f"{pad}{key} = {{ {', '.join(str(number) for number in value)} }},")
        else:
            lines.append(f"{pad}{key} = {value},")
    return lines


def write_lua():
    lines = ["-- Written by Cockpit/Shape/Sources/build_debug_args.py: the arguments of cockpit_debug-mod.edm and, in EXTERIOR,",
             "-- of debug-mod.edm, grouped by the part that has them. FRONT_PANEL keys are the clickable points",
             "-- (PNT_L_Switch_1 = L_SWITCH_1). Lists start at the first cell.",
             "arguments = {", *lua_table(tree(), 1), "}", ""]
    LUA.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"Arguments: {LUA}")


if __name__ == "__main__":
    write_lua()
