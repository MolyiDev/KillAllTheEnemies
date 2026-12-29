-- What of a giant hangs on which of his bones, as boxes in each bone's own frame (middle, half), by the part of him that is a mesh of its own: his arms, and all the
-- rest of him. Written by Assets/models/Bosses/CoreGiant/game/boxes.py out of the models: not by hand.
type TBoxes = { [string]: { [string]: { Vector3 } } }

local GiantBoxes = {}

GiantBoxes.Crystal = {
	ArmL = {
		FingerAL = { Vector3.new(0.3, -0.56, 1.76), Vector3.new(1.66, 1.8, 3.04) },
		FingerBL = { Vector3.new(0.05, -0.62, 2.1), Vector3.new(1.42, 1.85, 3.14) },
		FingerCL = { Vector3.new(-0.21, -0.49, 1.79), Vector3.new(1.58, 1.77, 3.01) },
		ForearmL = { Vector3.new(0.59, -1.79, 4.76), Vector3.new(6, 7.76, 6.8) },
		HandL = { Vector3.new(-0.8, -0.93, 2.74), Vector3.new(4.06, 2.71, 3.07) },
		ThumbL = { Vector3.new(-0.87, -0.61, 0.83), Vector3.new(2.9, 2.06, 2.87) },
		UpperArmL = { Vector3.new(3, -5.36, 0.29), Vector3.new(4.48, 5.24, 2.94) },
	},
	ArmR = {
		FingerAR = { Vector3.new(-1.57, 0.28, 2.18), Vector3.new(2.95, 2.08, 5.22) },
		FingerBR = { Vector3.new(-0.54, 1.51, 2.1), Vector3.new(2.09, 3, 4.77) },
		FingerCR = { Vector3.new(1.71, 0.8, 2.57), Vector3.new(2.56, 1.99, 4.18) },
		ForearmR = { Vector3.new(-0.69, -2.51, 4.8), Vector3.new(4.53, 6.18, 6.77) },
		HandR = { Vector3.new(-0.29, 0.86, 5.46), Vector3.new(5.27, 5.45, 7.12) },
		ThumbR = { Vector3.new(-1.18, -1.97, 2.55), Vector3.new(1.78, 2, 3.64) },
		UpperArmR = { Vector3.new(-3.33, -5.14, 0), Vector3.new(4.46, 5.49, 3.09) },
	},
	Trunk = {
		Chest = { Vector3.new(0.1, 8.19, -1.64), Vector3.new(12.26, 9.77, 9.43) },
		CrownL = { Vector3.new(3.21, 0.47, -0.59), Vector3.new(7.08, 7.75, 8.65) },
		CrownR = { Vector3.new(-3.91, 0.55, -1.23), Vector3.new(5.28, 7.93, 7.04) },
		Head = { Vector3.new(-0.85, 2.61, 2.03), Vector3.new(5.55, 4.46, 3.77) },
		Heart = { Vector3.new(-0.11, 0.31, 0.05), Vector3.new(3.25, 3.65, 1.93) },
		Jaw = { Vector3.new(0.05, -0.49, 2.5), Vector3.new(4.05, 2.51, 2.9) },
		Neck = { Vector3.new(0, 0.68, 0.6), Vector3.new(3.3, 2.8, 2.7) },
		ShoulderL = { Vector3.new(6.44, 1.07, 0.9), Vector3.new(6.4, 5.12, 6.32) },
		ShoulderR = { Vector3.new(-6.34, 1.25, 0.04), Vector3.new(6.24, 5.43, 5.92) },
		Spine = { Vector3.new(-0.02, 2.37, 0.93), Vector3.new(8.22, 3.83, 6.86) },
		Stone = { Vector3.new(1.03, 2.95, -0.27), Vector3.new(3.24, 5.48, 2.3) },
		Waist = { Vector3.new(-0.04, -3.1, 0.33), Vector3.new(11.17, 9.4, 8.86) },
	},
} :: TBoxes
GiantBoxes.Molten = {
	ArmL = {
		FingerAL = { Vector3.new(0.28, 1.26, 2.91), Vector3.new(1.88, 3.71, 4.59) },
		FingerBL = { Vector3.new(-0.02, 1.66, 3.84), Vector3.new(1.31, 4.21, 5.26) },
		FingerCL = { Vector3.new(-0.13, 1.19, 2.77), Vector3.new(1.66, 3.54, 4.38) },
		ForearmL = { Vector3.new(0.5, -3.13, 5.19), Vector3.new(4.96, 6.51, 6.46) },
		HandL = { Vector3.new(-0.73, -0.76, 2.66), Vector3.new(3.96, 2.88, 3.21) },
		ThumbL = { Vector3.new(-1.32, 0.66, 1.47), Vector3.new(3.32, 3.41, 3.48) },
		UpperArmL = { Vector3.new(2.88, -5, 0.17), Vector3.new(4.9, 5.87, 3.71) },
	},
	ArmR = {
		FingerAR = { Vector3.new(-4.3, 0.5, 4.2), Vector3.new(2.21, 5.5, 5.5) },
		FingerBR = { Vector3.new(-0.52, 4.27, 3.6), Vector3.new(3.33, 1.25, 3.64) },
		FingerCR = { Vector3.new(3.56, 0.8, 4.2), Vector3.new(2.18, 5.29, 5.31) },
		ForearmR = { Vector3.new(0.14, -2.81, 4.63), Vector3.new(4.6, 5.99, 5.9) },
		HandR = { Vector3.new(-0.08, 0.5, 6.8), Vector3.new(4.88, 5.4, 5.5) },
		ThumbR = { Vector3.new(0.56, 2.6, 9.55), Vector3.new(2.69, 3.22, 1) },
		UpperArmR = { Vector3.new(-3.04, -5.15, 0.01), Vector3.new(5.29, 6.04, 4.11) },
	},
	Trunk = {
		Chest = { Vector3.new(0.13, 6.23, -0.43), Vector3.new(11.4, 11.03, 8.39) },
		CrownL = { Vector3.new(-0.29, -4.43, -4.47), Vector3.new(1.64, 1.59, 2.36) },
		CrownR = { Vector3.new(0.56, -5.25, -4.38), Vector3.new(3.66, 2.64, 2.96) },
		FanA = { Vector3.new(9.03, 4.8, -1.9), Vector3.new(10.75, 6.85, 2.9) },
		FanB = { Vector3.new(5.58, 7.84, -2.11), Vector3.new(8.41, 10.71, 3.45) },
		FanC = { Vector3.new(0.48, 10.89, -2.63), Vector3.new(4.1, 12.76, 4.14) },
		FanD = { Vector3.new(-5.33, 7.91, -2.46), Vector3.new(8.36, 10.93, 3.94) },
		FanE = { Vector3.new(-10.25, 5.13, -1.94), Vector3.new(11.98, 7.23, 2.95) },
		Head = { Vector3.new(0.84, 1.9, 1.6), Vector3.new(5.88, 5.01, 4.96) },
		Heart = { Vector3.new(0.16, -0.09, -0), Vector3.new(3.15, 3.41, 2.16) },
		Jaw = { Vector3.new(0.24, -1.63, 2.54), Vector3.new(4.46, 3.37, 3.36) },
		Lens = { Vector3.new(0, -0, 0), Vector3.new(3.23, 3.23, 1.1) },
		Neck = { Vector3.new(0.13, 1.09, 0.16), Vector3.new(2.85, 3.58, 3.4) },
		RibL = { Vector3.new(3.35, -0.52, 1.16), Vector3.new(4.8, 5.68, 3.49) },
		RibR = { Vector3.new(-3.06, -0.62, 1.82), Vector3.new(4.11, 5.58, 3.89) },
		ShoulderL = { Vector3.new(7.32, 2.84, 0.1), Vector3.new(6.86, 7.09, 7.14) },
		ShoulderR = { Vector3.new(-7.47, 2.4, 0.21), Vector3.new(7.4, 6.96, 7.05) },
		Spine = { Vector3.new(-0.14, 2.44, 0.33), Vector3.new(6.91, 3.36, 5.8) },
		Stone = { Vector3.new(11.93, 4.02, -1.01), Vector3.new(2.71, 2.85, 1.8) },
		Waist = { Vector3.new(-0.01, -2.9, 0.11), Vector3.new(10.03, 9.6, 8.31) },
	},
} :: TBoxes
GiantBoxes.Shattered = {
	ArmL = {
		ShoulderL = { Vector3.new(1.8, 2.03, 0.71), Vector3.new(6.36, 6.81, 7.53) },
		UpperArmL = { Vector3.new(1.94, -0.9, 0.59), Vector3.new(5.48, 5.74, 5.41) },
	},
	ArmR = {
		ShoulderR = { Vector3.new(0.77, -0.96, -0.83), Vector3.new(4.2, 5.87, 6.42) },
		UpperArmR = { Vector3.new(-1.5, -2.42, -0.16), Vector3.new(2.55, 4.53, 3.69) },
	},
	Trunk = {
		ChestL = { Vector3.new(1.66, -0.83, 0.55), Vector3.new(5.75, 9.15, 7.13) },
		ChestR = { Vector3.new(-0.99, 0.55, -0.13), Vector3.new(6.74, 8.11, 6.92) },
		CrownL = { Vector3.new(2.44, 2.39, -1.49), Vector3.new(6.05, 4.38, 3.83) },
		CrownR = { Vector3.new(-2.12, 7.2, -1.63), Vector3.new(5.58, 8.49, 3.87) },
		HeadL = { Vector3.new(1.31, 0.15, 0.18), Vector3.new(3.51, 4.85, 5.93) },
		HeadR = { Vector3.new(-2.56, 1.7, 0.79), Vector3.new(4.99, 5.16, 5.97) },
		Heart = { Vector3.new(-0.35, -0.03, -0.61), Vector3.new(4.23, 4.83, 4.23) },
		Jaw = { Vector3.new(-0.69, -1.23, 0.82), Vector3.new(3.96, 2.52, 3.58) },
		Spine = { Vector3.new(-0.43, 0.46, -0.82), Vector3.new(10.23, 8.23, 2.72) },
		Waist = { Vector3.new(1.53, -0.92, 0.01), Vector3.new(7.05, 3.86, 6.69) },
	},
} :: TBoxes
GiantBoxes.HandL = {
	All = {
		Cuff = { Vector3.new(-0.68, 1.25, -0.22), Vector3.new(4.28, 3.4, 2.42) },
		FingerA = { Vector3.new(-0.21, 0.27, 1.88), Vector3.new(1.11, 1.14, 2.73) },
		FingerB = { Vector3.new(-0.02, 0.31, 2.02), Vector3.new(1.01, 1.25, 2.94) },
		FingerC = { Vector3.new(0.05, 0.27, 1.93), Vector3.new(0.99, 1.17, 2.82) },
		FingerD = { Vector3.new(0.27, 0.22, 1.66), Vector3.new(1.13, 1.05, 2.47) },
		Palm = { Vector3.new(-0.06, 0.98, -0.04), Vector3.new(4.16, 3.08, 3.77) },
		Thumb = { Vector3.new(-1.3, 0.1, 1.19), Vector3.new(2.21, 1.14, 2.19) },
		TipA = { Vector3.new(-0.02, -0.31, 1.9), Vector3.new(0.88, 1.09, 2.7) },
		TipB = { Vector3.new(-0.01, -0.33, 2.02), Vector3.new(0.95, 1.17, 2.88) },
		TipC = { Vector3.new(0, -0.35, 1.94), Vector3.new(0.9, 1.15, 2.76) },
		TipD = { Vector3.new(0.06, -0.29, 1.63), Vector3.new(0.87, 1.01, 2.37) },
		TipThumb = { Vector3.new(-0.59, -0.15, 1.22), Vector3.new(1.51, 1.03, 2.18) },
	},
} :: TBoxes
GiantBoxes.HandR = {
	All = {
		Cuff = { Vector3.new(0.68, 1.25, -0.22), Vector3.new(4.28, 3.4, 2.42) },
		FingerA = { Vector3.new(0.21, 0.27, 1.88), Vector3.new(1.11, 1.14, 2.73) },
		FingerB = { Vector3.new(0.02, 0.31, 2.02), Vector3.new(1.01, 1.25, 2.94) },
		FingerC = { Vector3.new(-0.05, 0.27, 1.93), Vector3.new(0.99, 1.17, 2.82) },
		FingerD = { Vector3.new(-0.27, 0.22, 1.66), Vector3.new(1.13, 1.05, 2.47) },
		Palm = { Vector3.new(0.06, 0.98, -0.04), Vector3.new(4.16, 3.08, 3.77) },
		Thumb = { Vector3.new(1.3, 0.1, 1.19), Vector3.new(2.21, 1.14, 2.19) },
		TipA = { Vector3.new(0.02, -0.31, 1.9), Vector3.new(0.88, 1.09, 2.7) },
		TipB = { Vector3.new(0.01, -0.33, 2.02), Vector3.new(0.95, 1.17, 2.88) },
		TipC = { Vector3.new(-0, -0.35, 1.94), Vector3.new(0.9, 1.15, 2.76) },
		TipD = { Vector3.new(-0.06, -0.29, 1.63), Vector3.new(0.87, 1.01, 2.37) },
		TipThumb = { Vector3.new(0.59, -0.15, 1.22), Vector3.new(1.51, 1.03, 2.18) },
	},
} :: TBoxes
-- The same body, painted otherwise.
GiantBoxes.Core = GiantBoxes.Shattered

return table.freeze(GiantBoxes)
