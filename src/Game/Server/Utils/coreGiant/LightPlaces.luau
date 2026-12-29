-- Where The Core's hand may stand with its prism, by the map: made by Assets/models/Bosses/ShatteredGiant/client/light_places.py out
-- of moves/light.json (which ways.py works out off the map's own floor: at any other place something shuts the way round the
-- hand), never by hand. Degrees round him on the map (0 = +Z, 90 = +X). Levels: by the flood's level, from 0, the last for any
-- past it; Left and Right: whether the light may go round that way from there, whole or Half. Islands: between two of them.
export type TSides = { Left: { number }, Right: { number } }
export type TPlaces = { Whole: TSides, Half: TSides }

local LightPlaces: { [string]: { Levels: { TPlaces }, Islands: { number }? } } = {
	SpiderCave = {
		Levels = {
			{
				Whole = {
					-- stylua: ignore
					Left = { 15, 30, 45, 60, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 0, 15, 30, 45, 60, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 255, 300, 315, 330, 345 },
				},
			},
			{
				Whole = {
					-- stylua: ignore
					Left = { 15, 30, 45, 60, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 0, 15, 30, 45, 60, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 255, 300, 315, 330, 345 },
				},
			},
			{
				Whole = {
					-- stylua: ignore
					Left = { 15, 30, 45, 60, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 0, 15, 30, 45, 60, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 180, 195, 210, 240, 255, 300, 315, 330, 345 },
				},
			},
			{
				Whole = {
					-- stylua: ignore
					Left = { 15, 30, 45, 60, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 180, 195, 210, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 0, 15, 30, 45, 60, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 105, 120, 135, 150, 165, 180, 195, 210, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
			},
		},
		Islands = { 80, 140, 200, 260, 320, 20 },
	},
	FossilDig = {
		Levels = {
			{
				Whole = {
					-- stylua: ignore
					Left = { 15, 45, 60, 75, 90, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 30, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
			},
			{
				Whole = {
					-- stylua: ignore
					Left = { 15, 45, 60, 75, 90, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 30, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
			},
			{
				Whole = {
					-- stylua: ignore
					Left = { 15, 45, 60, 75, 90, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 30, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
			},
			{
				Whole = {
					-- stylua: ignore
					Left = { 0, 15, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 150, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
				Half = {
					-- stylua: ignore
					Left = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 255, 270, 300, 315, 330 },
					-- stylua: ignore
					Right = { 0, 15, 30, 45, 60, 75, 90, 105, 120, 135, 150, 180, 195, 210, 225, 240, 255, 270, 285, 300, 315, 330, 345 },
				},
			},
		},
		Islands = { 70, 130, 190, 250, 310, 10 },
	},
}

return table.freeze(LightPlaces)
