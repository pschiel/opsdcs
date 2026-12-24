-- Texture test: four cells of cockpit_debug-mod_calibration-rgba.png (top) over the same colors untextured (bottom).
return function(page, mfd)
    -- Top: unmodified opaque PNG texels on ceTexPoly; bottom: equal-RGB ceMeshPoly.
    local colors = {
        {255, 0, 0, 255}, {255, 165, 0, 255},
        {128, 128, 128, 255}, {0, 0, 255, 255},
    }
    local texture = MakeMaterial(LockOn_Options.script_path .. "../Textures/cockpit_debug-mod_calibration-rgba.png", {255, 255, 255, 255})

    for col = 1, 4 do
        local x = -0.72 + (col - 1) * 0.48
        local left = ((col - 1) * 64 + 2) / 256
        local right = (col * 64 - 2) / 256

        local picture = CreateElement "ceTexPoly"
        picture.name = "test_texture_" .. col
        picture.material = texture
        picture.vertices = {{-0.18, 0.18}, {-0.18, -0.18}, {0.18, -0.18}, {0.18, 0.18}}
        picture.indices = default_box_indices
        picture.tex_coords = {{left, 2 / 64}, {left, 62 / 64},
                              {right, 62 / 64}, {right, 2 / 64}}
        picture.init_pos = {x, 0.35, 0}
        mfd.on_page(picture, page)

        local mesh = CreateElement "ceMeshPoly"
        mesh.name = "test_texture_reference_" .. col
        mesh.material = MakeMaterial(nil, colors[col])
        mesh.primitivetype = "triangles"
        mesh.vertices = {{-0.18, 0.18}, {-0.18, -0.18}, {0.18, -0.18}, {0.18, 0.18}}
        mesh.indices = default_box_indices
        mesh.init_pos = {x, -0.35, 0}
        mfd.on_page(mesh, page)
    end
end
