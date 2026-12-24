# Object API example

Moves one draw argument of every aircraft of a plugin, AI and player, from C++. It only uses the official header `$DCS_GAME_ROOT/API/include/ed_object_access.h` and needs no flight model. Static objects and stationary ground units get no calls; do not rely on it for other object types.

`object_api.cpp` moves argument 383 smoothly between 0 and 1. Each aircraft has its own data, so it starts at 0 when it is created. Change `ARGUMENT` to an argument of your model that nothing else writes. Arguments that the model does not have also change, so you can test it with any aircraft.

## Build

With Visual Studio 2022 and CMake, from the repository root (`DCS_GAME_ROOT` is an environment variable, or add `-DDCS_GAME_ROOT="<DCS folder>"`):

```text
cmake -S skills/dcs-cpp/examples/object-api -B skills/dcs-cpp/examples/object-api/build -G "Visual Studio 17 2022" -A x64
cmake --build skills/dcs-cpp/examples/object-api/build --config Release
```

## Install

1. Exit DCS. Copy `build/object_api.dll` into `bin/` of a mod that declares its own aircraft with `add_aircraft`.
2. In its `entry.lua`, add the DLL to `declare_plugin`. Keep the other `binaries`:

   ```lua
   binaries = { "my_efm", "object_api" },
   load_immediately = true, -- otherwise the DLL is not loaded if only AI aircraft use the plugin
   ```

3. Start DCS and put an aircraft of the mod in a mission. Read the argument in a mission script: `Unit.getByName("<unit>"):getDrawArgumentValue(383)`.

**All DLLs of a plugin share one `cookie` per aircraft: export the `ed_on_object_*` functions from only one of them.** If two DLLs keep their own pointers there, one uses or deletes the data of the other, which corrupts memory. To use the functions in an EFM, add them to its DLL instead of a second one.
