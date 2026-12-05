--!nonstrict
-- What a shop card's face is painted with on the bench's Art looks (Parts.Looks.Art), in the game's brick style:
-- Studs (a stud plate over the card's own colour, full strength, top to bottom) or Scenes (a picture of the offer's
-- theme: the Minotaur's labyrinth gate, the Lich's graveyard, the featured gun's showroom; Assets/ui/shop/backdrops).
-- Over either, a soft shade on the left for the words, a band of light crossing every few seconds and the theme's motes
-- rising (embers, ghost lights, dust). Its clock runs on Heartbeat only while the card is in the window, as Showcase's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local create = vide.create
local source = vide.source
local effect = vide.effect
local cleanup = vide.cleanup

local Backdrop = {}

-- The pictures, by theme (Assets/ui/shop/backdrops/make.py). Not uploaded yet: the bench's story points them at the
-- local files.
Backdrop.IMAGES = {
	Stud = "",
	Glow = "",
	Minotaur = "",
	Lich = "",
	Showroom = "",
	Starter = "",
	Arsenal = "",
	Crystals = "",
	Halftone = "",
}

-- Each theme: its picture (nil for the Studs plate alone), whether the picture is grey for the card to tint, its motes
-- (colour, how many, how fast they rise in px a second, how they sway), and its glows that breathe (centre and size as
-- shares of the card, colour).
local THEMES = table.freeze({
	Studs = { Motes = { Count = 10, Speed = 26, Sway = 6 } },
	Minotaur = {
		Picture = "Minotaur",
		Motes = { Color = Color3.fromRGB(255, 150, 70), Count = 16, Speed = 60, Sway = 14, Flicker = true },
		Glows = {
			{ At = Vector2.new(0.309, 0.33), Size = 0.55, Color = Color3.fromRGB(255, 120, 50) },
			{ At = Vector2.new(0.817, 0.33), Size = 0.55, Color = Color3.fromRGB(255, 120, 50) },
			{ At = Vector2.new(0.563, 0.95), Size = 0.9, Color = Color3.fromRGB(255, 150, 60) },
		},
	},
	Lich = {
		Picture = "Lich",
		Motes = { Color = Color3.fromRGB(120, 255, 170), Count = 14, Speed = 22, Sway = 22 },
		Glows = { { At = Vector2.new(0.563, 0.42), Size = 1.1, Color = Color3.fromRGB(90, 255, 160) } },
	},
	Showroom = {
		Picture = "Showroom",
		IsGrey = true,
		Motes = { Count = 12, Speed = 16, Sway = 8 },
		Glows = { { At = Vector2.new(0.563, 0.62), Size = 0.9 } },
	},
	Starter = { Picture = "Starter", Motes = { Count = 10, Speed = 34, Sway = 6 } },
	Arsenal = { Picture = "Arsenal", Motes = { Count = 6, Speed = 18, Sway = 4 } },
	Crystals = { Picture = "Crystals", IsGrey = true, Motes = { Count = 8, Speed = 14, Sway = 3, Twinkle = true } },
	Halftone = { Picture = "Halftone", IsGrey = true, OverPlate = true, Motes = { Count = 6, Speed = 18, Sway = 5 } },
})

-- A theme by offer: its own, or its family's.
function Backdrop.ThemeOf(offerName: string, section: string): string
	if offerName == "MinotaurBundle" then return "Minotaur" end
	if offerName == "LichBundle" then return "Lich" end
	if offerName == "StarterPack" then return "Starter" end
	if offerName == "ArsenalBundle" then return "Arsenal" end
	if section == "Featured" then return "Showroom" end
	if section == "Gems" then return "Crystals" end
	return "Halftone"
end

local Timing = table.freeze({
	-- A band of light crosses the card every SWEEP_EVERY seconds, taking SWEEP.
	SWEEP_EVERY = 5.5,
	SWEEP = 1.1,
	-- The stud plate's drift (px a second) and tile (px).
	DRIFT = 10,
	TILE = 44,
	-- A glow's breath (s a cycle) and how far it swells.
	BREATH = 3.2,
	BREATH_SWELL = 0.08,
})

-- The face's colour on the Studs plate: the accent full strength at the top, deep at the foot.
local function plateKeys(accent: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, accent:Lerp(Color3.new(1, 1, 1), 0.06)),
		ColorSequenceKeypoint.new(0.55, accent:Lerp(Color3.new(), 0.45)),
		ColorSequenceKeypoint.new(1, accent:Lerp(Color3.new(), 0.78)),
	})
end

-- A share of the card's face, clipped to it.
local function layer(name: string, size: Vector2, edge: number, zIndex: number, children: { any }): Frame
	return create("Frame")({
		Name = name,
		Position = UDim2.fromOffset(edge, edge),
		Size = UDim2.fromOffset(size.X - 2 * edge, size.Y - 2 * edge),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = zIndex,
		children,
	})
end

-- What a card's backdrop is handed: its look ("Studs" or "Scenes"), its theme, its accent, its card's size and edge,
-- its way in and whether it moves.
export type TSpec = {
	Look: string,
	Theme: string,
	Accent: () -> Color3,
	Size: Vector2,
	Edge: number,
	Shown: () -> number,
	IsActive: () -> boolean,
	-- Where the thing on show stands (px on the card): a theme with no glows of its own glows there.
	Center: Vector2,
	-- The words are on the right (a pack's or a pass's picture on the left): the shade comes from that side.
	IsShadeRight: boolean?,
}

-- The backdrop's two layers: behind everything on the face, and its motes and light over the picture.
function Backdrop.Build(spec: TSpec): { Instance }
	local theme = THEMES[if spec.Look == "Studs" then "Studs" else spec.Theme] or THEMES.Studs
	local size = spec.Size - Vector2.one * 2 * spec.Edge
	local now = source(0)
	local fade = function(): number
		return 1 - spec.Shown()
	end

	local back = {}
	-- The plate: the accent's own gradient, the studs over it drifting slowly down and to the right.
	if not theme.Picture or theme.OverPlate then
		table.insert(
			back,
			create("Frame")({
				Name = "Plate",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = fade,
				BorderSizePixel = 0,
				create("UIGradient")({
					Rotation = 90,
					Color = function()
						return plateKeys(spec.Accent())
					end,
				}),
			})
		)
		table.insert(
			back,
			create("ImageLabel")({
				Name = "Studs",
				Position = function()
					local drift = (now() * Timing.DRIFT) % Timing.TILE
					return UDim2.fromOffset(math.round(drift - Timing.TILE), math.round(drift - Timing.TILE))
				end,
				Size = UDim2.new(1, Timing.TILE, 1, Timing.TILE),
				BackgroundTransparency = 1,
				Image = Backdrop.IMAGES.Stud,
				ScaleType = Enum.ScaleType.Tile,
				TileSize = UDim2.fromOffset(Timing.TILE, Timing.TILE),
				ImageColor3 = function()
					return spec.Accent():Lerp(Color3.new(1, 1, 1), 0.35)
				end,
				ImageTransparency = function()
					return 0.8 + 0.2 * fade()
				end,
				ZIndex = 1,
				create("UIGradient")({
					Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.6),
						NumberSequenceKeypoint.new(0.6, 0),
						NumberSequenceKeypoint.new(1, 0.2),
					}),
				}),
			})
		)
	end
	if theme.Picture then
		table.insert(
			back,
			create("ImageLabel")({
				Name = "Scene",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = Backdrop.IMAGES[theme.Picture],
				ScaleType = Enum.ScaleType.Stretch,
				ImageColor3 = function()
					if not theme.IsGrey then return Color3.new(1, 1, 1) end
					return spec.Accent():Lerp(Color3.new(1, 1, 1), 0.25)
				end,
				ImageTransparency = function()
					return if theme.OverPlate then 0.55 + 0.45 * fade() else fade()
				end,
				ZIndex = 2,
			})
		)
	end
	-- The glows that breathe.
	local glows = theme.Glows
		or {
			{ At = Vector2.new(spec.Center.X / spec.Size.X, spec.Center.Y / spec.Size.Y), Size = 1.15 },
		}
	for index, glow in glows do
		local diameter = glow.Size * size.Y
		table.insert(
			back,
			create("ImageLabel")({
				Name = `Glow{index}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(glow.At.X, glow.At.Y),
				Size = function()
					local swell = 1 + Timing.BREATH_SWELL * math.sin(2 * math.pi * now() / Timing.BREATH + index)
					local flicker = if theme.Motes.Flicker then 0.04 * math.sin(now() * 23 + index * 2) else 0
					local d = math.round(diameter * (swell + flicker))
					return UDim2.fromOffset(d, d)
				end,
				BackgroundTransparency = 1,
				Image = Backdrop.IMAGES.Glow,
				ImageColor3 = function()
					return glow.Color or spec.Accent()
				end,
				ImageTransparency = function()
					return 0.45 + 0.55 * fade()
				end,
				ZIndex = 3,
			})
		)
	end
	-- The words' side: a shade from the left (or the right), so the title and chips read on any picture.
	table.insert(
		back,
		create("Frame")({
			Name = "Shade",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(8, 6, 18),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 4,
			create("UIGradient")({
				Rotation = if spec.IsShadeRight then 180 else 0,
				Transparency = function()
					local base = fade()
					return NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.3 + 0.7 * base),
						NumberSequenceKeypoint.new(0.38, 0.72 + 0.28 * base),
						NumberSequenceKeypoint.new(0.6, 1),
						NumberSequenceKeypoint.new(1, 0.82 + 0.18 * base),
					})
				end,
			}),
		})
	)

	-- Motes: squares rising through the card, each on its own lane and phase, swelling in and shrinking away.
	local front = {}
	local motes = theme.Motes
	local color = motes.Color
	for index = 1, motes.Count do
		local lane = ((index * 0.6180339) % 1)
		local phase = ((index * 0.7548777) % 1)
		local side = 4 + (index % 3) * 3
		table.insert(
			front,
			create("Frame")({
				Name = `Mote{index}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local travel = size.Y + 40
					local t = (now() * motes.Speed / travel + phase) % 1
					local x = lane * size.X + motes.Sway * math.sin(now() * 1.3 + index)
					return UDim2.fromOffset(math.round(x), math.round(size.Y + 20 - t * travel))
				end,
				Size = function()
					local t = (now() * motes.Speed / (size.Y + 40) + phase) % 1
					local grow = Motion.Bump(t)
					local twinkle = if motes.Twinkle then math.max(0, math.sin(now() * 3 + index * 1.7)) else 1
					local d = math.round(side * grow * twinkle)
					return UDim2.fromOffset(d, d)
				end,
				BackgroundColor3 = function()
					return color or spec.Accent():Lerp(Color3.new(1, 1, 1), 0.65)
				end,
				BackgroundTransparency = function()
					local flicker = if motes.Flicker then 0.25 * (0.5 + 0.5 * math.sin(now() * 17 + index * 3)) else 0
					return 0.15 + flicker + 0.85 * fade()
				end,
				BorderSizePixel = 0,
				ZIndex = 5,
			})
		)
	end
	-- The band of light across the card.
	table.insert(
		front,
		create("Frame")({
			Name = "Sweep",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local t = math.clamp(((now() + 1.2) % Timing.SWEEP_EVERY) / Timing.SWEEP, 0, 1)
				return UDim2.fromOffset(math.round(-200 + (size.X + 400) * Motion.Decelerate(t)), size.Y / 2)
			end,
			Size = UDim2.fromOffset(170, size.Y * 2),
			Rotation = 18,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UIGradient")({
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.86),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	)

	local connection: RBXScriptConnection? = nil
	effect(function()
		if spec.IsActive() then
			if connection then return end
			local started = UiClock.Now() - now()
			connection = RunService.Heartbeat:Connect(function()
				now(UiClock.Now() - started)
			end)
		elseif connection then
			connection:Disconnect()
			connection = nil
		end
	end)
	cleanup(function()
		if connection then connection:Disconnect() end
	end)

	return {
		layer("Backdrop", spec.Size, spec.Edge, 2, back),
		layer("BackdropFront", spec.Size, spec.Edge, 3, front),
	}
end

return Backdrop
