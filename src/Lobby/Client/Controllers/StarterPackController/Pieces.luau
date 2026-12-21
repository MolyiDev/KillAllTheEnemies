--!strict
-- The Starter Pack picture's pieces, back to front: each one's cells in the badge's atlas and where they lie in the
-- picture (their middle from its middle and their size, as shares of it). Written by
-- Assets/ui/rendered/starter/layers.py: never by hand.

export type TCell = { Offset: Vector2, Size: Vector2, Middle: Vector2, Share: Vector2 }
export type TPiece = { Name: string, Face: TCell, Under: TCell, Flash: TCell }

local Pieces: { TPiece } = {
	{
		Name = "Burst",
		Face = {
			Offset = Vector2.new(0, 0),
			Size = Vector2.new(418, 427),
			Middle = Vector2.new(0.02344, -0.03418),
			Share = Vector2.new(0.81641, 0.83398),
		},
		Under = {
			Offset = Vector2.new(601, 0),
			Size = Vector2.new(259, 270),
			Middle = Vector2.new(0.02344, -0.02539),
			Share = Vector2.new(0.84375, 0.87891),
		},
		Flash = {
			Offset = Vector2.new(773, 430),
			Size = Vector2.new(167, 171),
			Middle = Vector2.new(0.02344, -0.03418),
			Share = Vector2.new(0.81641, 0.83398),
		},
	},
	{
		Name = "Wheel",
		Face = {
			Offset = Vector2.new(0, 430),
			Size = Vector2.new(225, 224),
			Middle = Vector2.new(0.12793, -0.18164),
			Share = Vector2.new(0.43945, 0.4375),
		},
		Under = {
			Offset = Vector2.new(88, 657),
			Size = Vector2.new(143, 148),
			Middle = Vector2.new(0.12695, -0.17285),
			Share = Vector2.new(0.46484, 0.48242),
		},
		Flash = {
			Offset = Vector2.new(888, 657),
			Size = Vector2.new(90, 90),
			Middle = Vector2.new(0.12793, -0.18164),
			Share = Vector2.new(0.43945, 0.4375),
		},
	},
	{
		Name = "Pointer",
		Face = {
			Offset = Vector2.new(386, 820),
			Size = Vector2.new(54, 57),
			Middle = Vector2.new(0.12695, -0.37012),
			Share = Vector2.new(0.10547, 0.11133),
		},
		Under = {
			Offset = Vector2.new(701, 820),
			Size = Vector2.new(40, 47),
			Middle = Vector2.new(0.12695, -0.36035),
			Share = Vector2.new(0.12891, 0.1543),
		},
		Flash = {
			Offset = Vector2.new(837, 820),
			Size = Vector2.new(22, 23),
			Middle = Vector2.new(0.12695, -0.37012),
			Share = Vector2.new(0.10547, 0.11133),
		},
	},
	{
		Name = "Goober",
		Face = {
			Offset = Vector2.new(421, 0),
			Size = Vector2.new(177, 290),
			Middle = Vector2.new(-0.23145, -0.10742),
			Share = Vector2.new(0.3457, 0.56641),
		},
		Under = {
			Offset = Vector2.new(657, 430),
			Size = Vector2.new(113, 187),
			Middle = Vector2.new(-0.23145, -0.09961),
			Share = Vector2.new(0.36914, 0.60938),
		},
		Flash = {
			Offset = Vector2.new(652, 657),
			Size = Vector2.new(71, 116),
			Middle = Vector2.new(-0.23145, -0.10742),
			Share = Vector2.new(0.3457, 0.56641),
		},
	},
	{
		Name = "Rifle",
		Face = {
			Offset = Vector2.new(228, 430),
			Size = Vector2.new(426, 205),
			Middle = Vector2.new(-0.01953, 0.09277),
			Share = Vector2.new(0.83203, 0.40039),
		},
		Under = {
			Offset = Vector2.new(386, 657),
			Size = Vector2.new(263, 136),
			Middle = Vector2.new(-0.01953, 0.10156),
			Share = Vector2.new(0.85547, 0.44141),
		},
		Flash = {
			Offset = Vector2.new(0, 820),
			Size = Vector2.new(170, 82),
			Middle = Vector2.new(-0.01953, 0.09277),
			Share = Vector2.new(0.83203, 0.40039),
		},
	},
	{
		Name = "Hanger",
		Face = {
			Offset = Vector2.new(234, 657),
			Size = Vector2.new(149, 138),
			Middle = Vector2.new(0.28613, 0.04688),
			Share = Vector2.new(0.29102, 0.26953),
		},
		Under = {
			Offset = Vector2.new(787, 657),
			Size = Vector2.new(98, 96),
			Middle = Vector2.new(0.28613, 0.05469),
			Share = Vector2.new(0.31836, 0.3125),
		},
		Flash = {
			Offset = Vector2.new(443, 820),
			Size = Vector2.new(60, 55),
			Middle = Vector2.new(0.28613, 0.04688),
			Share = Vector2.new(0.29102, 0.26953),
		},
	},
	{
		Name = "GemB",
		Face = {
			Offset = Vector2.new(307, 820),
			Size = Vector2.new(76, 58),
			Middle = Vector2.new(0.23242, 0.26758),
			Share = Vector2.new(0.14844, 0.11328),
		},
		Under = {
			Offset = Vector2.new(645, 820),
			Size = Vector2.new(53, 48),
			Middle = Vector2.new(0.23145, 0.27734),
			Share = Vector2.new(0.17383, 0.15625),
		},
		Flash = {
			Offset = Vector2.new(862, 820),
			Size = Vector2.new(30, 23),
			Middle = Vector2.new(0.23242, 0.26758),
			Share = Vector2.new(0.14844, 0.11328),
		},
	},
	{
		Name = "GemA",
		Face = {
			Offset = Vector2.new(173, 820),
			Size = Vector2.new(94, 71),
			Middle = Vector2.new(0.10547, 0.27832),
			Share = Vector2.new(0.18359, 0.13867),
		},
		Under = {
			Offset = Vector2.new(506, 820),
			Size = Vector2.new(64, 55),
			Middle = Vector2.new(0.10449, 0.28711),
			Share = Vector2.new(0.20898, 0.17969),
		},
		Flash = {
			Offset = Vector2.new(796, 820),
			Size = Vector2.new(38, 28),
			Middle = Vector2.new(0.10547, 0.27832),
			Share = Vector2.new(0.18359, 0.13867),
		},
	},
	{
		Name = "GemC",
		Face = {
			Offset = Vector2.new(573, 820),
			Size = Vector2.new(69, 51),
			Middle = Vector2.new(-0.06152, 0.34277),
			Share = Vector2.new(0.13477, 0.09961),
		},
		Under = {
			Offset = Vector2.new(744, 820),
			Size = Vector2.new(49, 44),
			Middle = Vector2.new(-0.06152, 0.35254),
			Share = Vector2.new(0.1582, 0.14258),
		},
		Flash = {
			Offset = Vector2.new(895, 820),
			Size = Vector2.new(28, 20),
			Middle = Vector2.new(-0.06152, 0.34277),
			Share = Vector2.new(0.13477, 0.09961),
		},
	},
	{
		Name = "Brew",
		Face = {
			Offset = Vector2.new(0, 657),
			Size = Vector2.new(85, 160),
			Middle = Vector2.new(-0.28027, 0.29883),
			Share = Vector2.new(0.16602, 0.3125),
		},
		Under = {
			Offset = Vector2.new(726, 657),
			Size = Vector2.new(58, 109),
			Middle = Vector2.new(-0.28027, 0.30762),
			Share = Vector2.new(0.18945, 0.35352),
		},
		Flash = {
			Offset = Vector2.new(270, 820),
			Size = Vector2.new(34, 64),
			Middle = Vector2.new(-0.28027, 0.29883),
			Share = Vector2.new(0.16602, 0.3125),
		},
	},
}

return table.freeze(Pieces)
