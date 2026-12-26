--!nonstrict
-- The pieces the WELCOME BACK screen is put together from: a wide card, the slammed title. Each grows and punches about
-- its own middle, and derives how far it is once, so one at rest writes nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

local CENTRE = Vector2.new(0.5, 0.5)
local MIDDLE = UDim2.fromScale(0.5, 0.5)

local Pieces = {}

-- A wide card that slides up a little and lands with its light, its word stamped on its top edge (`Tag`).
function Pieces.WideCard(spec: {
	Name: string,
	Accent: Color3,
	Tag: string?,
	Center: Vector2,
	Size: Vector2,
	Since: () -> number,
	BornAt: number,
	ZIndex: number,
	Content: any,
}): Frame
	local since, bornAt = spec.Since, spec.BornAt
	local grown = derive(function(): number
		return Motion.Decelerate(Progress(since(), bornAt, 0.34))
	end)
	local tagAt = bornAt + 0.24
	return create("Frame")({
		Name = spec.Name,
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(spec.Center.X, spec.Center.Y),
		Size = UDim2.fromOffset(spec.Size.X, spec.Size.Y),
		BackgroundTransparency = 1,
		ZIndex = spec.ZIndex,
		Visible = function()
			return since() > bornAt
		end,
		create("UIScale")({
			Scale = function()
				return math.max(0.01, 0.6 + 0.4 * grown())
			end,
		}),
		Components.Card({
			Accent = spec.Accent,
			Tint = 0.2,
			Wide = true,
			Brackets = true,
			GlowTransparency = 0.7,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Components.Sheen(function()
				return Progress(since(), bornAt + 0.2, 0.6)
			end, 6, spec.Size.X / spec.Size.Y),
		}),
		create("Frame")({
			Name = "Content",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 3,
			spec.Content,
		}),
		if spec.Tag
			then Stamp.Build({
				Text = spec.Tag,
				IsHeader = true,
				Accent = spec.Accent,
				Fall = function()
					return Progress(since(), tagAt, Stamp.Timing.FALL)
				end,
				Struck = function(seconds: number): number
					return Progress(since(), tagAt + Stamp.LANDS_AFTER, seconds)
				end,
				ZIndex = 8,
			}, { Position = UDim2.new(0.5, 0, 0, 2) })
			else nil,
	})
end

-- WELCOME BACK! slammed down, a line shot out each way and square chips off it as it lands.
function Pieces.Title(spec: {
	Text: string,
	Center: Vector2,
	Size: number,
	Since: () -> number,
	At: number,
	Color: Color3,
	Reach: number,
	ZIndex: number,
}): { Instance }
	local since = spec.Since
	local fallAt = spec.At + 0.13
	local shot = derive(function(): number
		return Progress(since(), fallAt, 0.5)
	end)
	local flown = derive(function(): number
		return Progress(since(), fallAt, 0.7)
	end)
	local pieces: { Instance } = {
		create("Frame")({
			Name = "Line",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(spec.Center.X, spec.Center.Y),
			Size = function()
				local t = shot()
				return UDim2.fromOffset(
					math.round(2 * spec.Reach * Motion.Decelerate(t)),
					math.round(8 * (1 - Motion.Accelerate(t)))
				)
			end,
			Visible = function()
				local t = shot()
				return t > 0 and t < 1
			end,
			BackgroundColor3 = spec.Color:Lerp(Palette.White, 0.4),
			BorderSizePixel = 0,
			ZIndex = spec.ZIndex,
		}),
	}
	local random = Random.new(5)
	for index = 1, 22 do
		local angle = (index + random:NextNumber(0, 0.8)) / 22 * 2 * math.pi
		local reach = random:NextNumber(0.55, 1)
		local side = random:NextNumber(9, 21)
		table.insert(
			pieces,
			create("Frame")({
				Name = "Square",
				AnchorPoint = CENTRE,
				Position = function()
					local t = flown()
					local out = Motion.Decelerate(t) * reach
					return UDim2.fromOffset(
						math.round(spec.Center.X + math.cos(angle) * spec.Reach * out),
						math.round(spec.Center.Y + math.sin(angle) * 150 * out + 90 * t * t)
					)
				end,
				Size = function()
					local px = math.round(side * (1 - Motion.Accelerate(flown())))
					return UDim2.fromOffset(px, px)
				end,
				Visible = function()
					local t = flown()
					return t > 0 and t < 1
				end,
				BackgroundColor3 = if index % 3 == 0 then Palette.White else spec.Color,
				BorderSizePixel = 0,
				ZIndex = spec.ZIndex,
			})
		)
	end
	table.insert(
		pieces,
		create("Frame")({
			Name = "Title",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(spec.Center.X, spec.Center.Y),
			Size = UDim2.fromOffset(2 * spec.Reach, spec.Size),
			BackgroundTransparency = 1,
			Visible = function()
				return since() > spec.At
			end,
			ZIndex = spec.ZIndex + 1,
			create("UIScale")({
				Scale = function()
					local t = Progress(since(), spec.At, 0.13)
					if t < 1 then return Motion.Lerp(2.3, 1, Motion.Accelerate(t)) end
					return 1 - 0.07 * Motion.Bump(Progress(since(), fallAt, 0.16))
				end,
			}),
			Lettered.Words({
				Text = spec.Text,
				Size = spec.Size,
				Color = spec.Color,
				Clock = since,
				SlamAt = function()
					return fallAt
				end,
				IsHeld = true,
				MaxWidth = 2 * spec.Reach,
				AnchorPoint = CENTRE,
				Position = MIDDLE,
				ZIndex = 2,
			}),
		})
	)
	return pieces
end

return table.freeze(Pieces)
