# Infantry Dog

A dog as an infantry unit, made as an example of how infantry animation works in DCS. DCS drives a fixed set
of model arguments for walking, running, stopping, the transitions between them, idle, breathing, dying and
the alarm state. Which argument moves when, and which phase ranges a model must provide, is not obvious;
`Database/infantry_dog.lua` lists them and the model in `Shapes/infantry_dog.edm` implements them.

The dog also has a close-range bite as its weapon. DCS handles fire at such short range poorly, so the
attack hardly works.

## Use

Mission Editor: Ground units → Infantry → **[ops] Infantry Dog**. It walks and runs routes like any
infantry, up to 45 km/h, and sits down on alarm state RED.

`Scripts/infantry-dog-ai.lua` makes a dog chase and bite the nearest enemy ground unit and return home. It
needs a desanitized `Scripts/MissionScripting.lua`; how to load it and which unit it controls is at the top
of the script. The mission **Infantry Dog - Caucasus - AI Test** (mission list, not Instant Action) uses it.

## Notes

- Animations and model build: `Shapes/Sources/README.md`. Credits: `ATTRIBUTION.md`.
