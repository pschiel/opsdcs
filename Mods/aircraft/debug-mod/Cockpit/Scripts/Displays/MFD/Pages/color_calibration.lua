-- Color calibration: seven opaque, untextured ceMeshPoly ramps; rows run top to bottom.
-- Columns run from the first endpoint to the second, including both endpoints.
return function(page, mfd)
    local steps = {0, 17, 34, 51, 68, 85, 102, 119,
                   136, 153, 170, 187, 204, 221, 238, 255}

    for row = 1, 7 do
        for col = 1, 16 do
            local value = steps[col]
            local rgba
            if row == 1 then        -- black -> red
                rgba = {value, 0, 0, 255}
            elseif row == 2 then    -- black -> yellow
                rgba = {value, value, 0, 255}
            elseif row == 3 then    -- black -> CSS orange (#FFA500)
                rgba = {value, (col - 1) * 11, 0, 255}
            elseif row == 4 then    -- black -> green
                rgba = {0, value, 0, 255}
            elseif row == 5 then    -- black -> blue
                rgba = {0, 0, value, 255}
            elseif row == 6 then    -- red -> yellow
                rgba = {255, value, 0, 255}
            else                    -- green -> yellow
                rgba = {value, 255, 0, 255}
            end

            local tile = CreateElement "ceMeshPoly"
            tile.name = "cal_r" .. row .. "_c" .. col
            tile.material = MakeMaterial(nil, rgba)
            tile.primitivetype = "triangles"
            tile.vertices = {{-0.052, 0.095}, {-0.052, -0.095},
                             {0.052, -0.095}, {0.052, 0.095}}
            tile.indices = default_box_indices
            tile.init_pos = {-0.9 + (col - 1) * 0.12, 0.78 - (row - 1) * 0.26, 0}
            mfd.on_page(tile, page)
        end
    end
end
