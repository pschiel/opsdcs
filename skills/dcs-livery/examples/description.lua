-- Annotated livery template (F/A-18C, with an AH-64D light block). Copy to
-- Saved Games/DCS/Liveries/<target>/<livery>/description.lua and restart DCS.
-- Stub: ../references/stubs/description.lua

-- Name of the livery
name = "example livery"

-- List of texture replacements
-- A template of this table with all available model sections can be created with model viewer "Generate livery file"
-- Note: for best upwards compatibility, only specify textures that are actually replaced
livery = {
    {
        -- Name of section in model
        "pilot_F18C_helmet",
        
        -- Texture channel: a Lua constant where one exists, otherwise the number
        -- DIFFUSE             0   Diffuse layer pre PBR, Base Color layer for PBR
        -- NORMAL_MAP          1   Normals/depth (ie. rain/scratches on glass, panel lines, rivets)
        -- SPECULAR            2   Specular map (pre-PBR materials)
        -- DECAL               3   Decal layer, an opacity layer for adding decals without changing the base color layer
        -- DIRT                4   Dirt buildup on an object
        -- DAMAGE              5   Damage color (EDM "Damage Base"): burnt/damaged surface shown where the damage mask applies
        -- PUDDLES             6   Puddles map (water/puddles on surfaces)
        -- SNOW                7   Snow map (snow on surfaces)
        -- SELF_ILLUMINATION   8   Self illumination (diffuse = color, alpha = strength)
        -- AMBIENT_OCCLUSION   9   Ambient occlusion map
        --                    10   Damage normal map (EDM "Damage Normal")
        --                    11   Specular color
        --                    12   Reflection
        -- ROUGHNESS_METALLIC 13   PBR surface properties (RoughMet)
        --                         Red   = ambient occlusion level (black = 100%, white = 0%)
        --                         Green = microsurface, roughness/smoothness (black = smooth/shiny, white = rough/dull)
        --                         Blue  = reflectivity, metal/dielectric (black = dielectric, white = metal)
        --                    14   Glass color map (glass materials)
        --                    15   Damage mask (single-mask damage materials)
        -- FLIR               16   FLIR map
        --                    17   Season mask
        --                    18   RGBA damage mask (EDM "Damage Map": four stages in R, G, B, A)
        -- Channels without a constant have no Lua global; write the number.
        DIFFUSE,
        
        -- texture filename (with or without extension)
        "NameOfTexture",
        
        -- true or omitted: resolve from mounted VFS texture paths
        -- false: load from this livery folder, "../<folder>/name" from a folder beside it
        false
    }

}

-- Available countries
countries = {"USA", "ISR"}

-- Order in livery list
order = 1000

-- F/A-18C argument settings
-- Can be viewed in model viewer
custom_args = 
{
    [323] = 1.0,  -- ladder
    [115] = 1.0,  -- some door
    [38] = 0.8,   -- canopy position
    [24] = 1.0,   -- engine cover
    [224] = 1.0,  -- left wing damage
}

-- AH-64D lights: for an argument-only livery, use livery = {} and replace
-- the F/A-18C custom_args block above with this one.
-- custom_args = {
--     [190] = 1.0, -- left red navigation light
--     [191] = 1.0, -- right green navigation light
--     [192] = 1.0, -- white tail navigation light
--     [193] = 1.0, -- left red anti-collision light
--     [194] = 1.0, -- right red anti-collision light
--     [195] = 1.0, -- left white anti-collision light
--     [196] = 1.0, -- right white anti-collision light
--     [200] = 1.0, -- formation lights
--     [209] = 1.0, -- search / landing light
-- }
