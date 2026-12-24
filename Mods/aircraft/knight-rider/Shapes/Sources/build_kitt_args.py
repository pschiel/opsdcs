"""All argument numbers of kitt.edm and Cockpit_KITT.edm. The builders take their numbers from here, and build_kitt.py
calls check() first, and write_lua() at the end: it writes all arguments to Cockpit/Scripts/argument_defs.lua, also the
ones that build_kitt_dash_lights.py and build_kitt_controls.py hand out.

Both EDMs use the same numbers: kitt.edm also has the cockpit, so the devices write each cockpit argument to the
exterior too (tools.set_argument in Common/tools.lua).

Exterior arguments: DCS has 1024 per aircraft (0-1023, the size that the EFM gets in ed_fm_set_draw_args_v2).
A write above 1023 damages memory: DCS crashes later, e.g. at the next mission restart. DCS itself writes many of
the numbers below 600 (dcs-edm, references/aircraft-exterior-arguments.md): gear, struts, steering and wheels (0-341),
piston engines (370 and up), bort number (442-445, 463-466), crew wounded (459, 460), the fixed 481 and 482, crew
animations and breathing (500-551). So all our own arguments are in OWN, 600-1023; only the ones that DCS writes for
us stay where DCS writes them (DCS below).
"""

from pathlib import Path

LIMIT = 1024  # exterior arguments: 0 to LIMIT - 1
OWN = range(600, LIMIT)
LUA = Path(__file__).resolve().parents[2] / "Cockpit/Scripts/argument_defs.lua"

# Written by DCS. Struts, steering and wheel rotation: FM/config.lua has the same numbers. 114: the cockpit view
# (build_kitt_split.py).
DCS = {
    # Suspension: 0 = fully extended, 1 = fully compressed. The source pose (car standing on its wheels) is REST in
    # SUSPENSION (build_kitt_animations.py). 1, 4 and 6 are the strut arguments that DCS uses for weight on wheels.
    "strut_FL": 1, "strut_FR": 351, "strut_RL": 6, "strut_RR": 4,
    # Steering: -1 = right, 1 = left, seen from the driver. 2 is the DCS default for the first post.
    "steer_FL": 2, "steer_FR": 350,
    # Rotation: 0..1 = one turn forward
    "spin_FL": 101, "spin_FR": 102, "spin_RL": 103, "spin_RR": 104,
    "cockpit_view": 114,
}


def block(first, names):
    return {name: first + index for index, name in enumerate(names)}


# Exterior: body, lights, scanner, wings (build_kitt_animations.py, build_kitt_wings.py)
EXTERIOR = block(600, [
    # Body: 0 = closed, down or parked, 1 = open, up or at the end of the wipe. Windows: 1 = lowered.
    "door_L", "door_R", "window_L", "window_R", "headlight_L", "headlight_R", "hood", "hatch", "wipers",
    # Wings: 0 = closed, 1 = open. Bending: -1 = down, 1 = up, only for the open wings.
    "wings", "wing_bend_L", "wing_bend_R",
    # Lights: 0 = off, 1 = on. headlamp: the lamps glow. headlight_beams: both Spot lights. They shine through the
    # body and light the grille and the bumper until the headlights are about 0.8 up: turn them on after that.
    # grille_lamps, grille_beams: fog lights, lamps and both Spot lights. marker_FL, marker_FR: orange side markers,
    # also the front turn signals. marker_rear: both red side markers. rear_L, rear_R: the two inner red lamps of
    # each side: parking (dim), brake and turn signals. rear_outer: the outer red lamp of each side, only dim with
    # the parking lights.
    "headlamp_L", "headlamp_R", "headlight_beams", "grille_lamps", "grille_beams",
    "marker_FL", "marker_FR", "marker_rear", "rear_L", "rear_R", "rear_outer", "reverse", "plate_lamps",
    # Scanner cells from the car's left (+Y) to its right
    *(f"scanner_{index}" for index in range(8)),
    # Lights: underglow, the red Spot lights at the wheels (SPM), 0 = off, 1 = on. nozzles: glow of the 16 nozzles in
    # the rear panel under the hatch (build_kitt_nozzles.py), 0 = off, 1 = full. nav_lights: glow of the red and green
    # lamps near the tips of the wings (build_kitt_wings.py), nav_beams: their Point lights, 0 = off, 1 = full.
    "underglow", "nozzles", "nav_lights", "nav_beams",
])
EXTERIOR_END = 640

# Cockpit details, also in kitt.edm
MIRRORS = block(640, ["mirror_left_up_down", "mirror_left_left_right",  # build_kitt_mirrors.py, Systems/Mirrors.lua
                      "mirror_right_up_down", "mirror_right_left_right"])
# pitch: the steering wheel slides out (flying mode), 0 = in, 1 = fully out; the EFM writes it
CONTROLS = block(644, ["steering", "gas", "brake", "gear", "window_left", "window_right",  # build_kitt_controls.py
                       "door_left", "door_right", "horn", "mirror_left", "mirror_right", "pitch"])
INTERIOR = block(660, ["keypad", "footwell", "label_guidance", "logo_backlight", "label_mph",
                       "dash_brightness", "label_krpm", "label_syst_rdy"])  # build_kitt_dash_lights.py
DASH = range(670, 870)     # gauges, lamps and the voice box, in the order of build_kitt_dash_lights.gauges()
BUTTONS = range(870, 960)  # buttons and keys (build_kitt_controls.py), with commands from 3100
# Flaps of the wings (build_kitt_wings.py): aileron = the outer flap, flap = the inner one; -1 = trailing edge up,
# 1 = down (FLAP_ANGLE). The exterior block above is full.
SURFACES = block(960, ["aileron_L", "aileron_R", "flap_L", "flap_R"])
# Not in the models: DCS writes the physical strut travel here (arg_amortizer in FM/config.lua), which is longer than
# the travel of the model; the EFM draws the strut arguments (strut_* above) from it, limited to the model's travel.
PHYSICS = block(964, ["physics_strut_FL", "physics_strut_FR", "physics_strut_RL", "physics_strut_RR"])

BLOCKS = {"exterior": range(600, EXTERIOR_END), "mirrors": range(640, 644), "controls": range(644, 660),
          "interior": range(660, 670), "dash": DASH, "buttons": BUTTONS, "surfaces": range(960, 964),
          "physics": range(964, 968)}


def check():
    """Raise if a block leaves OWN, blocks overlap, a named argument is outside its block, or a DCS number is in OWN."""
    used = {}
    for name, numbers in BLOCKS.items():
        if numbers.start < OWN.start or numbers.stop > OWN.stop:
            raise RuntimeError(f"Arguments: {name} {numbers} is outside {OWN}")
        for number in numbers:
            if number in used:
                raise RuntimeError(f"Arguments: {number} is in {used[number]} and {name}")
            used[number] = name
    for name, numbers in (("exterior", EXTERIOR), ("mirrors", MIRRORS), ("controls", CONTROLS),
                          ("interior", INTERIOR), ("surfaces", SURFACES), ("physics", PHYSICS)):
        outside = {key: value for key, value in numbers.items() if value not in BLOCKS[name]}
        if outside:
            raise RuntimeError(f"Arguments: {name} does not fit its block: {outside}")
    inside = {key: value for key, value in DCS.items() if value in OWN}
    if inside:
        raise RuntimeError(f"Arguments: DCS numbers in {OWN}: {inside}")


def take(numbers, count, name):
    """The first count numbers of a block; raise if it is too small."""
    if count > len(numbers):
        raise RuntimeError(f"Arguments: {name} needs {count}, {numbers} has {len(numbers)}")
    return list(numbers[:count])


# Where each argument goes in argument_defs.lua: grouped by the part of the car, mostly the device that writes it.
# Exact names first, then prefixes; the rest of the name after a prefix is the key. A number as key makes a list.
EXACT = {
    "COCKPIT_VIEW": ("DCS", "COCKPIT_VIEW"),
    "DOOR_L": ("DOORS", "DOOR_L"), "DOOR_R": ("DOORS", "DOOR_R"), "WINDOW_L": ("DOORS", "WINDOW_L"),
    "WINDOW_R": ("DOORS", "WINDOW_R"), "HOOD": ("DOORS", "HOOD"), "HATCH": ("DOORS", "HATCH"),
    "DOOR_LEFT": ("DOORS", "HANDLE_L"), "DOOR_RIGHT": ("DOORS", "HANDLE_R"),
    "WINDOW_LEFT": ("DOORS", "WINDOW_SWITCH_L"), "WINDOW_RIGHT": ("DOORS", "WINDOW_SWITCH_R"),
    "WIPERS": ("WIPERS",),
    "WINGS": ("WINGS", "OPEN"), "WING_BEND_L": ("WINGS", "BEND_L"), "WING_BEND_R": ("WINGS", "BEND_R"),
    **{name: ("WINGS", name) for name in ("AILERON_L", "AILERON_R", "FLAP_L", "FLAP_R")},
    "MIRROR_LEFT": ("MIRRORS", "SWITCH_LEFT"), "MIRROR_RIGHT": ("MIRRORS", "SWITCH_RIGHT"),
    "STEERING": ("WHEEL", "STEERING"), "PITCH": ("WHEEL", "PITCH"), "HORN": ("WHEEL", "HORN"), "LOGO_BACKLIGHT": ("WHEEL", "LOGO"),
    "GAS": ("PEDALS", "GAS"), "BRAKE": ("PEDALS", "BRAKE"), "GEAR": ("GEAR_SELECTOR", "LEVER"),
    "MODE_POWER": ("ELECTRICS", "POWER_BUTTON"), "LIGHT_MODE_POWER": ("ELECTRICS", "POWER_LIGHT"),
    "DASH_BRIGHTNESS": ("ELECTRICS", "DASH_BRIGHTNESS"),
    "LIGHT_CRUISE_NORMAL": ("DRIVE", "CRUISE_LIGHTS", "NORM"),
    "KEYPAD": ("CENTER_CONSOLE", "KEYPAD"),
    "ROW_MPH": ("SPEEDOMETER", "ROW"), "LAMPS_SPEED": ("SPEEDOMETER", "LAMPS"), "LABEL_MPH": ("SPEEDOMETER", "LABEL"),
    "ROW_RPM": ("TACHOMETER", "ROW"), "LABEL_KRPM": ("TACHOMETER", "LABEL"),
    "ROW_NUMBER": ("NAVIGATION", "ROW"), "LAMPS_NUMBER": ("NAVIGATION", "LAMPS_NUMBER"),
    "LAMPS_MESSAGE": ("NAVIGATION", "LAMPS_MESSAGE"), "LAMPS_GUIDANCE": ("NAVIGATION", "LAMPS_GUIDANCE"),
    "LABEL_GUIDANCE": ("NAVIGATION", "LABEL_GUIDANCE"), "LABEL_SYST_RDY": ("NAVIGATION", "LABEL_SYST_RDY"),
    **{name: ("LIGHTS", name) for name in ("HEADLIGHT_L", "HEADLIGHT_R", "HEADLAMP_L", "HEADLAMP_R", "HEADLIGHT_BEAMS",
                                           "GRILLE_LAMPS", "GRILLE_BEAMS", "MARKER_FL", "MARKER_FR", "MARKER_REAR",
                                           "REAR_L", "REAR_R", "REAR_OUTER", "REVERSE", "PLATE_LAMPS", "DOME",
                                           "FOOTWELL", "UNDERGLOW", "NOZZLES", "NAV_LIGHTS", "NAV_BEAMS")},
}
ROOF_BARS = ("STRUCTURAL_INTEGRITY", "CPU_TEMP", "LASER_CHARGE")
ROOF_BUTTONS = ("SCAN", "STOP", "REW", "COMM", "TEST", "SELECT", "RESET", "FWD", "DATA", "RUN", "WHITE", "RED")
PREFIXES = (
    ("STRUT_", ("DCS",), True), ("PHYSICS_", ("DCS",), True), ("STEER_", ("DCS",), True), ("SPIN_", ("DCS",), True),
    ("SCANNER_", ("SCANNER",), False),
    ("MIRROR_", ("MIRRORS",), False),
    ("WHEEL_", ("WHEEL", "BUTTONS"), False), ("LIGHT_WHEEL_", ("WHEEL", "BUTTON_LIGHTS"), False),
    ("BUTTON_", ("WHEEL", "LAMPS"), False),
    ("LIGHT_STARTUP_", ("STARTUP_LIGHTS",), False),
    ("MODE_", ("DRIVE", "BUTTONS"), False), ("LIGHT_MODE_", ("DRIVE", "BUTTON_LIGHTS"), False),
    ("LIGHT_CRUISE_", ("DRIVE", "CRUISE_LIGHTS"), False),
    ("CENTER_", ("CENTER_CONSOLE", "BUTTONS"), False), ("LIGHT_CENTER_", ("CENTER_CONSOLE", "BUTTON_LIGHTS"), False),
    ("KEY_", ("CENTER_CONSOLE", "KEYS"), False), ("LIGHT_KEY_", ("CENTER_CONSOLE", "KEY_LIGHTS"), False),
    ("ROOF_", ("ROOF_CONSOLE", "BUTTONS"), False),
    ("VOICE_CENTER_", ("VOICE", "CENTER"), False), ("VOICE_SIDE_", ("VOICE", "SIDE"), False),
    ("LIGHT_VOICE_", ("VOICE", "BUTTON_LIGHTS"), False),
)


def lua_path(name):
    """Place of an argument in argument_defs.lua, e.g. ("WHEEL", "BUTTON_LIGHTS", "5F"). keep: the full name is the key."""
    if name in EXACT:
        return EXACT[name]
    if name.startswith("LIGHT_ROOF_"):
        key = name[len("LIGHT_ROOF_"):]
        return ("ROOF_CONSOLE", "BUTTON_LIGHTS" if key in ROOF_BUTTONS else "LABEL_LIGHTS", key)
    for kind in ("BAR_", "LAMPS_"):
        if name.startswith(kind):
            key = name[len(kind):]
            device = "ROOF_CONSOLE" if key in ROOF_BARS else "SENSORS"
            return (device, "BARS" if kind == "BAR_" else "BAR_LAMPS", key)
    for prefix, path, keep in sorted(PREFIXES, key=lambda rule: -len(rule[0])):
        if name.startswith(prefix):
            return (*path, name if keep else name[len(prefix):])
    raise RuntimeError(f"Arguments: {name} has no place in argument_defs.lua (build_kitt_args.py, EXACT or PREFIXES)")


def lua_key(key):
    """A table key in Lua: NAME, or ["5F"] when it starts with a digit."""
    return key if key[0].isalpha() or key[0] == "_" else f'["{key}"]'


def lua_table(tree, indent):
    """Lines of a nested table; keys that are numbers (cells from 0 or 1) become a list in their order."""
    pad = "    " * indent
    lines = []
    for key, value in tree.items():
        if isinstance(value, dict):
            if all(part.isdigit() for part in value):
                numbers = [value[part] for part in sorted(value, key=int)]
                lines.append(f"{pad}{key} = {{ {', '.join(str(number) for number in numbers)} }},")
            else:
                lines += [f"{pad}{lua_key(key)} = {{", *lua_table(value, indent + 1), f"{pad}}},"]
        else:
            lines.append(f"{pad}{lua_key(key)} = {value},")
    return lines


def write_lua(dash, buttons):
    """Write argument_defs.lua with every argument, grouped by device. dash, buttons: {name: number} from
    build_kitt_dash_lights.py and build_kitt_controls.py."""
    check()
    flat = {}
    for numbers in (DCS, EXTERIOR, MIRRORS, CONTROLS, INTERIOR, SURFACES, PHYSICS, dash, buttons):
        for name, number in numbers.items():
            if name.upper() in flat:
                raise RuntimeError(f"Arguments: {name.upper()} twice")
            flat[name.upper()] = number
    tree = {}
    for name, number in flat.items():
        *groups, key = lua_path(name)
        node = tree
        for group in groups:
            node = node.setdefault(group, {})
        if key in node:
            raise RuntimeError(f"Arguments: {'.'.join((*groups, key))} twice")
        node[key] = number
    lines = ["-- Written by Shapes/Sources/build_kitt_args.py: all arguments of kitt.edm and Cockpit_KITT.edm, the same numbers",
             "-- in both, grouped by the part of the car. Exterior arguments go from 0 to 1023: never write a",
             "-- higher one, DCS crashes. Lists (SCANNER, VOICE.CENTER, VOICE.SIDE) start at the first cell.",
             "arguments = {", *lua_table(tree, 1), "}", ""]
    LUA.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"Arguments: {len(flat)}, own block {OWN.start}-{OWN.stop - 1}, {LUA.name}")
