-- The light of a map that is not under the place's own sky (game.project.json's Lighting): laid over it once as the map
-- is placed, from the server, so every client has it with the map. A map with no look here keeps the place's.
-- The tools draw a map under it too (tools/maps/light.luau reads this file).
-- Only what a graphics tier leaves alone is written (GraphicsQualityController switches the effects' Enabled and
-- GlobalShadows).
local Lighting = game:GetService("Lighting")

local mapLight = {}

type TLook = { Lighting: { [string]: any }, Effects: { [string]: { [string]: any } } }

mapLight.LOOKS = {
	-- Blue rock in the dark, its lanterns' and crystals' own lights standing out of it. The sun is a faint cold light that
	-- falls straight through the roof (nothing in Ceiling casts a shadow): it shades tops from sides and puts a shadow
	-- under every body, and with shadows switched off (the lowest graphics) nothing changes but those.
	SpiderCave = {
		Lighting = {
			ClockTime = 13.2,
			GeographicLatitude = 20,
			Brightness = 1.1,
			Ambient = Color3.fromRGB(100, 98, 146),
			-- The same, or whatever the engine takes for outdoors is brighter.
			OutdoorAmbient = Color3.fromRGB(100, 98, 146),
			ColorShift_Top = Color3.fromRGB(70, 110, 150),
			ExposureCompensation = 0.1,
		},
		Effects = {
			Atmosphere = {
				Density = 0.3,
				Offset = 0.6,
				Color = Color3.fromRGB(70, 92, 150),
				Decay = Color3.fromRGB(40, 50, 96),
			},
			-- The place grades its arena hard (Saturation 0.85): one lantern turned the whole floor pink under it.
			ColorCorrection = { Brightness = 0.05, Contrast = 0.12, Saturation = 0.25 },
			Bloom = { Intensity = 0.35, Size = 18, Threshold = 1.6 },
		},
	},
} :: { [string]: TLook }

function mapLight.Apply(mapName: string)
	local look = mapLight.LOOKS[mapName]
	if not look then return end

	for key, value in look.Lighting do
		(Lighting :: any)[key] = value
	end
	for name, wanted in look.Effects do
		local effect = Lighting:FindFirstChild(name) :: any
		if not effect then
			warn(`[mapLight] Lighting has no {name}: {mapName}'s is not laid`)
			continue
		end
		for key, value in wanted do
			effect[key] = value
		end
	end
end

return mapLight
