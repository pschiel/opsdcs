-- Monitor setup: one 6040x1080 view across three 1920x1080 screens with 140 px bezel compensation; GUI on the center screen.
-- Copy to Saved Games/DCS/Config/MonitorSetup/ and select it in Options > System > Monitors.
name = 'Surround Bezel 6040x1080';
Description = 'Surround Bezel 6040x1080';

Viewports = {
     Center = {
          x = 0,
          y = 0,
          width = 6040,
          height = 1080,
          viewDx = 0,
          viewDy = 0,
          aspect = 6040/1080,
     }
}

GUI = {
	x = 1920+140,
	y = 0,
	width = 1920,
	height = 1080,
}

UIMainView = GUI
GU_MAIN_VIEWPORT = GUI
