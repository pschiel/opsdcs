-- Line test: the four ways to draw a line, top to bottom: ceSMultiLine (shader line settings of MFD_init.lua),
-- ceSimpleLineObject, ceMeshPoly lines, thin ceMeshPoly quad.
return function(page, mfd)
    local stroke = CreateElement "ceSMultiLine"
    stroke.name = "test_stroke_line"
    stroke.material = MakeMaterial(nil, {255, 255, 0, 255})
    stroke.vertices = {{-0.65, 0.7}, {0.65, 0.7}}
    stroke.indices = {0, 1}
    stroke.thickness = 1.0
    stroke.fuzziness = 0.0
    mfd.on_page(stroke, page)

    local simple = CreateElement "ceSimpleLineObject"
    simple.name = "test_simple_line"
    simple.material = MakeMaterial(nil, {0, 255, 255, 255})
    simple.vertices = {{-0.65, 0.25}, {0.65, 0.25}}
    simple.indices = {0, 1}
    simple.width = 0.01
    mfd.on_page(simple, page)

    local mesh_line = CreateElement "ceMeshPoly"
    mesh_line.name = "test_mesh_line"
    mesh_line.material = MakeMaterial(nil, {255, 0, 255, 255})
    mesh_line.primitivetype = "lines"
    mesh_line.vertices = {{-0.65, -0.25}, {0.65, -0.25}}
    mesh_line.indices = {0, 1}
    mesh_line.width = 1.0
    mfd.on_page(mesh_line, page)

    local quad = CreateElement "ceMeshPoly"
    quad.name = "test_quad_line"
    quad.material = MakeMaterial(nil, {255, 140, 0, 255})
    quad.vertices = {{-0.65, -0.69}, {-0.65, -0.71}, {0.65, -0.71}, {0.65, -0.69}}
    quad.indices = default_box_indices
    mfd.on_page(quad, page)
end
