"""All argument numbers that the Flying Carpet cockpit scripts use; write_lua() writes Cockpit/Scripts/argument_defs.lua.
The models carry the same numbers in their action names and EDM properties (flying_carpet_parts.json, built by
build_flying_carpet.py): change a number in both, then run
    python Mods/aircraft/flying-carpet/Shapes/Sources/build_flying_carpet_args.py

Cockpit arguments are in Cockpit_FlyingCarpet.edm, exterior arguments in flying-carpet.edm.
"""

from pathlib import Path

LUA = Path(__file__).resolve().parents[2] / "Cockpit/Scripts/argument_defs.lua"

# Cockpit: old TV set
TV = {
    "POWER_KNOB": 300,  # FULL-ON VOL knob, pushed in while clicked (PNT_TV_Power)
    "LED": 301,         # red power LED, 0/1
    "CONTRAST": 302,    # CONTRAST knob 0..1 (PNT_TV_Contrast)
    "FINE_TUNE": 303,   # lower dial 0..1 (PNT_TV_FineTune)
    "CHANNEL": 304,     # upper dial, 0.1 per channel (PNT_TV_Channel)
}

# Cockpit: Atari 800 XL keys in model order, clickable points PNT_Atari_Key_<name>, from ATARI_FIRST_KEY on.
ATARI_FIRST_KEY = 310
ATARI_KEYS = [
    "ESC", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "LESS", "GREATER", "BACKSPACE", "BREAK",
    "TAB", "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "MINUS", "EQUALS", "RETURN",
    "CONTROL", "A", "S", "D", "F", "G", "H", "J", "K", "L", "SEMICOLON", "PLUS", "ASTERISK", "CAPS",
    "SHIFT_L", "Z", "X", "C", "V", "B", "N", "M", "COMMA", "PERIOD", "SLASH", "SHIFT_R", "INVERSE",
    "SPACE",
    "HELP", "START", "SELECT", "OPTION", "RESET",
]

# Cockpit and exterior: carpet wave. The exterior carpet and the cockpit TV/Atari mounts share it; the EFM owns
# argument 0 (nose gear).
CARPET_WAVE = 500


def lua_key(key):
    """A table key in Lua: NAME, or ["1"] when it starts with a digit."""
    return key if key[0].isalpha() or key[0] == "_" else f'["{key}"]'


def tree():
    return {
        "TV": TV,
        "ATARI": {"KEYS": {name: ATARI_FIRST_KEY + index for index, name in enumerate(ATARI_KEYS)}},
        "CARPET": {"WAVE": CARPET_WAVE},
    }


def lua_table(node, indent):
    pad = "    " * indent
    lines = []
    for key, value in node.items():
        if isinstance(value, dict):
            lines += [f"{pad}{lua_key(key)} = {{", *lua_table(value, indent + 1), f"{pad}}},"]
        else:
            lines.append(f"{pad}{lua_key(key)} = {value},")
    return lines


def write_lua():
    lines = ["-- Written by Shapes/Sources/build_flying_carpet_args.py: the arguments of Cockpit_FlyingCarpet.edm and",
             "-- flying-carpet.edm, grouped by the part that has them. ATARI.KEYS: clickable points PNT_Atari_Key_<name>.",
             "arguments = {", *lua_table(tree(), 1), "}", ""]
    LUA.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"Arguments: {LUA}")


if __name__ == "__main__":
    write_lua()
