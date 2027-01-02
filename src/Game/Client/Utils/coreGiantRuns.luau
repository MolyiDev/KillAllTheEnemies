-- Where lava runs down the crystal giant's stone, from the top of each run to the edge it hangs from: written by Assets/effects/core/giantfx/
-- runs.py, walked down his own mesh as he stands while it pours. Offset and Out (the way out of the stone) and Along (the way it runs) are in the bone's frame.
return table.freeze({
	Body = {
		{
			Width = 3.76,
			IsEdge = true,
			Points = {
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-6.426, -5.888, 1.384),
					Out = Vector3.new(-0.7227, 0.6771, 0.1388),
					Along = Vector3.new(-0.2687, -0.4603, 0.8461),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-2.67, 0.02703, 2.363),
					Out = Vector3.new(-0.7023, 0.6984, 0.1373),
					Along = Vector3.new(-0.5791, -0.6728, 0.4605),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-3.454, -1.187, 4.513),
					Out = Vector3.new(-0.61, 0.7514, 0.2514),
					Along = Vector3.new(-0.5906, -0.6427, 0.4881),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-4.352, -1.679, 4.908),
					Out = Vector3.new(-0.5028, 0.7861, 0.3595),
					Along = Vector3.new(-0.5157, -0.6065, 0.6052),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-4.315, -3.849, 8.655),
					Out = Vector3.new(-0.5732, 0.5454, 0.6115),
					Along = Vector3.new(-0.2066, -0.8183, 0.5363),
				},
				{
					Bone = "HandR",
					Offset = Vector3.new(-3.2, -2.392, 3.66),
					Out = Vector3.new(0, 0, 1),
					Along = Vector3.new(0, -1, 0),
				},
			},
		},
		{
			Width = 3.13,
			IsEdge = true,
			Points = {
				{
					Bone = "Chest",
					Offset = Vector3.new(-8.886, 7.413, -5.842),
					Out = Vector3.new(-0.7131, 0.3229, -0.6223),
					Along = Vector3.new(-0.5907, -0.7547, 0.2854),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-9.713, 6.356, -5.443),
					Out = Vector3.new(-0.7131, 0.3229, -0.6223),
					Along = Vector3.new(-0.6767, -0.5486, 0.4909),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-10.73, 6.407, -4.238),
					Out = Vector3.new(-0.7713, 0.02199, -0.6362),
					Along = Vector3.new(-0.4258, -0.7605, 0.4901),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-10.68, 4.052, -3.183),
					Out = Vector3.new(-0.9319, -0.1704, -0.3202),
					Along = Vector3.new(-0.124, -0.6797, 0.7229),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-10.75, 4.51, 0.8907),
					Out = Vector3.new(-0.9546, 0.2886, -0.07362),
					Along = Vector3.new(-0.2778, -0.7741, 0.5688),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-10.84, 2.498, 1.339),
					Out = Vector3.new(-0.9833, -0.07961, 0.1632),
					Along = Vector3.new(0.1653, -0.7646, 0.6229),
				},
			},
		},
		{
			Width = 2.32,
			IsEdge = true,
			Points = {
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-3.658, 0.1443, -0.3906),
					Out = Vector3.new(-0.8856, 0.4641, -0.01715),
					Along = Vector3.new(-0.3353, -0.6135, 0.7149),
				},
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-4.359, -1.141, 1.047),
					Out = Vector3.new(-0.8856, 0.4641, -0.01715),
					Along = Vector3.new(-0.4319, -0.8095, 0.3977),
				},
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-5.045, -2.901, 1.167),
					Out = Vector3.new(-0.6436, 0.7473, 0.1654),
					Along = Vector3.new(-0.3832, -0.5017, 0.7755),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(0.4747, 2.775, 4.148),
					Out = Vector3.new(-0.04986, 0.8964, 0.4405),
					Along = Vector3.new(-0.7025, -0.345, 0.6225),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-1.439, 2.68, 5.439),
					Out = Vector3.new(0.04614, 0.9879, 0.1478),
					Along = Vector3.new(-0.5208, -0.1025, 0.8475),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-1.993, 0.2007, 8.985),
					Out = Vector3.new(-0.01018, 0.7783, 0.6278),
					Along = Vector3.new(-0.1276, -0.6236, 0.7712),
				},
			},
		},
		{
			Width = 2.16,
			IsEdge = true,
			Points = {
				{
					Bone = "Chest",
					Offset = Vector3.new(-8.038, 8.708, -2.97),
					Out = Vector3.new(-0.4914, 0.8534, 0.174),
					Along = Vector3.new(-0.4174, -0.4061, 0.8129),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-9.704, 7.304, 0.1898),
					Out = Vector3.new(-0.4599, 0.8781, 0.132),
					Along = Vector3.new(-0.2262, -0.2596, 0.9389),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-9.445, 7.13, 2.16),
					Out = Vector3.new(-0.4642, 0.7382, 0.4895),
					Along = Vector3.new(0.2322, -0.4319, 0.8716),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-8.004, 3.133, 5.938),
					Out = Vector3.new(-0.5963, 0.1593, 0.7868),
					Along = Vector3.new(0.4003, -0.7905, 0.4635),
				},
			},
		},
		{
			Width = 1.63,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmR",
					Offset = Vector3.new(3.572, -0.6118, 3.196),
					Out = Vector3.new(-0.3912, 0.1574, -0.9068),
					Along = Vector3.new(-0.526, -0.8468, 0.07988),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(3.2, -3.39, 2.884),
					Out = Vector3.new(-0.297, 0.4682, -0.8322),
					Along = Vector3.new(-0.4615, -0.8334, -0.3042),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(1.752, -4.67, 1.865),
					Out = Vector3.new(0.5354, 0.7578, -0.3729),
					Along = Vector3.new(0.6085, -0.03992, 0.7926),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(2.334, -8.371, 6.749),
					Out = Vector3.new(0.9312, 0.3247, 0.1658),
					Along = Vector3.new(0.06255, -0.5902, 0.8048),
				},
			},
		},
		{
			Width = 1.40,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-8.044, 4.474, -3.371),
					Out = Vector3.new(-0.09976, 0.7571, -0.6457),
					Along = Vector3.new(-0.6392, -0.5461, -0.5416),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-8.463, 4.116, -3.726),
					Out = Vector3.new(-0.09976, 0.7571, -0.6457),
					Along = Vector3.new(-0.3561, -0.6331, -0.6874),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-8.2, 2.747, -5.36),
					Out = Vector3.new(-0.3853, 0.6738, -0.6306),
					Along = Vector3.new(-0.6123, -0.6979, -0.3717),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-12.03, -0.5281, -4.122),
					Out = Vector3.new(-0.6367, 0.5307, -0.5595),
					Along = Vector3.new(-0.7507, -0.5926, 0.2921),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-12.21, -1.389, -3.506),
					Out = Vector3.new(-0.9266, -0.1455, -0.3469),
					Along = Vector3.new(-0.1867, -0.6226, 0.7599),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-12.7, -2.006, -1.598),
					Out = Vector3.new(-0.98, -0.1458, -0.1358),
					Along = Vector3.new(-0.07729, -0.3494, 0.9338),
				},
			},
		},
		{
			Width = 1.10,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-1.685, 1.035, 8.383),
					Out = Vector3.new(0.04277, 0.8646, 0.5006),
					Along = Vector3.new(0.5554, -0.437, 0.7075),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-0.3276, -0.1065, 10.07),
					Out = Vector3.new(0.01855, 0.7375, 0.6752),
					Along = Vector3.new(0.4997, -0.5917, 0.6326),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(0.8188, -2.216, 11.57),
					Out = Vector3.new(-0.006542, 0.5755, 0.8178),
					Along = Vector3.new(0.1129, -0.8122, 0.5724),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(0.55, -2.827, 11.99),
					Out = Vector3.new(0.2819, 0.5792, 0.7649),
					Along = Vector3.new(0.5277, -0.7594, 0.3806),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(3.561, -4.547, 10.88),
					Out = Vector3.new(0.5461, 0.5332, 0.6463),
					Along = Vector3.new(0.8251, -0.476, -0.3044),
				},
			},
		},
		{
			Width = 0.97,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(7.445, 4.66, -1.129),
					Out = Vector3.new(0.2671, 0.9633, -0.0246),
					Along = Vector3.new(0.3025, -0.05954, 0.9513),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(8.038, 4.535, 0.4167),
					Out = Vector3.new(0.2671, 0.9633, -0.0246),
					Along = Vector3.new(0.6548, -0.1626, 0.7381),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(10.12, 3.981, 1.686),
					Out = Vector3.new(0.2167, 0.9272, 0.3054),
					Along = Vector3.new(0.199, -0.3482, 0.916),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(7.85, 1.414, 5.333),
					Out = Vector3.new(0.2409, 0.4176, 0.8761),
					Along = Vector3.new(-0.2913, -0.83, 0.4756),
				},
			},
		},
		{
			Width = 0.83,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-5.721, 4.912, -2.808),
					Out = Vector3.new(-0.06624, 0.9978, -0.009117),
					Along = Vector3.new(-0.1425, 0, 0.9898),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-6.472, 4.896, 2.416),
					Out = Vector3.new(-0.1143, 0.9133, 0.391),
					Along = Vector3.new(-0.1053, -0.4024, 0.9094),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-6.719, 1.938, 4.895),
					Out = Vector3.new(-0.01148, 0.2884, 0.9575),
					Along = Vector3.new(-0.2667, -0.9237, 0.275),
				},
			},
		},
		{
			Width = 0.71,
			IsEdge = true,
			Points = {
				{
					Bone = "UpperArmL",
					Offset = Vector3.new(1.338, -0.6231, -2.709),
					Out = Vector3.new(0.08344, -0.1181, -0.9895),
					Along = Vector3.new(0.05621, -0.9908, 0.1229),
				},
				{
					Bone = "UpperArmL",
					Offset = Vector3.new(1.598, -5.426, -2.318),
					Out = Vector3.new(-0.04207, 0.05928, -0.9973),
					Along = Vector3.new(0.282, -0.957, -0.06883),
				},
				{
					Bone = "UpperArmL",
					Offset = Vector3.new(3.358, -8.663, -2.584),
					Out = Vector3.new(-0.04207, 0.05928, -0.9973),
					Along = Vector3.new(0.4764, -0.8763, -0.07225),
				},
			},
		},
		{
			Width = 0.61,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(7.627, 5.643, -2.293),
					Out = Vector3.new(0.06421, 0.7617, -0.6447),
					Along = Vector3.new(-0.03847, -0.6437, -0.7643),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(7.453, 2.575, -5.902),
					Out = Vector3.new(0.005328, 0.3352, -0.9421),
					Along = Vector3.new(-0.03854, -0.9413, -0.3352),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(7.23, -1.212, -5.466),
					Out = Vector3.new(0.007169, -0.167, -0.9859),
					Along = Vector3.new(0.03375, -0.9853, 0.1671),
				},
			},
		},
		{
			Width = 0.53,
			IsEdge = true,
			Points = {
				{
					Bone = "Spine",
					Offset = Vector3.new(-4.28, 5.203, -4.709),
					Out = Vector3.new(0.04247, 0.9903, 0.1321),
					Along = Vector3.new(-0.01267, -0.1317, 0.9912),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(-4.633, 4.171, -1.111),
					Out = Vector3.new(-0.08912, 0.9816, 0.1688),
					Along = Vector3.new(-0.2075, -0.184, 0.9608),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-5.781, 0.06195, 4.038),
					Out = Vector3.new(0.263, 0.9448, -0.1954),
					Along = Vector3.new(0.2467, 0.13, 0.9604),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-4.115, -0.9942, 5.116),
					Out = Vector3.new(0.5101, 0.8574, 0.06818),
					Along = Vector3.new(0.7987, -0.5016, 0.3323),
				},
			},
		},
		{
			Width = 0.52,
			IsEdge = false,
			Points = {
				{
					Bone = "Waist",
					Offset = Vector3.new(3.355, 4.638, -0.4656),
					Out = Vector3.new(0.00145, 1, 0.003812),
					Along = Vector3.new(-0.07813, -0.003702, 0.9969),
				},
				{
					Bone = "Waist",
					Offset = Vector3.new(2.873, 4.631, 4.927),
					Out = Vector3.new(-0.02255, 0.8546, 0.5187),
					Along = Vector3.new(-0.4114, -0.4808, 0.7743),
				},
				{
					Bone = "Waist",
					Offset = Vector3.new(1.545, 0.6404, 6.933),
					Out = Vector3.new(-0.05774, 0.3371, 0.9397),
					Along = Vector3.new(-0.1471, -0.9339, 0.326),
				},
				{
					Bone = "Waist",
					Offset = Vector3.new(1.511, -1.07, 7.342),
					Out = Vector3.new(-0.06384, 0.2189, 0.9737),
					Along = Vector3.new(-0.0184, -0.9757, 0.2182),
				},
			},
		},
		{
			Width = 0.60,
			IsEdge = true,
			Points = {
				{
					Bone = "Spine",
					Offset = Vector3.new(0.09005, 4.97, -5.608),
					Out = Vector3.new(0.1326, 0.9856, 0.1048),
					Along = Vector3.new(0.1441, -0.1238, 0.9818),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(0.72, 4.357, -0.448),
					Out = Vector3.new(0.03059, 0.9985, 0.04637),
					Along = Vector3.new(0.01471, -0.04683, 0.9988),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(0.8608, 4.417, 5.766),
					Out = Vector3.new(0.0728, 0.9973, -0.01429),
					Along = Vector3.new(0.04387, 0.01111, 0.999),
				},
			},
		},
		{
			Width = 0.58,
			IsEdge = false,
			Points = {
				{
					Bone = "Waist",
					Offset = Vector3.new(-4.053, 4.621, 0.1215),
					Out = Vector3.new(-0.004389, 0.9999, -0.01021),
					Along = Vector3.new(-0.1163, 0.009612, 0.9932),
				},
				{
					Bone = "Waist",
					Offset = Vector3.new(-4.481, 4.635, 3.909),
					Out = Vector3.new(-0.2479, 0.8416, 0.4798),
					Along = Vector3.new(0.0565, -0.4818, 0.8744),
				},
				{
					Bone = "Waist",
					Offset = Vector3.new(-4.994, -1.432, 6.211),
					Out = Vector3.new(-0.3578, 0.145, 0.9225),
					Along = Vector3.new(-0.02333, -0.989, 0.1464),
				},
			},
		},
		{
			Width = 0.52,
			IsEdge = true,
			Points = {
				{
					Bone = "Head",
					Offset = Vector3.new(0.8865, 4.875, -2.054),
					Out = Vector3.new(-0.007626, 0.7537, -0.6572),
					Along = Vector3.new(-0.004156, 0.6572, 0.7538),
				},
				{
					Bone = "Head",
					Offset = Vector3.new(0.8811, 6.757, 0.3176),
					Out = Vector3.new(0.02885, 0.9881, -0.1513),
					Along = Vector3.new(-0.01556, 0.1517, 0.9883),
				},
				{
					Bone = "Head",
					Offset = Vector3.new(0.9135, 5.693, 3.385),
					Out = Vector3.new(0.0552, 0.9416, 0.3322),
					Along = Vector3.new(-0.02301, -0.3313, 0.9433),
				},
			},
		},
	},
	Arm = {
		{
			Width = 3.32,
			IsEdge = true,
			Points = {
				{
					Bone = "HandL",
					Offset = Vector3.new(2.122, 0.3231, 5.096),
					Out = Vector3.new(-0.2488, 0.928, 0.2774),
					Along = Vector3.new(0.1837, 0.3263, -0.9272),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(0.8454, -9.288, 6.068),
					Out = Vector3.new(0.363, -0.3235, -0.8738),
					Along = Vector3.new(-0.875, 0.2041, -0.4389),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-3.125, -8.309, 4.646),
					Out = Vector3.new(-0.1772, -0.7776, -0.6032),
					Along = Vector3.new(-0.8351, 0.4431, -0.3258),
				},
			},
		},
		{
			Width = 3.23,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-2.443, -8.461, 6.205),
					Out = Vector3.new(0.9513, -0.278, 0.1329),
					Along = Vector3.new(0.08201, -0.1873, -0.9788),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-2.392, -8.578, 5.595),
					Out = Vector3.new(0.9513, -0.278, 0.1329),
					Along = Vector3.new(0.1727, 0.124, -0.9771),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-1.761, -7.287, 3.751),
					Out = Vector3.new(0.9916, -0.125, -0.03444),
					Along = Vector3.new(0.05846, 0.668, -0.7419),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-2.929, -3.974, 0.597),
					Out = Vector3.new(-0.09321, -0.9467, -0.3083),
					Along = Vector3.new(-0.9233, 0.1981, -0.329),
				},
			},
		},
		{
			Width = 2.26,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmL",
					Offset = Vector3.new(4.198, -5.188, 8.25),
					Out = Vector3.new(0.9911, -0.09596, 0.09178),
					Along = Vector3.new(0.1207, 0.3614, -0.9246),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(4.604, -3.009, 3.066),
					Out = Vector3.new(0.9903, 0.02192, -0.1374),
					Along = Vector3.new(-0.1345, 0.4028, -0.9054),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(3.643, -1.792, 0.4097),
					Out = Vector3.new(0.7773, 0.3127, -0.546),
					Along = Vector3.new(-0.6266, 0.3066, -0.7164),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(0.678, -2.572, -0.968),
					Out = Vector3.new(0.2661, 0.5076, -0.8195),
					Along = Vector3.new(-0.9064, -0.1576, -0.3918),
				},
			},
		},
		{
			Width = 2.05,
			IsEdge = true,
			Points = {
				{
					Bone = "HandL",
					Offset = Vector3.new(-4.141, 0.08117, 5.341),
					Out = Vector3.new(0.05356, 0.482, 0.8746),
					Along = Vector3.new(0.9903, -0.1378, 0.01525),
				},
				{
					Bone = "HandL",
					Offset = Vector3.new(-3.163, -0.05726, 5.344),
					Out = Vector3.new(0.1296, 0.7638, 0.6324),
					Along = Vector3.new(0.6669, 0.4048, -0.6257),
				},
				{
					Bone = "HandL",
					Offset = Vector3.new(-2.358, 1.458, 1.392),
					Out = Vector3.new(-0.1945, 0.8494, -0.4905),
					Along = Vector3.new(0.2677, -0.4351, -0.8597),
				},
			},
		},
		{
			Width = 1.67,
			IsEdge = true,
			Points = {
				{
					Bone = "FingerAL",
					Offset = Vector3.new(0.2843, 0.3498, 4.194),
					Out = Vector3.new(-0.9714, 0.06222, 0.2292),
					Along = Vector3.new(-0.2095, 0.2306, -0.9502),
				},
				{
					Bone = "FingerAL",
					Offset = Vector3.new(-0.7719, 0.5089, 1.08),
					Out = Vector3.new(-0.7861, -0.306, 0.537),
					Along = Vector3.new(-0.4365, -0.3405, -0.8328),
				},
				{
					Bone = "HandL",
					Offset = Vector3.new(1.198, -2.693, 3.732),
					Out = Vector3.new(-0.6999, -0.7088, 0.08811),
					Along = Vector3.new(0.2327, -0.343, -0.9101),
				},
			},
		},
		{
			Width = 1.28,
			IsEdge = true,
			Points = {
				{
					Bone = "FingerBL",
					Offset = Vector3.new(-0.7187, 0.1396, 1.413),
					Out = Vector3.new(-0.7101, -0.6397, 0.2941),
					Along = Vector3.new(-0.2211, -0.194, -0.9557),
				},
				{
					Bone = "HandL",
					Offset = Vector3.new(-1.66, -2.763, 4.205),
					Out = Vector3.new(-0.8078, -0.5808, 0.1001),
					Along = Vector3.new(0.08723, -0.2857, -0.9544),
				},
				{
					Bone = "HandL",
					Offset = Vector3.new(-1.116, -2.392, 1.902),
					Out = Vector3.new(-0.4221, -0.8179, -0.3909),
					Along = Vector3.new(0.4194, 0.2061, -0.8841),
				},
			},
		},
	},
})
