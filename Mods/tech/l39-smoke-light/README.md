# L-39 Smoke Light

From the cockpit you cannot see whether your smoke is on. This mod lights an unused caution lamp while the
smoke generators run. It is also a small example of a DCS plugin system (`add_plugin_systems`): cockpit
scripts loaded on top of an existing aircraft that drive one of its lamps.

Supported aircraft: **L-39C** and **L-39ZA**. The lamp is the blank, reserved
lamp at the top left of the right-hand caution panel in the front cockpit, and
the reserved lamp on the rear caution panel. No game files are changed.

## Install

1. Copy the `l39-smoke-light` folder to
   `Saved Games/DCS/Mods/tech/l39-smoke-light/`
   so that `entry.lua` is at `Saved Games/DCS/Mods/tech/l39-smoke-light/entry.lua`.
2. Start DCS.

To uninstall, delete the folder.

## Use

Load smoke generators on the aircraft and use them as usual: ARMS circuit
breaker on, trigger safety open, trigger to toggle smoke. The lamp follows the
smoke in every view and with any number of smoke pods. The lamp test button
does not light it.

## After a DCS update

The mod reads the smoke state directly from DCS. If a DCS update
breaks that, the mod switches to a fallback that tracks trigger presses. The
fallback is only correct while you stay in the cockpit view: changing the
trigger safety, or dropping below the speed where STAND ALERT goes out, while
in an external view can leave the lamp showing the opposite state.
