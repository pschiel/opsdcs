# Third-Party Asset Attribution

The helicopter geometry and textures in `Shapes/` (`S64_Skycrane.edm`, `Cockpit_S64_Skycrane.edm`,
`S64_rotor_hub.edm`, `S64_rotor_*.fbx`) and `Textures/` are based on ["Sikorsky S-64 Skycrane" by helijah](https://sketchfab.com/3d-models/sikorsky-s-64-skycrane-e33d6c36c6fd4268a6759a171564dbc1)
(Emmanuel Baranger, made for FlightGear), licensed under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/).
The cockpit interior and its instruments are by Wayne Bragg, as credited in the model.

The model was modified for DCS World by `Shapes/Sources/build_s64.py`: converted to EDM with EDM materials,
turned to DCS axes, split into moving parts and animated (rotors, struts, torque links, wheels, cab doors),
given collision shells and lines and a cargo-hook connector, split into an exterior and a cockpit model,
reduced for the exterior (flat switch panels replaced by rendered texture cards, heavy interior parts
decimated), and its main rotor rebuilt as a procedural rotor hub and blade. `Textures/S64_Panel_Cards.png`
is rendered from the model's own panels; `Skins/1/icon-38x38.png` is rendered from the model.
