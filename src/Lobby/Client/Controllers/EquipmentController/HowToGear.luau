--!nonstrict
-- HOW TO GEAR UP (UI/HowTo), the ? by the right panel on EQUIPMENT and COSMETICS: a boss gives a piece, equipped it makes the
-- player stronger, and COSMETICS changes only how they look. GOOBER's lesson (Guide) teaches the same on the page itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local HowTo = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HowTo)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Presence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Presence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local burstPieces = require(script.Parent.Parent.Parent.Utils.burstPieces)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local RED = Color3.fromRGB(255, 58, 42)
-- The ? landing as GOOBER jumps into it.
local LAND = 0.36
-- The ?'s middle, off the top left corner of the page's right panel (EQUIPMENT's info, the locker's).
local BUTTON_AT = table.freeze({
	Equipment = Vector2.new(1296, 214),
	Cosmetics = Vector2.new(1116, 214),
})

local HowToGear = {}

-- Where the ? stands on page `mode`: with its panel, further out on a wide screen. Reads a vide source.
function HowToGear.ButtonAt(mode: Types.TMode): Vector2
	return BUTTON_AT[mode] + Vector2.new(pageSpread.Spread(), 0)
end

-- Page `mode`'s own ?, which comes with the page's contents and goes with them. GOOBER's lesson holds it back
-- (HowToShownAt) until he jumps into it.
local function pageButton(state: Types.TEquipmentState, actions: Types.TEquipmentActions, mode: Types.TMode): TextButton
	local presence = Presence.Of(function(): boolean
		return state.IsShown() and state.Mode() == mode and state.HowToShownAt() ~= math.huge
	end, state.Now, actions.Stir, Parts.Timing.DEAL_DELAY)

	return HowTo.Button(function()
		actions.SetHowTo(true)
	end, function(): number
		local shown, landAt = presence(), state.HowToShownAt()
		-- Held back while it was up: it goes as it does with its page.
		if shown <= 0 or landAt == math.huge then return shown end
		return shown * Motion.OutBack(Progress(state.Now(), landAt, LAND))
	end, function(): Vector2
		return HowToGear.ButtonAt(mode)
	end, "GearUp")
end

-- The ? of each page, in a container of their own: the pad walks onto the one on show there (LobbyController's List).
function HowToGear.Button(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	return create("Frame")({
		Name = "GearHelp",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		pageButton(state, actions, "Equipment"),
		pageButton(state, actions, "Cosmetics"),
	})
end

local function picture(name: string, px: number, props: { [any]: any }): ImageLabel
	return Components.Picture(name, {
		AnchorPoint = CENTRE,
		Size = Components.PictureBox(px),
		props,
	})
end

local function place(from: Vector2, to: Vector2, t: number, lift: number): UDim2
	local at = from:Lerp(to, t)
	return UDim2.fromOffset(math.round(at.X), math.round(at.Y - lift * math.sin(math.pi * t)))
end

-- The card, over the whole classes screen.
function HowToGear.Build(state: Types.TEquipmentState, close: () -> ()): Frame
	local since = HowTo.Since(state.Now, state.IsHowToOpen, state.HowToAt)
	local middle = HowTo.PICTURE_AT
	local function acts(index: number, after: number, seconds: number): number
		return Progress(since(), HowTo.ActAt(index) + after, seconds)
	end
	local function burst(index: number, after: number, center: Vector2, color: Color3)
		return burstPieces.Burst({
			Since = since,
			HasRing = false,
			At = HowTo.ActAt(index) + after,
			Center = center,
			Size = 190,
			Color = color,
			Chips = 14,
			Glow = 0.5,
			ZIndex = 4,
		})
	end

	-- 1: the boss is struck, and its piece jumps out of it.
	local function boss()
		return {
			burstPieces.Rays(middle, 330, RED, 1),
			picture(EIcons.EnemySpiderQueen, 250, {
				Position = function()
					local t = Motion.Bump(acts(1, 0, 0.3))
					return UDim2.fromOffset(math.round(middle.X - 46 - 14 * t), math.round(middle.Y - 8 - 8 * t))
				end,
				ZIndex = 3,
			}),
			picture(EIcons.SpiderLegsAlone, 178, {
				Position = function()
					return place(
						middle + Vector2.new(-30, 0),
						middle + Vector2.new(92, 58),
						Motion.Out(acts(1, 0.04, 0.46)),
						90
					)
				end,
				Visible = function()
					return acts(1, 0.04, 0.46) > 0
				end,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 0.4 + 0.6 * Motion.OutBack(acts(1, 0.04, 0.4))
					end,
				}),
			}),
			burst(1, 0.02, middle, RED),
		}
	end

	-- 2: the piece is stamped EQUIPPED's tick, and what it gives rises off it.
	local function equip()
		return {
			burstPieces.Rays(middle, 330, Palette.Green, 1),
			picture(EIcons.SpiderLegsAlone, 236, {
				Position = UDim2.fromOffset(middle.X, middle.Y + 22),
				ZIndex = 5,
			}),
			picture(EIcons.Check, 84, {
				Position = UDim2.fromOffset(middle.X + 104, middle.Y + 74),
				Visible = function()
					return acts(2, 0, 0.3) > 0
				end,
				ZIndex = 7,
				create("UIScale")({
					Scale = function()
						return 1 + 0.8 * (1 - Motion.Decelerate(acts(2, 0, 0.3)))
					end,
				}),
			}),
			Lettered.Words({
				AnchorPoint = CENTRE,
				Position = function()
					local t = Motion.OutBack(acts(2, 0.26, 0.36))
					return UDim2.fromOffset(middle.X, math.round(middle.Y - 92 + 50 * (1 - t)))
				end,
				Text = Translate.Mark("+POWER"),
				Size = 38,
				Color = Palette.Green,
				TextTransparency = function()
					return 1 - acts(2, 0.26, 0.14)
				end,
				ZIndex = 8,
			}),
			burst(2, 0.05, middle + Vector2.new(0, 22), Palette.Green),
		}
	end

	-- 3: another look falls onto the hanger in the first one's place.
	local function dress()
		return {
			burstPieces.Rays(middle, 330, Palette.Pink, 1),
			picture(EIcons.Hanger, 92, { Position = UDim2.fromOffset(middle.X, middle.Y - 92), ZIndex = 5 }),
			picture(EIcons.SpiderLegsAlone, 190, {
				Position = function()
					local t = Motion.Accelerate(acts(3, 0, 0.3))
					return UDim2.fromOffset(math.round(middle.X - 250 * t), math.round(middle.Y + 40))
				end,
				ImageTransparency = function()
					return acts(3, 0, 0.3)
				end,
				ZIndex = 5,
			}),
			picture(EIcons.WitchHatAlone, 176, {
				Position = function()
					local t = Motion.OutBack(acts(3, 0.22, 0.4))
					return UDim2.fromOffset(math.round(middle.X + 200 * (1 - t)), math.round(middle.Y + 42))
				end,
				ImageTransparency = function()
					return 1 - acts(3, 0.22, 0.16)
				end,
				ZIndex = 6,
			}),
			burst(3, 0.4, middle + Vector2.new(0, 42), Palette.Pink),
		}
	end

	return HowTo.Build({
		Title = Translate.Mark("HOW TO GEAR UP"),
		Now = state.Now,
		IsOpen = state.IsHowToOpen,
		ChangedAt = state.HowToAt,
		Close = close,
		Steps = {
			{
				Accent = RED:Lerp(Palette.White, 0.12),
				Word = Translate.Mark("BEAT BOSSES"),
				Line = Translate.Mark("They drop equipment\nyou keep for good"),
				Picture = boss(),
			},
			{
				Accent = Palette.Green,
				Word = Translate.Mark("EQUIP IT"),
				Line = Translate.Mark("It makes you stronger\nin every match"),
				Picture = equip(),
			},
			{
				Accent = Palette.Pink,
				Word = Translate.Mark("PICK YOUR LOOK"),
				Line = Translate.Mark("COSMETICS only changes\nhow you look"),
				Picture = dress(),
			},
		},
	})
end

return HowToGear
