# Infantry dog model source

`build_infantry_dog.py` builds `Shapes/infantry_dog.edm` and copies `Textures/dog_coat.png`:

    blender -b --python Mods/tech/infantry-dog/Shapes/Sources/build_infantry_dog.py

- Model: the downloaded `D:/Blender/Animals/Doberman Dog` (three rigged copies of one dog); `INFANTRY_DOG_SOURCE` overrides the path of its `.blend`. The builder takes one dog, transforms mesh and rest pose into unit space, limits the skin weights to four bones, and adds the material, collision shell and bounding box.
- Animations: `dog_animations.json`, the finished 9 Actions (one per DCS argument, as muted NLA strips `<arg>_dog_<name>`), written from the former hand-tuned `infantry_dog.blend`. Edit them in Blender and write the JSON again to change them.
