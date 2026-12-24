-- Bouncing DVD logo, shared by Pages/dvd.lua (drawing) and device/TV.lua (motion). Sizes are page units; the page spans x -1..1.
return {
    width = 0.6,
    height = 0.36, -- tv_dvd_logo.png is 320 x 192 (5:3)
    speed = 0.25,  -- page units per second along each axis
    -- Device scripts lack GetAspect(); this screen is about 4:3. It only sets the
    -- vertical speed ratio; the page uses the real aspect for the edges.
    aspect = 0.75,
    -- One tint per bounce, applied to the white logo through its material.
    colors = {
        { 40, 110, 255, 255 },  -- blue
        { 255, 40, 200, 255 },  -- magenta
        { 255, 230, 30, 255 },  -- yellow
        { 40, 230, 80, 255 },   -- green
        { 255, 120, 20, 255 },  -- orange
        { 30, 220, 230, 255 },  -- cyan
        { 170, 60, 255, 255 },  -- purple
    },
}
