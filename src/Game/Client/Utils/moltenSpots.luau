-- The places on the Molten Giant his effects hang from, each in its bone's own frame: written by Assets/effects/core/moltenfx/giant.py
-- out of his model's marks.json and rig.json.
return table.freeze({
	Eyes = {
		{ Bone = "Head", Offset = Vector3.new(2.503, 1.79, 4.23) },
		{ Bone = "Head", Offset = Vector3.new(-1.087, 0.091, 4.24) },
	},
	Mouth = { Bone = "Head", Offset = Vector3.new(0, -0.8, 4) },
	Heart = { Bone = "Heart", Offset = Vector3.new(0, 0, 2.8) },
	Lens = { Bone = "Lens", Offset = Vector3.new(0, 0, 1) },
	Palm = { Bone = "HandL", Offset = Vector3.new(-0.4, -2.5, 2.2) },
	Hammer = { Bone = "HandR", Offset = Vector3.new(0, 0.4, 6.6) },
	HammerFace = { Bone = "ThumbR", Offset = Vector3.new(0.6, 2.6, 10.3) },
	HammerFloor = { Bone = "HandR", Offset = Vector3.new(0, -5, 6.6) },
	CapOuter = { Bone = "FingerAR", Offset = Vector3.new(-6.2, 0.4, 4.2) },
	CapInner = { Bone = "FingerCR", Offset = Vector3.new(5.4, 0.8, 4.2) },
	ShoulderL = { Bone = "ShoulderL", Offset = Vector3.new(3.666, 9.928, -3.453) },
	ShoulderR = { Bone = "ShoulderR", Offset = Vector3.new(-2.381, 9.362, -3.892) },
	Claws = {
		{ Bone = "FingerAL", Offset = Vector3.new(1.876, -2.45, 7.504) },
		{ Bone = "FingerBL", Offset = Vector3.new(0.1857, -2.55, 9.099) },
		{ Bone = "FingerCL", Offset = Vector3.new(-1.301, -2.35, 7.155) },
		{ Bone = "ThumbL", Offset = Vector3.new(-4.642, -2.75, 4.951) },
	},
	-- Where molten rock runs off him.
	Drip = {
		{ Bone = "Chest", Offset = Vector3.new(5.6, -4.8, 5) },
		{ Bone = "Chest", Offset = Vector3.new(-3.8, -4.4, 5.2) },
		{ Bone = "Chest", Offset = Vector3.new(3, 6.4, 5.4) },
		{ Bone = "Head", Offset = Vector3.new(-4.368, -3.112, 2.864) },
		{ Bone = "Jaw", Offset = Vector3.new(-1.904, -5, 2.536) },
		{ Bone = "Jaw", Offset = Vector3.new(-3.584, -4.328, 1.416) },
		{ Bone = "ShoulderR", Offset = Vector3.new(-6.9, -4.2, 5) },
		{ Bone = "ForearmR", Offset = Vector3.new(-1, -7.7, 2.8) },
		{ Bone = "ForearmR", Offset = Vector3.new(1, -8.8, 4.8) },
		{ Bone = "HandR", Offset = Vector3.new(4, -4.499, 11.89) },
		{ Bone = "HandR", Offset = Vector3.new(-4.1, -4.073, 11.86) },
	},
	-- The five blades on his back, root to tip.
	Fan = {
		{ Bone = "FanA", Root = Vector3.new(0, 0, 0), Tip = Vector3.new(19.01, 10.28, -4.111) },
		{ Bone = "FanB", Root = Vector3.new(0, 0, 0), Tip = Vector3.new(13.06, 17.65, -4.941) },
		{ Bone = "FanC", Root = Vector3.new(0, 0, 0), Tip = Vector3.new(0.711, 23.72, -5.692) },
		{ Bone = "FanD", Root = Vector3.new(0, 0, 0), Tip = Vector3.new(-14.96, 19.18, -5.755) },
		{ Bone = "FanE", Root = Vector3.new(0, 0, 0), Tip = Vector3.new(-21.48, 11.02, -4.186) },
	},
})
