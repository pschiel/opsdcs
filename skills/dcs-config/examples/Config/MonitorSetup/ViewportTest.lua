-- Single 1920x1080 display: LEFT_MFCD overlays the upper-left 384x384 pixels.
name = "ViewportTest"
Description = "ViewportTest"

Viewports = {
    Center = {
        x = 0,
        y = 0,
        width = 1920,
        height = 1080,
        viewDx = 0,
        viewDy = 0,
        aspect = 1920/1080,
    }
}

LEFT_MFCD = {
    x = 0,
    y = 0,
    width = 384,
    height = 384,
}

GUI = {
    x = 0,
    y = 0,
    width = 1920,
    height = 1080,
}

UIMainView = GUI
GU_MAIN_VIEWPORT = Viewports.Center
