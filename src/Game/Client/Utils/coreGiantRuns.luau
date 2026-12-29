-- Where lava runs down the crystal giant's stone, from the top of each run to the edge it hangs from: written by Assets/effects/core/giantfx/
-- runs.py, walked down his own mesh as he stands while it pours. Offset and Out (the way out of the stone) and Along (the way it runs) are in the bone's frame.
return table.freeze({
	Body = {
		{
			Width = 3.76,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-3.273, 4.665, 1.073),
					Out = Vector3.new(0.8212, 0.5549, 0.1333),
					Along = Vector3.new(0.3454, -0.6692, 0.658),
				},
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-1.46, 1.151, 4.527),
					Out = Vector3.new(0.8212, 0.5549, 0.1333),
					Along = Vector3.new(0.4466, -0.7702, 0.4554),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-7.138, 8.589, 4.749),
					Out = Vector3.new(0.5907, 0.8023, 0.08524),
					Along = Vector3.new(0.2985, -0.3154, 0.9008),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-6.979, 8.446, 6.347),
					Out = Vector3.new(0.1928, 0.9781, 0.07788),
					Along = Vector3.new(0.5182, -0.1688, 0.8385),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(-5.539, 8.116, 6.929),
					Out = Vector3.new(0.1928, 0.9781, 0.07788),
					Along = Vector3.new(0.9069, -0.2079, 0.3665),
				},
			},
		},
		{
			Width = 3.13,
			IsEdge = true,
			Points = {
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-6.3, -3.847, -1.019),
					Out = Vector3.new(-0.8101, 0.5862, 0.001914),
					Along = Vector3.new(-0.3896, -0.5409, 0.7454),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-1.799, 2.58, 1.795),
					Out = Vector3.new(-0.6049, 0.7099, 0.3606),
					Along = Vector3.new(-0.6507, -0.7018, 0.29),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-3.919, -0.5457, 2.663),
					Out = Vector3.new(-0.6157, 0.568, 0.5461),
					Along = Vector3.new(-0.3917, -0.822, 0.4134),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-3.901, -2.831, 4.812),
					Out = Vector3.new(-0.7928, 0.1362, 0.594),
					Along = Vector3.new(0.2347, -0.8312, 0.5039),
				},
			},
		},
		{
			Width = 2.32,
			IsEdge = true,
			Points = {
				{
					Bone = "Chest",
					Offset = Vector3.new(9.423, 8.456, 0.8563),
					Out = Vector3.new(-0.0955, 0.9921, -0.08136),
					Along = Vector3.new(-0.2997, 0.04934, 0.9528),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(7.904, 8.678, 5.348),
					Out = Vector3.new(-0.0955, 0.9921, -0.08136),
					Along = Vector3.new(-0.7247, -0.01321, 0.6889),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(6.526, 8.565, 5.799),
					Out = Vector3.new(-0.3097, 0.8923, 0.3285),
					Along = Vector3.new(-0.8235, -0.4244, 0.3762),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(5.05, 6.082, 6.781),
					Out = Vector3.new(-0.1091, 0.4338, 0.8945),
					Along = Vector3.new(-0.227, -0.8868, 0.4024),
				},
			},
		},
		{
			Width = 2.16,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-0.8776, 3.382, 0.7173),
					Out = Vector3.new(-0.07388, 0.8166, 0.5725),
					Along = Vector3.new(0.4456, -0.4866, 0.7515),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(1.15, 1.168, 4.137),
					Out = Vector3.new(-0.07388, 0.8166, 0.5725),
					Along = Vector3.new(0.4456, -0.4866, 0.7515),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(2.938, -1.301, 7.589),
					Out = Vector3.new(0.2225, 0.5408, 0.8112),
					Along = Vector3.new(-0.002167, -0.8317, 0.5551),
				},
			},
		},
		{
			Width = 1.63,
			IsEdge = true,
			Points = {
				{
					Bone = "Chest",
					Offset = Vector3.new(4.812, 12.62, 2.239),
					Out = Vector3.new(-0.8132, 0.5672, 0.1301),
					Along = Vector3.new(-0.3551, -0.6608, 0.6612),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(3.691, 10.53, 4.308),
					Out = Vector3.new(-0.8132, 0.5672, 0.1301),
					Along = Vector3.new(-0.4657, -0.7684, 0.4388),
				},
				{
					Bone = "Chest",
					Offset = Vector3.new(3.108, 9.522, 4.682),
					Out = Vector3.new(-0.4712, 0.8656, 0.1698),
					Along = Vector3.new(-0.3977, -0.3803, 0.835),
				},
				{
					Bone = "Neck",
					Offset = Vector3.new(2.977, 1.619, 1.584),
					Out = Vector3.new(0.6089, 0.7925, 0.03331),
					Along = Vector3.new(0.1451, -0.1526, 0.9776),
				},
				{
					Bone = "Head",
					Offset = Vector3.new(3.62, -0.6775, 2.011),
					Out = Vector3.new(0.9991, -0.03699, 0.02286),
					Along = Vector3.new(-0.03477, -0.3653, 0.9303),
				},
			},
		},
		{
			Width = 1.40,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderR",
					Offset = Vector3.new(-7.898, -0.9132, -1.489),
					Out = Vector3.new(-0.6297, 0.1516, -0.762),
					Along = Vector3.new(-0.418, -0.8928, 0.1678),
				},
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-1.136, -6.533, -2.784),
					Out = Vector3.new(0.02804, 0.04375, -0.9986),
					Along = Vector3.new(-0.1981, -0.979, -0.04844),
				},
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-1.805, -7.819, -2.859),
					Out = Vector3.new(0.02804, 0.04375, -0.9986),
					Along = Vector3.new(-0.5094, -0.859, -0.05194),
				},
			},
		},
		{
			Width = 1.10,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(3.6, 6.21, -2.69),
					Out = Vector3.new(0.3789, 0.9249, 0.03031),
					Along = Vector3.new(0.3879, -0.1884, 0.9022),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(5.093, 5.485, 0.7839),
					Out = Vector3.new(0.3789, 0.9249, 0.03031),
					Along = Vector3.new(0.3879, -0.1884, 0.9022),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(6.502, 4.68, 3.765),
					Out = Vector3.new(0.3502, 0.7016, 0.6205),
					Along = Vector3.new(0.7689, -0.5937, 0.2373),
				},
			},
		},
		{
			Width = 0.97,
			IsEdge = true,
			Points = {
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(9.498, 1.75, -2.07),
					Out = Vector3.new(0.9967, 0.02851, -0.07658),
					Along = Vector3.new(0.06391, -0.856, 0.5129),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(9.789, -2.145, 0.2636),
					Out = Vector3.new(0.9967, 0.02851, -0.07658),
					Along = Vector3.new(0.07684, -0.646, 0.7594),
				},
				{
					Bone = "ShoulderL",
					Offset = Vector3.new(9.824, -2.373, 2.475),
					Out = Vector3.new(0.9499, -0.08116, 0.3019),
					Along = Vector3.new(-0.3122, -0.196, 0.9295),
				},
			},
		},
		{
			Width = 0.83,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-3.702, -2.121, 7.511),
					Out = Vector3.new(-0.06353, 0.818, 0.5717),
					Along = Vector3.new(0.4534, -0.4866, 0.7467),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-2.274, -3.654, 9.863),
					Out = Vector3.new(-0.06352, 0.818, 0.5717),
					Along = Vector3.new(0.6954, -0.3746, 0.6133),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(0.8545, -3.776, 10.25),
					Out = Vector3.new(0.239, 0.5234, 0.818),
					Along = Vector3.new(0.9633, -0.2339, -0.1318),
				},
			},
		},
		{
			Width = 0.71,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmR",
					Offset = Vector3.new(2.006, 0.3551, 4.926),
					Out = Vector3.new(0.02381, 0.8588, 0.5118),
					Along = Vector3.new(-0.6312, -0.3842, 0.6739),
				},
				{
					Bone = "ForearmR",
					Offset = Vector3.new(-1.81, -2.126, 8.916),
					Out = Vector3.new(-0.2934, 0.5774, 0.7619),
					Along = Vector3.new(-0.5422, -0.7569, 0.3649),
				},
			},
		},
		{
			Width = 0.61,
			IsEdge = true,
			Points = {
				{
					Bone = "Spine",
					Offset = Vector3.new(-4.841, 3.866, 3.96),
					Out = Vector3.new(-0.6893, 0.5261, 0.4982),
					Along = Vector3.new(-0.2247, -0.8089, 0.5434),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(-5.243, 2.483, 4.865),
					Out = Vector3.new(-0.6893, 0.5261, 0.4982),
					Along = Vector3.new(-0.4654, -0.8484, 0.2522),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(-6.276, 1.568, 4.368),
					Out = Vector3.new(-0.9168, 0.3776, 0.1304),
					Along = Vector3.new(-0.3988, -0.8837, -0.2452),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(-6.557, -0.9754, 3.84),
					Out = Vector3.new(-0.9526, 0.1501, -0.2647),
					Along = Vector3.new(-0.1039, -0.9781, -0.1804),
				},
			},
		},
		{
			Width = 0.53,
			IsEdge = true,
			Points = {
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-4.072, -1.326, 0.3996),
					Out = Vector3.new(-0.8227, 0.5685, 0),
					Along = Vector3.new(-0.3821, -0.553, 0.7404),
				},
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-5.142, -2.875, 2.473),
					Out = Vector3.new(-0.8227, 0.5685, 0),
					Along = Vector3.new(-0.4714, -0.6823, 0.5588),
				},
				{
					Bone = "UpperArmR",
					Offset = Vector3.new(-6.487, -4.821, 2.7),
					Out = Vector3.new(-0.8227, 0.5685, 0),
					Along = Vector3.new(-0.5677, -0.8216, 0.05193),
				},
			},
		},
		{
			Width = 0.52,
			IsEdge = true,
			Points = {
				{
					Bone = "Head",
					Offset = Vector3.new(-3.064, 2.479, -0.3855),
					Out = Vector3.new(-0.9835, 0.1801, 0.01893),
					Along = Vector3.new(-0.0864, -0.5586, 0.8249),
				},
				{
					Bone = "Head",
					Offset = Vector3.new(-3.48, -0.4907, 3.861),
					Out = Vector3.new(-0.9981, -0.02395, 0.05687),
					Along = Vector3.new(0.05928, -0.6307, 0.7738),
				},
			},
		},
		{
			Width = 0.60,
			IsEdge = true,
			Points = {
				{
					Bone = "Spine",
					Offset = Vector3.new(-7.388, 4.432, -2.703),
					Out = Vector3.new(-0.9848, 0.1597, -0.06886),
					Along = Vector3.new(-0.1739, -0.9025, 0.394),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(-8.175, 0.347, -0.9106),
					Out = Vector3.new(-0.9848, 0.1597, -0.06886),
					Along = Vector3.new(-0.1645, -0.7273, 0.6663),
				},
				{
					Bone = "Spine",
					Offset = Vector3.new(-8.403, 0.3471, 2.343),
					Out = Vector3.new(-0.9848, 0.1597, -0.06886),
					Along = Vector3.new(-0.06982, 0, 0.9976),
				},
			},
		},
		{
			Width = 0.58,
			IsEdge = false,
			Points = {
				{
					Bone = "Waist",
					Offset = Vector3.new(0.937, 6.267, 5.047),
					Out = Vector3.new(0, 0.2098, 0.9777),
					Along = Vector3.new(-0.0163, -0.9776, 0.2098),
				},
				{
					Bone = "Waist",
					Offset = Vector3.new(0.8742, 2.504, 5.855),
					Out = Vector3.new(0, 0.2098, 0.9777),
					Along = Vector3.new(-0.0163, -0.9776, 0.2098),
				},
				{
					Bone = "Waist",
					Offset = Vector3.new(0.8114, -1.258, 6.669),
					Out = Vector3.new(0, 0.2148, 0.9767),
					Along = Vector3.new(-0.01631, -0.9765, 0.2147),
				},
			},
		},
		{
			Width = 0.52,
			IsEdge = true,
			Points = {
				{
					Bone = "UpperArmL",
					Offset = Vector3.new(2.313, -3.877, -2.625),
					Out = Vector3.new(-0.06901, -0.03027, -0.9971),
					Along = Vector3.new(-0.0008371, -0.9996, 0.03036),
				},
				{
					Bone = "UpperArmL",
					Offset = Vector3.new(2.31, -7.375, -2.518),
					Out = Vector3.new(-0.06901, -0.03027, -0.9971),
					Along = Vector3.new(-0.3269, -0.9437, 0.05125),
				},
				{
					Bone = "UpperArmL",
					Offset = Vector3.new(1.256, -7.977, -2.427),
					Out = Vector3.new(-0.06901, -0.03027, -0.9971),
					Along = Vector3.new(-0.8661, -0.4942, 0.07497),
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
					Offset = Vector3.new(2.172, 0.5898, 4.681),
					Out = Vector3.new(-0.1238, 0.8413, 0.5262),
					Along = Vector3.new(0.2553, 0.5394, -0.8024),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(2.048, -8.423, 6.277),
					Out = Vector3.new(0.9639, -0.2173, -0.154),
					Along = Vector3.new(-0.2176, -0.3093, -0.9257),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-3.858, -7.377, 3.978),
					Out = Vector3.new(0.07141, -0.7627, -0.6427),
					Along = Vector3.new(-0.9021, 0.2256, -0.3679),
				},
			},
		},
		{
			Width = 3.23,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmL",
					Offset = Vector3.new(1.939, -4.38, 9.736),
					Out = Vector3.new(0.4844, 0.1037, 0.8686),
					Along = Vector3.new(-0.8169, 0.4091, 0.4066),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(0.7872, -3.86, 10.3),
					Out = Vector3.new(0.2235, -0.286, 0.9318),
					Along = Vector3.new(-0.9344, 0.2092, 0.2884),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-2.312, -3.918, 9.93),
					Out = Vector3.new(-0.08737, -0.6116, 0.7864),
					Along = Vector3.new(-0.9496, -0.1875, -0.2513),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-4.545, -5.693, 8.301),
					Out = Vector3.new(-0.08737, -0.6116, 0.7864),
					Along = Vector3.new(-0.655, -0.5594, -0.5078),
				},
			},
		},
		{
			Width = 2.26,
			IsEdge = true,
			Points = {
				{
					Bone = "ForearmL",
					Offset = Vector3.new(2.874, -6.469, 3.649),
					Out = Vector3.new(0.07141, -0.7627, -0.6427),
					Along = Vector3.new(-0.9105, 0.2133, -0.3542),
				},
				{
					Bone = "ForearmL",
					Offset = Vector3.new(-3.217, -4.993, 1.221),
					Out = Vector3.new(0.07141, -0.7627, -0.6427),
					Along = Vector3.new(-0.8311, 0.3109, -0.4611),
				},
			},
		},
		{
			Width = 2.05,
			IsEdge = true,
			Points = {
				{
					Bone = "FingerBL",
					Offset = Vector3.new(0.464, -1.333, 2.789),
					Out = Vector3.new(0.4873, -0.8717, -0.05172),
					Along = Vector3.new(0.294, 0.2196, -0.9302),
				},
				{
					Bone = "FingerAL",
					Offset = Vector3.new(-1.346, -1.454, -0.6115),
					Out = Vector3.new(-0.02624, -0.9954, 0.09301),
					Along = Vector3.new(0.5925, -0.09046, -0.8004),
				},
				{
					Bone = "FingerAL",
					Offset = Vector3.new(0.8903, -1.455, -1.18),
					Out = Vector3.new(0.0184, -0.9972, 0.07358),
					Along = Vector3.new(0.9702, 0, -0.2425),
				},
			},
		},
		{
			Width = 1.67,
			IsEdge = true,
			Points = {
				{
					Bone = "FingerCL",
					Offset = Vector3.new(0.01841, -1.786, 4.369),
					Out = Vector3.new(0.6044, -0.4898, 0.6282),
					Along = Vector3.new(0.512, -0.3653, -0.7775),
				},
				{
					Bone = "FingerCL",
					Offset = Vector3.new(0.3384, -2.047, 3.846),
					Out = Vector3.new(0.8147, -0.3181, 0.4847),
					Along = Vector3.new(0.5045, -0.02331, -0.8631),
				},
				{
					Bone = "FingerCL",
					Offset = Vector3.new(0.9605, -1.058, 2.263),
					Out = Vector3.new(0.9678, -0.05786, 0.2449),
					Along = Vector3.new(0.25, 0.3349, -0.9084),
				},
				{
					Bone = "FingerCL",
					Offset = Vector3.new(1.511, -0.4965, -0.7067),
					Out = Vector3.new(0.9812, 0.0009858, 0.1928),
					Along = Vector3.new(0.1885, 0.2079, -0.9598),
				},
			},
		},
		{
			Width = 1.28,
			IsEdge = true,
			Points = {
				{
					Bone = "FingerBL",
					Offset = Vector3.new(-0.3968, -1.272, 5.123),
					Out = Vector3.new(0.01675, 0.5707, 0.8209),
					Along = Vector3.new(0.3625, 0.7617, -0.537),
				},
				{
					Bone = "FingerBL",
					Offset = Vector3.new(1.106, 0.8215, 3.153),
					Out = Vector3.new(0.3112, 0.4989, 0.8088),
					Along = Vector3.new(0.9493, -0.1235, -0.289),
				},
			},
		},
	},
})
