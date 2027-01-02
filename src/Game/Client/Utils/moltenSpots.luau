-- The places on the Molten Giant his effects hang from, each in its bone's own frame: written by Assets/effects/core/moltenfx/giant.py
-- out of his model's marks.json and rig.json.
return table.freeze({
	Eyes = {
		{ Bone = "Head", Offset = Vector3.new(3.528, 3.048, 4.69) },
		{ Bone = "Head", Offset = Vector3.new(-3.528, 2.719, 4.69) },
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
	ShoulderL = { Bone = "ShoulderL", Offset = Vector3.new(4.62, 8.907, 3.424) },
	ShoulderR = { Bone = "ShoulderR", Offset = Vector3.new(-3.387, 8.174, 2.234) },
	Claws = {
		{ Bone = "FingerAL", Offset = Vector3.new(1.872, -2.48, 7.49) },
		{ Bone = "FingerBL", Offset = Vector3.new(0.1861, -2.58, 9.118) },
		{ Bone = "FingerCL", Offset = Vector3.new(-1.3, -2.38, 7.153) },
		{ Bone = "ThumbL", Offset = Vector3.new(-4.617, -2.78, 4.924) },
	},
	-- Where molten rock runs off him.
	Drip = {
		{ Bone = "Chest", Offset = Vector3.new(1, -4.013, 5.45) },
		{ Bone = "Chest", Offset = Vector3.new(-1.2, -3.815, 5.45) },
		{ Bone = "Chest", Offset = Vector3.new(6.419, 8.179, 1.312) },
		{ Bone = "ShoulderR", Offset = Vector3.new(-8.177, -3.115, -3.906) },
		{ Bone = "ForearmR", Offset = Vector3.new(-0.4165, -9.258, 4.402) },
		{ Bone = "ForearmR", Offset = Vector3.new(0.3835, -5.587, 0.6021) },
		{ Bone = "Head", Offset = Vector3.new(-4.592, -0.7543, 3.312) },
		{ Bone = "Jaw", Offset = Vector3.new(-3.248, -4.411, 3.432) },
		{ Bone = "Jaw", Offset = Vector3.new(-4.032, -4.595, 1.192) },
		{ Bone = "HandR", Offset = Vector3.new(-3.9, -4.1, 12.98) },
		{ Bone = "HandR", Offset = Vector3.new(2, -2.3, 12.98) },
		{ Bone = "HandR", Offset = Vector3.new(-1.4, -0.8, 12.98) },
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
