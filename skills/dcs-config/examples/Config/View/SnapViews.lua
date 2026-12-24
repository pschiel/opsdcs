-- Saved Games/DCS/Config/View/SnapViews.lua layout, one aircraft shown: snap views per aircraft type and player slot.
-- Entries 1-10: snap view slots iCommandViewSnapView0-9 (assignable, default LWin+Num0..Num9); 11, 12: left and right
-- mirror; 13: default view; 14: default view in VR.
-- DCS writes this file; it overrides install Config/View/SnapViewsDefault.lua.
SnapViews = {}
SnapViews["A-10A"] = {
[1] = {-- player slot 1
	[1] = {--LWin + Num0 : Snap View 0
		viewAngle		= 65.000000,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -26.000000,
		x_trans			= 0.000000,
		y_trans			= 0.000000,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[2] = {--LWin + Num1 : Snap View 1
		viewAngle		= 49.626770,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -90.631294,
		x_trans			= 0.180499,
		y_trans			= -0.137064,
		z_trans			= -0.250000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[3] = {--LWin + Num2 : Snap View 2
		viewAngle		= 30.395041,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -94.329208,
		x_trans			= 0.372718,
		y_trans			= -0.054055,
		z_trans			= 0.250000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[4] = {--LWin + Num3 : Snap View 3
		viewAngle		= 55.238567,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -90.631294,
		x_trans			= 0.158523,
		y_trans			= -0.137064,
		z_trans			= 0.250000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[5] = {--LWin + Num4 : Snap View 4
		viewAngle		= 35.000000,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -10.651850,
		x_trans			= 0.327622,
		y_trans			= -0.278207,
		z_trans			= -0.244799,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[6] = {--LWin + Num5 : Snap View 5
		viewAngle		= 34.340549,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -9.500000,
		x_trans			= 0.000000,
		y_trans			= 0.000000,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[7] = {--LWin + Num6 : Snap View 6
		viewAngle		= 35.000000,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -10.651850,
		x_trans			= 0.327622,
		y_trans			= -0.278207,
		z_trans			= 0.244799,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[8] = {--LWin + Num7 : Snap View 7
		viewAngle		= 68.628296,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 68.292320,
		vAngle			= -11.477349,
		x_trans			= 0.000000,
		y_trans			= 0.000000,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[9] = {--LWin + Num8 : Snap View 8
		viewAngle		= 68.628296,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= 30.227919,
		x_trans			= 0.000000,
		y_trans			= 0.000000,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[10] = {--LWin + Num9 : Snap View 9
		viewAngle		= 68.628296,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= -67.172974,
		vAngle			= -11.477349,
		x_trans			= 0.000000,
		y_trans			= 0.000000,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[11] = {--look at left  mirror
		viewAngle		= 70.000000,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 20.000000,
		vAngle			= 8.000000,
		x_trans			= 0.360000,
		y_trans			= -0.041337,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[12] = {--look at right mirror
		viewAngle		= 70.000000,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= -20.000000,
		vAngle			= 8.000000,
		x_trans			= 0.360000,
		y_trans			= -0.041337,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[13] = {--default view
		viewAngle		= 61.000000,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -23.000000,
		x_trans			= 0.360000,
		y_trans			= -0.041337,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
	[14] = {--default view - VR
		viewAngle		= 75.000000,--FOV
		viewAngleVertical= 0.000000,--VFOV
		hAngle			= 0.000000,
		vAngle			= -23.000000,
		x_trans			= 0.146000,
		y_trans			= 0.036000,
		z_trans			= 0.000000,
		rollAngle		= 0.000000,
		cockpit_version	= 0,
	},
},
}
