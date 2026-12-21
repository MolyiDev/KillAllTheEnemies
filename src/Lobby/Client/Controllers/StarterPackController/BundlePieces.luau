--!strict
-- The bundles' pictures in pieces, by offer Name, as Pieces is the Starter Pack's: back to front, each one's cells in its
-- own atlas and where they lie in the picture. Written by Assets/ui/rendered/bundles/layers.py: never by hand.
local Pieces = require(script.Parent.Pieces)

local BundlePieces: { [string]: { Pieces.TPiece } } = {
	MinotaurBundle = {
		{
			Name = "Burst",
			Face = {
				Offset = Vector2.new(0, 0),
				Size = Vector2.new(411, 420),
				Middle = Vector2.new(0.03027, -0.04102),
				Share = Vector2.new(0.80273, 0.82031),
			},
			Under = {
				Offset = Vector2.new(616, 0),
				Size = Vector2.new(255, 266),
				Middle = Vector2.new(0.03027, -0.03223),
				Share = Vector2.new(0.83008, 0.86523),
			},
			Flash = {
				Offset = Vector2.new(443, 423),
				Size = Vector2.new(164, 168),
				Middle = Vector2.new(0.03027, -0.04102),
				Share = Vector2.new(0.80273, 0.82031),
			},
		},
		{
			Name = "Horns",
			Face = {
				Offset = Vector2.new(0, 423),
				Size = Vector2.new(440, 194),
				Middle = Vector2.new(-0.00586, -0.17188),
				Share = Vector2.new(0.85938, 0.37891),
			},
			Under = {
				Offset = Vector2.new(437, 620),
				Size = Vector2.new(271, 130),
				Middle = Vector2.new(-0.00586, -0.16406),
				Share = Vector2.new(0.88281, 0.42188),
			},
			Flash = {
				Offset = Vector2.new(0, 770),
				Size = Vector2.new(176, 78),
				Middle = Vector2.new(-0.00586, -0.17188),
				Share = Vector2.new(0.85938, 0.37891),
			},
		},
		{
			Name = "Axe",
			Face = {
				Offset = Vector2.new(414, 0),
				Size = Vector2.new(199, 395),
				Middle = Vector2.new(0.03613, -0.00684),
				Share = Vector2.new(0.38867, 0.77148),
			},
			Under = {
				Offset = Vector2.new(874, 0),
				Size = Vector2.new(127, 251),
				Middle = Vector2.new(0.03613, 0.00195),
				Share = Vector2.new(0.41211, 0.81641),
			},
			Flash = {
				Offset = Vector2.new(610, 423),
				Size = Vector2.new(80, 158),
				Middle = Vector2.new(0.03613, -0.00684),
				Share = Vector2.new(0.38867, 0.77148),
			},
		},
		{
			Name = "Belt",
			Face = {
				Offset = Vector2.new(0, 620),
				Size = Vector2.new(434, 147),
				Middle = Vector2.new(-0.00391, 0.22949),
				Share = Vector2.new(0.84766, 0.28711),
			},
			Under = {
				Offset = Vector2.new(711, 620),
				Size = Vector2.new(268, 101),
				Middle = Vector2.new(-0.00488, 0.2373),
				Share = Vector2.new(0.87305, 0.33008),
			},
			Flash = {
				Offset = Vector2.new(372, 770),
				Size = Vector2.new(174, 59),
				Middle = Vector2.new(-0.00391, 0.22949),
				Share = Vector2.new(0.84766, 0.28711),
			},
		},
		{
			Name = "GemA",
			Face = {
				Offset = Vector2.new(683, 770),
				Size = Vector2.new(70, 53),
				Middle = Vector2.new(0.28516, 0.38379),
				Share = Vector2.new(0.13672, 0.10352),
			},
			Under = {
				Offset = Vector2.new(756, 770),
				Size = Vector2.new(50, 45),
				Middle = Vector2.new(0.28418, 0.39355),
				Share = Vector2.new(0.16211, 0.14648),
			},
			Flash = {
				Offset = Vector2.new(890, 770),
				Size = Vector2.new(28, 21),
				Middle = Vector2.new(0.28516, 0.38379),
				Share = Vector2.new(0.13672, 0.10352),
			},
		},
		{
			Name = "GemB",
			Face = {
				Offset = Vector2.new(280, 770),
				Size = Vector2.new(89, 68),
				Middle = Vector2.new(-0.14746, 0.37695),
				Share = Vector2.new(0.17383, 0.13281),
			},
			Under = {
				Offset = Vector2.new(619, 770),
				Size = Vector2.new(61, 54),
				Middle = Vector2.new(-0.14844, 0.38672),
				Share = Vector2.new(0.19922, 0.17578),
			},
			Flash = {
				Offset = Vector2.new(851, 770),
				Size = Vector2.new(36, 27),
				Middle = Vector2.new(-0.14746, 0.37695),
				Share = Vector2.new(0.17383, 0.13281),
			},
		},
		{
			Name = "GemC",
			Face = {
				Offset = Vector2.new(179, 770),
				Size = Vector2.new(98, 74),
				Middle = Vector2.new(0.11328, 0.37891),
				Share = Vector2.new(0.19141, 0.14453),
			},
			Under = {
				Offset = Vector2.new(549, 770),
				Size = Vector2.new(67, 58),
				Middle = Vector2.new(0.11328, 0.38867),
				Share = Vector2.new(0.21875, 0.1875),
			},
			Flash = {
				Offset = Vector2.new(809, 770),
				Size = Vector2.new(39, 30),
				Middle = Vector2.new(0.11328, 0.37891),
				Share = Vector2.new(0.19141, 0.14453),
			},
		},
	},
	LichBundle = {
		{
			Name = "Burst",
			Face = {
				Offset = Vector2.new(201, 0),
				Size = Vector2.new(390, 398),
				Middle = Vector2.new(0.00977, -0.0625),
				Share = Vector2.new(0.76172, 0.77734),
			},
			Under = {
				Offset = Vector2.new(723, 0),
				Size = Vector2.new(242, 253),
				Middle = Vector2.new(0.00879, -0.05371),
				Share = Vector2.new(0.78711, 0.82227),
			},
			Flash = {
				Offset = Vector2.new(557, 444),
				Size = Vector2.new(156, 159),
				Middle = Vector2.new(0.00977, -0.0625),
				Share = Vector2.new(0.76172, 0.77734),
			},
		},
		{
			Name = "Crown",
			Face = {
				Offset = Vector2.new(0, 444),
				Size = Vector2.new(221, 247),
				Middle = Vector2.new(-0.12012, -0.12988),
				Share = Vector2.new(0.43164, 0.48242),
			},
			Under = {
				Offset = Vector2.new(414, 444),
				Size = Vector2.new(140, 162),
				Middle = Vector2.new(-0.12012, -0.12109),
				Share = Vector2.new(0.45508, 0.52734),
			},
			Flash = {
				Offset = Vector2.new(789, 444),
				Size = Vector2.new(88, 99),
				Middle = Vector2.new(-0.12012, -0.12988),
				Share = Vector2.new(0.43164, 0.48242),
			},
		},
		{
			Name = "Staff",
			Face = {
				Offset = Vector2.new(0, 0),
				Size = Vector2.new(198, 441),
				Middle = Vector2.new(0.19141, 0.02051),
				Share = Vector2.new(0.38672, 0.86133),
			},
			Under = {
				Offset = Vector2.new(594, 0),
				Size = Vector2.new(126, 278),
				Middle = Vector2.new(0.19141, 0.03027),
				Share = Vector2.new(0.41016, 0.9043),
			},
			Flash = {
				Offset = Vector2.new(332, 444),
				Size = Vector2.new(79, 176),
				Middle = Vector2.new(0.19141, 0.02051),
				Share = Vector2.new(0.38672, 0.86133),
			},
		},
		{
			Name = "Phylactery",
			Face = {
				Offset = Vector2.new(224, 444),
				Size = Vector2.new(105, 221),
				Middle = Vector2.new(-0.29004, 0.19238),
				Share = Vector2.new(0.20508, 0.43164),
			},
			Under = {
				Offset = Vector2.new(716, 444),
				Size = Vector2.new(70, 146),
				Middle = Vector2.new(-0.29004, 0.20117),
				Share = Vector2.new(0.22852, 0.47656),
			},
			Flash = {
				Offset = Vector2.new(880, 444),
				Size = Vector2.new(42, 88),
				Middle = Vector2.new(-0.29004, 0.19238),
				Share = Vector2.new(0.20508, 0.43164),
			},
		},
		{
			Name = "GemA",
			Face = {
				Offset = Vector2.new(0, 694),
				Size = Vector2.new(97, 73),
				Middle = Vector2.new(-0.06152, 0.30566),
				Share = Vector2.new(0.18945, 0.14258),
			},
			Under = {
				Offset = Vector2.new(184, 694),
				Size = Vector2.new(67, 57),
				Middle = Vector2.new(-0.06152, 0.31543),
				Share = Vector2.new(0.2168, 0.18555),
			},
			Flash = {
				Offset = Vector2.new(313, 694),
				Size = Vector2.new(39, 29),
				Middle = Vector2.new(-0.06152, 0.30566),
				Share = Vector2.new(0.18945, 0.14258),
			},
		},
		{
			Name = "GemB",
			Face = {
				Offset = Vector2.new(100, 694),
				Size = Vector2.new(81, 62),
				Middle = Vector2.new(0.25488, 0.32422),
				Share = Vector2.new(0.1582, 0.12109),
			},
			Under = {
				Offset = Vector2.new(254, 694),
				Size = Vector2.new(56, 50),
				Middle = Vector2.new(0.25488, 0.33398),
				Share = Vector2.new(0.18164, 0.16406),
			},
			Flash = {
				Offset = Vector2.new(355, 694),
				Size = Vector2.new(32, 25),
				Middle = Vector2.new(0.25488, 0.32422),
				Share = Vector2.new(0.1582, 0.12109),
			},
		},
	},
	GargoyleBundle = {
		{
			Name = "Burst",
			Face = {
				Offset = Vector2.new(0, 0),
				Size = Vector2.new(452, 462),
				Middle = Vector2.new(0, 0),
				Share = Vector2.new(0.88281, 0.90234),
			},
			Under = {
				Offset = Vector2.new(0, 465),
				Size = Vector2.new(280, 291),
				Middle = Vector2.new(0, 0.00879),
				Share = Vector2.new(0.91016, 0.94727),
			},
			Flash = {
				Offset = Vector2.new(486, 465),
				Size = Vector2.new(181, 185),
				Middle = Vector2.new(0, 0),
				Share = Vector2.new(0.88281, 0.90234),
			},
		},
		{
			Name = "Statue",
			Face = {
				Offset = Vector2.new(455, 0),
				Size = Vector2.new(321, 411),
				Middle = Vector2.new(-0.02051, -0.01465),
				Share = Vector2.new(0.62695, 0.80273),
			},
			Under = {
				Offset = Vector2.new(283, 465),
				Size = Vector2.new(200, 260),
				Middle = Vector2.new(-0.02148, -0.00684),
				Share = Vector2.new(0.65234, 0.8457),
			},
			Flash = {
				Offset = Vector2.new(670, 465),
				Size = Vector2.new(128, 164),
				Middle = Vector2.new(-0.02051, -0.01465),
				Share = Vector2.new(0.62695, 0.80273),
			},
		},
		{
			Name = "Boulder",
			Face = {
				Offset = Vector2.new(801, 465),
				Size = Vector2.new(173, 162),
				Middle = Vector2.new(0.16504, 0.29688),
				Share = Vector2.new(0.33789, 0.31641),
			},
			Under = {
				Offset = Vector2.new(0, 759),
				Size = Vector2.new(112, 110),
				Middle = Vector2.new(0.16602, 0.30469),
				Share = Vector2.new(0.36328, 0.35938),
			},
			Flash = {
				Offset = Vector2.new(115, 759),
				Size = Vector2.new(69, 65),
				Middle = Vector2.new(0.16504, 0.29688),
				Share = Vector2.new(0.33789, 0.31641),
			},
		},
		{
			Name = "GemA",
			Face = {
				Offset = Vector2.new(187, 759),
				Size = Vector2.new(89, 65),
				Middle = Vector2.new(-0.19629, 0.34863),
				Share = Vector2.new(0.17383, 0.12695),
			},
			Under = {
				Offset = Vector2.new(279, 759),
				Size = Vector2.new(61, 52),
				Middle = Vector2.new(-0.19727, 0.3584),
				Share = Vector2.new(0.19922, 0.16992),
			},
			Flash = {
				Offset = Vector2.new(463, 759),
				Size = Vector2.new(36, 26),
				Middle = Vector2.new(-0.19629, 0.34863),
				Share = Vector2.new(0.17383, 0.12695),
			},
		},
		{
			Name = "GemB",
			Face = {
				Offset = Vector2.new(343, 759),
				Size = Vector2.new(66, 51),
				Middle = Vector2.new(-0.06641, 0.39941),
				Share = Vector2.new(0.12891, 0.09961),
			},
			Under = {
				Offset = Vector2.new(412, 759),
				Size = Vector2.new(48, 44),
				Middle = Vector2.new(-0.06641, 0.40918),
				Share = Vector2.new(0.15625, 0.14258),
			},
			Flash = {
				Offset = Vector2.new(502, 759),
				Size = Vector2.new(26, 20),
				Middle = Vector2.new(-0.06641, 0.39941),
				Share = Vector2.new(0.12891, 0.09961),
			},
		},
	},
	BogMonsterBundle = {
		{
			Name = "Burst",
			Face = {
				Offset = Vector2.new(0, 0),
				Size = Vector2.new(405, 413),
				Middle = Vector2.new(-0.0127, -0.04785),
				Share = Vector2.new(0.79102, 0.80664),
			},
			Under = {
				Offset = Vector2.new(408, 0),
				Size = Vector2.new(251, 262),
				Middle = Vector2.new(-0.0127, -0.03906),
				Share = Vector2.new(0.81836, 0.85156),
			},
			Flash = {
				Offset = Vector2.new(449, 416),
				Size = Vector2.new(162, 165),
				Middle = Vector2.new(-0.0127, -0.04785),
				Share = Vector2.new(0.79102, 0.80664),
			},
		},
		{
			Name = "Pod",
			Face = {
				Offset = Vector2.new(0, 416),
				Size = Vector2.new(164, 213),
				Middle = Vector2.new(0.25977, -0.11816),
				Share = Vector2.new(0.32031, 0.41602),
			},
			Under = {
				Offset = Vector2.new(798, 416),
				Size = Vector2.new(107, 142),
				Middle = Vector2.new(0.25977, -0.10938),
				Share = Vector2.new(0.34766, 0.46094),
			},
			Flash = {
				Offset = Vector2.new(296, 632),
				Size = Vector2.new(66, 85),
				Middle = Vector2.new(0.25977, -0.11816),
				Share = Vector2.new(0.32031, 0.41602),
			},
		},
		{
			Name = "Toad",
			Face = {
				Offset = Vector2.new(662, 0),
				Size = Vector2.new(288, 221),
				Middle = Vector2.new(-0.14258, -0.09668),
				Share = Vector2.new(0.5625, 0.43164),
			},
			Under = {
				Offset = Vector2.new(614, 416),
				Size = Vector2.new(181, 145),
				Middle = Vector2.new(-0.1416, -0.08789),
				Share = Vector2.new(0.58789, 0.47266),
			},
			Flash = {
				Offset = Vector2.new(178, 632),
				Size = Vector2.new(115, 88),
				Middle = Vector2.new(-0.14258, -0.09668),
				Share = Vector2.new(0.5625, 0.43164),
			},
		},
		{
			Name = "Launcher",
			Face = {
				Offset = Vector2.new(167, 416),
				Size = Vector2.new(279, 177),
				Middle = Vector2.new(0.0459, 0.24121),
				Share = Vector2.new(0.54492, 0.3457),
			},
			Under = {
				Offset = Vector2.new(0, 632),
				Size = Vector2.new(175, 119),
				Middle = Vector2.new(0.0459, 0.25),
				Share = Vector2.new(0.56836, 0.38672),
			},
			Flash = {
				Offset = Vector2.new(464, 632),
				Size = Vector2.new(112, 71),
				Middle = Vector2.new(0.0459, 0.24121),
				Share = Vector2.new(0.54492, 0.3457),
			},
		},
		{
			Name = "GemA",
			Face = {
				Offset = Vector2.new(365, 632),
				Size = Vector2.new(96, 72),
				Middle = Vector2.new(-0.29297, 0.32227),
				Share = Vector2.new(0.1875, 0.14062),
			},
			Under = {
				Offset = Vector2.new(579, 632),
				Size = Vector2.new(66, 56),
				Middle = Vector2.new(-0.29297, 0.33203),
				Share = Vector2.new(0.21484, 0.18359),
			},
			Flash = {
				Offset = Vector2.new(777, 632),
				Size = Vector2.new(38, 29),
				Middle = Vector2.new(-0.29297, 0.32227),
				Share = Vector2.new(0.1875, 0.14062),
			},
		},
		{
			Name = "GemB",
			Face = {
				Offset = Vector2.new(648, 632),
				Size = Vector2.new(72, 55),
				Middle = Vector2.new(-0.15625, 0.39746),
				Share = Vector2.new(0.14062, 0.10742),
			},
			Under = {
				Offset = Vector2.new(723, 632),
				Size = Vector2.new(51, 46),
				Middle = Vector2.new(-0.15527, 0.40723),
				Share = Vector2.new(0.16602, 0.15039),
			},
			Flash = {
				Offset = Vector2.new(818, 632),
				Size = Vector2.new(29, 22),
				Middle = Vector2.new(-0.15625, 0.39746),
				Share = Vector2.new(0.14062, 0.10742),
			},
		},
	},
	WitchBundle = {
		{
			Name = "Burst",
			Face = {
				Offset = Vector2.new(0, 0),
				Size = Vector2.new(399, 405),
				Middle = Vector2.new(0.02246, -0.05566),
				Share = Vector2.new(0.7793, 0.79102),
			},
			Under = {
				Offset = Vector2.new(751, 0),
				Size = Vector2.new(247, 257),
				Middle = Vector2.new(0.02148, -0.04688),
				Share = Vector2.new(0.80469, 0.83594),
			},
			Flash = {
				Offset = Vector2.new(731, 408),
				Size = Vector2.new(160, 162),
				Middle = Vector2.new(0.02246, -0.05566),
				Share = Vector2.new(0.7793, 0.79102),
			},
		},
		{
			Name = "Hat",
			Face = {
				Offset = Vector2.new(402, 0),
				Size = Vector2.new(346, 283),
				Middle = Vector2.new(-0.02148, -0.1416),
				Share = Vector2.new(0.67578, 0.55273),
			},
			Under = {
				Offset = Vector2.new(399, 408),
				Size = Vector2.new(215, 184),
				Middle = Vector2.new(-0.02148, -0.13281),
				Share = Vector2.new(0.69922, 0.59766),
			},
			Flash = {
				Offset = Vector2.new(325, 620),
				Size = Vector2.new(138, 113),
				Middle = Vector2.new(-0.02148, -0.1416),
				Share = Vector2.new(0.67578, 0.55273),
			},
		},
		{
			Name = "Broom",
			Face = {
				Offset = Vector2.new(0, 408),
				Size = Vector2.new(396, 209),
				Middle = Vector2.new(-0.02539, 0.0752),
				Share = Vector2.new(0.77344, 0.4082),
			},
			Under = {
				Offset = Vector2.new(0, 620),
				Size = Vector2.new(245, 138),
				Middle = Vector2.new(-0.02539, 0.08398),
				Share = Vector2.new(0.79688, 0.44922),
			},
			Flash = {
				Offset = Vector2.new(466, 620),
				Size = Vector2.new(158, 84),
				Middle = Vector2.new(-0.02539, 0.0752),
				Share = Vector2.new(0.77344, 0.4082),
			},
		},
		{
			Name = "GemA",
			Face = {
				Offset = Vector2.new(775, 620),
				Size = Vector2.new(80, 61),
				Middle = Vector2.new(-0.22656, 0.34082),
				Share = Vector2.new(0.15625, 0.11914),
			},
			Under = {
				Offset = Vector2.new(928, 620),
				Size = Vector2.new(56, 49),
				Middle = Vector2.new(-0.22559, 0.34961),
				Share = Vector2.new(0.18164, 0.16016),
			},
			Flash = {
				Offset = Vector2.new(42, 761),
				Size = Vector2.new(32, 24),
				Middle = Vector2.new(-0.22656, 0.34082),
				Share = Vector2.new(0.15625, 0.11914),
			},
		},
		{
			Name = "GemB",
			Face = {
				Offset = Vector2.new(627, 620),
				Size = Vector2.new(98, 74),
				Middle = Vector2.new(-0.07812, 0.33008),
				Share = Vector2.new(0.19141, 0.14453),
			},
			Under = {
				Offset = Vector2.new(858, 620),
				Size = Vector2.new(67, 58),
				Middle = Vector2.new(-0.07715, 0.33984),
				Share = Vector2.new(0.2168, 0.1875),
			},
			Flash = {
				Offset = Vector2.new(0, 761),
				Size = Vector2.new(39, 30),
				Middle = Vector2.new(-0.07812, 0.33008),
				Share = Vector2.new(0.19141, 0.14453),
			},
		},
		{
			Name = "Flask",
			Face = {
				Offset = Vector2.new(617, 408),
				Size = Vector2.new(111, 180),
				Middle = Vector2.new(0.19434, 0.27734),
				Share = Vector2.new(0.2168, 0.35156),
			},
			Under = {
				Offset = Vector2.new(248, 620),
				Size = Vector2.new(74, 121),
				Middle = Vector2.new(0.19434, 0.28613),
				Share = Vector2.new(0.24023, 0.39258),
			},
			Flash = {
				Offset = Vector2.new(728, 620),
				Size = Vector2.new(44, 72),
				Middle = Vector2.new(0.19434, 0.27734),
				Share = Vector2.new(0.2168, 0.35156),
			},
		},
	},
	SharkLauncher = {
		{
			Name = "Burst",
			Face = {
				Offset = Vector2.new(0, 0),
				Size = Vector2.new(393, 401),
				Middle = Vector2.new(0.04004, -0.05762),
				Share = Vector2.new(0.76758, 0.7832),
			},
			Under = {
				Offset = Vector2.new(396, 0),
				Size = Vector2.new(244, 254),
				Middle = Vector2.new(0.04102, -0.04883),
				Share = Vector2.new(0.79297, 0.82812),
			},
			Flash = {
				Offset = Vector2.new(756, 404),
				Size = Vector2.new(157, 160),
				Middle = Vector2.new(0.04004, -0.05762),
				Share = Vector2.new(0.76758, 0.7832),
			},
		},
		{
			Name = "Launcher",
			Face = {
				Offset = Vector2.new(0, 404),
				Size = Vector2.new(464, 253),
				Middle = Vector2.new(-0.00195, -0.00879),
				Share = Vector2.new(0.90625, 0.49414),
			},
			Under = {
				Offset = Vector2.new(467, 404),
				Size = Vector2.new(286, 164),
				Middle = Vector2.new(-0.00098, 0),
				Share = Vector2.new(0.93164, 0.53516),
			},
			Flash = {
				Offset = Vector2.new(0, 660),
				Size = Vector2.new(186, 101),
				Middle = Vector2.new(-0.00195, -0.00879),
				Share = Vector2.new(0.90625, 0.49414),
			},
		},
		{
			Name = "GemA",
			Face = {
				Offset = Vector2.new(747, 660),
				Size = Vector2.new(67, 50),
				Middle = Vector2.new(-0.29199, 0.23633),
				Share = Vector2.new(0.13086, 0.09766),
			},
			Under = {
				Offset = Vector2.new(870, 660),
				Size = Vector2.new(49, 43),
				Middle = Vector2.new(-0.29199, 0.24609),
				Share = Vector2.new(0.1582, 0.14062),
			},
			Flash = {
				Offset = Vector2.new(66, 764),
				Size = Vector2.new(27, 20),
				Middle = Vector2.new(-0.29199, 0.23633),
				Share = Vector2.new(0.13086, 0.09766),
			},
		},
		{
			Name = "GemB",
			Face = {
				Offset = Vector2.new(391, 660),
				Size = Vector2.new(81, 63),
				Middle = Vector2.new(-0.15723, 0.29785),
				Share = Vector2.new(0.1582, 0.12305),
			},
			Under = {
				Offset = Vector2.new(688, 660),
				Size = Vector2.new(56, 51),
				Middle = Vector2.new(-0.1582, 0.30762),
				Share = Vector2.new(0.18359, 0.16602),
			},
			Flash = {
				Offset = Vector2.new(0, 764),
				Size = Vector2.new(32, 25),
				Middle = Vector2.new(-0.15723, 0.29785),
				Share = Vector2.new(0.1582, 0.12305),
			},
		},
		{
			Name = "GemC",
			Face = {
				Offset = Vector2.new(297, 660),
				Size = Vector2.new(91, 67),
				Middle = Vector2.new(0.21973, 0.28223),
				Share = Vector2.new(0.17773, 0.13086),
			},
			Under = {
				Offset = Vector2.new(549, 660),
				Size = Vector2.new(62, 53),
				Middle = Vector2.new(0.21973, 0.29199),
				Share = Vector2.new(0.20117, 0.17383),
			},
			Flash = {
				Offset = Vector2.new(967, 660),
				Size = Vector2.new(36, 27),
				Middle = Vector2.new(0.21973, 0.28223),
				Share = Vector2.new(0.17773, 0.13086),
			},
		},
		{
			Name = "GemD",
			Face = {
				Offset = Vector2.new(189, 660),
				Size = Vector2.new(105, 79),
				Middle = Vector2.new(0.03613, 0.31348),
				Share = Vector2.new(0.20508, 0.1543),
			},
			Under = {
				Offset = Vector2.new(475, 660),
				Size = Vector2.new(71, 61),
				Middle = Vector2.new(0.03711, 0.32324),
				Share = Vector2.new(0.23047, 0.19727),
			},
			Flash = {
				Offset = Vector2.new(922, 660),
				Size = Vector2.new(42, 32),
				Middle = Vector2.new(0.03613, 0.31348),
				Share = Vector2.new(0.20508, 0.1543),
			},
		},
		{
			Name = "GemE",
			Face = {
				Offset = Vector2.new(614, 660),
				Size = Vector2.new(71, 53),
				Middle = Vector2.new(0.13965, 0.39746),
				Share = Vector2.new(0.13867, 0.10352),
			},
			Under = {
				Offset = Vector2.new(817, 660),
				Size = Vector2.new(50, 45),
				Middle = Vector2.new(0.14062, 0.40723),
				Share = Vector2.new(0.16406, 0.14648),
			},
			Flash = {
				Offset = Vector2.new(35, 764),
				Size = Vector2.new(28, 21),
				Middle = Vector2.new(0.13965, 0.39746),
				Share = Vector2.new(0.13867, 0.10352),
			},
		},
	},
	ArsenalBundle = {
		{
			Name = "Burst",
			Face = {
				Offset = Vector2.new(0, 0),
				Size = Vector2.new(399, 407),
				Middle = Vector2.new(0.01465, -0.05371),
				Share = Vector2.new(0.7793, 0.79492),
			},
			Under = {
				Offset = Vector2.new(402, 0),
				Size = Vector2.new(248, 258),
				Middle = Vector2.new(0.01465, -0.04492),
				Share = Vector2.new(0.80664, 0.83984),
			},
			Flash = {
				Offset = Vector2.new(389, 410),
				Size = Vector2.new(160, 163),
				Middle = Vector2.new(0.01465, -0.05371),
				Share = Vector2.new(0.7793, 0.79492),
			},
		},
		{
			Name = "Harpoon",
			Face = {
				Offset = Vector2.new(0, 410),
				Size = Vector2.new(386, 181),
				Middle = Vector2.new(0.00586, -0.24316),
				Share = Vector2.new(0.75391, 0.35352),
			},
			Under = {
				Offset = Vector2.new(393, 594),
				Size = Vector2.new(239, 121),
				Middle = Vector2.new(0.00586, -0.23438),
				Share = Vector2.new(0.77734, 0.39453),
			},
			Flash = {
				Offset = Vector2.new(136, 738),
				Size = Vector2.new(154, 72),
				Middle = Vector2.new(0.00586, -0.24316),
				Share = Vector2.new(0.75391, 0.35352),
			},
		},
		{
			Name = "Grenade",
			Face = {
				Offset = Vector2.new(653, 0),
				Size = Vector2.new(332, 185),
				Middle = Vector2.new(-0.08398, -0.0498),
				Share = Vector2.new(0.64844, 0.36133),
			},
			Under = {
				Offset = Vector2.new(184, 594),
				Size = Vector2.new(206, 124),
				Middle = Vector2.new(-0.08398, -0.04102),
				Share = Vector2.new(0.67188, 0.40234),
			},
			Flash = {
				Offset = Vector2.new(0, 738),
				Size = Vector2.new(133, 74),
				Middle = Vector2.new(-0.08398, -0.0498),
				Share = Vector2.new(0.64844, 0.36133),
			},
		},
		{
			Name = "Shotgun",
			Face = {
				Offset = Vector2.new(552, 410),
				Size = Vector2.new(334, 162),
				Middle = Vector2.new(0.04102, 0.14453),
				Share = Vector2.new(0.65234, 0.31641),
			},
			Under = {
				Offset = Vector2.new(635, 594),
				Size = Vector2.new(208, 110),
				Middle = Vector2.new(0.04004, 0.15234),
				Share = Vector2.new(0.67773, 0.35938),
			},
			Flash = {
				Offset = Vector2.new(293, 738),
				Size = Vector2.new(134, 65),
				Middle = Vector2.new(0.04102, 0.14453),
				Share = Vector2.new(0.65234, 0.31641),
			},
		},
		{
			Name = "Pistol",
			Face = {
				Offset = Vector2.new(0, 594),
				Size = Vector2.new(181, 141),
				Middle = Vector2.new(-0.21777, 0.31543),
				Share = Vector2.new(0.35352, 0.27539),
			},
			Under = {
				Offset = Vector2.new(846, 594),
				Size = Vector2.new(116, 97),
				Middle = Vector2.new(-0.21777, 0.32422),
				Share = Vector2.new(0.37695, 0.31641),
			},
			Flash = {
				Offset = Vector2.new(430, 738),
				Size = Vector2.new(72, 56),
				Middle = Vector2.new(-0.21777, 0.31543),
				Share = Vector2.new(0.35352, 0.27539),
			},
		},
	},
}

return table.freeze(BundlePieces)
